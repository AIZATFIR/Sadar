import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:sadar/data/repositories/sadar_repository.dart';
import 'package:sadar/models/habit.dart';
import 'package:sadar/models/habit_entry.dart';
import 'package:sadar/services/focus_clock_callback_handler.dart';
import 'package:sadar/services/focus_session_contract.dart';

Future<(SadarRepository, Habit)> _repositoryWithHabit() async {
  final repository = SadarRepository(null);
  final habit = Habit()
    ..name = 'LKS'
    ..target = 60;
  await repository.upsertHabit(habit);
  return (repository, habit);
}

void main() {
  test(
    'records a completed Focus Clock session against its Sadar habit',
    () async {
      final (repository, habit) = await _repositoryWithHabit();
      final endedAt = DateTime(2026, 11, 11, 16, 30);
      final uri = FocusSessionContract.buildSadarCompletedUri(
        FocusSessionResult(
          sessionId: 'session-1',
          habitId: habit.id,
          startedAt: endedAt.subtract(const Duration(minutes: 25)),
          endedAt: endedAt,
          actualDurationMinutes: 25,
          status: 'completed',
        ),
      );

      final applied = await FocusClockCallbackHandler.apply(uri, repository);
      final date = DateFormat('yyyy-MM-dd').format(endedAt);
      final entry = (await repository.getEntriesForDateRange(
        date,
        date,
      )).single;

      expect(applied, isTrue);
      expect(entry.habitId, habit.id);
      expect(entry.status, HabitStatus.yes);
      expect(entry.actualDurationMinutes, 25);
      expect(entry.source, 'focus_clock');
    },
  );

  test('records a completed Focus Clock web callback', () async {
    final (repository, habit) = await _repositoryWithHabit();
    final startedAt = DateTime(2026, 11, 11, 16, 5);
    final endedAt = startedAt.add(const Duration(minutes: 25));
    final uri = Uri.https('sadar-web.vercel.app', '/', {
      'fc_version': '1',
      'fc_session': 'web-session-1',
      'fc_habit': habit.id.toString(),
      'fc_started': startedAt.millisecondsSinceEpoch.toString(),
      'fc_ended': endedAt.millisecondsSinceEpoch.toString(),
      'fc_duration': '25',
      'fc_status': 'completed',
    });

    final applied = await FocusClockCallbackHandler.apply(uri, repository);
    final date = DateFormat('yyyy-MM-dd').format(startedAt);
    final entry = (await repository.getEntriesForDateRange(date, date)).single;

    expect(applied, isTrue);
    expect(entry.habitId, habit.id);
    expect(entry.status, HabitStatus.yes);
    expect(entry.actualDurationMinutes, 25);
    expect(entry.source, 'focus_clock');
  });

  test('attributes a session crossing midnight to its start date', () async {
    final (repository, habit) = await _repositoryWithHabit();
    final startedAt = DateTime(2026, 11, 11, 23, 55);
    final endedAt = DateTime(2026, 11, 12, 0, 25);
    final uri = FocusSessionContract.buildSadarCompletedUri(
      FocusSessionResult(
        sessionId: 'session-midnight',
        habitId: habit.id,
        startedAt: startedAt,
        endedAt: endedAt,
        actualDurationMinutes: 30,
        status: 'completed',
      ),
    );

    final applied = await FocusClockCallbackHandler.apply(uri, repository);
    final startDate = DateFormat('yyyy-MM-dd').format(startedAt);
    final endDate = DateFormat('yyyy-MM-dd').format(endedAt);
    final entries = await repository.getEntriesForDateRange(
      startDate,
      startDate,
    );

    expect(applied, isTrue);
    expect(entries, hasLength(1));
    expect(entries.single.completedAt, endedAt);
    expect(entries.single.actualDurationMinutes, 30);
    expect(await repository.getEntriesForDateRange(endDate, endDate), isEmpty);
  });

  test(
    'sums separate focus sessions and ignores a duplicate callback',
    () async {
      final (repository, habit) = await _repositoryWithHabit();
      final endedAt = DateTime(2026, 11, 11, 16, 30);

      Uri callback(String sessionId, int minutes, DateTime end) =>
          FocusSessionContract.buildSadarCompletedUri(
            FocusSessionResult(
              sessionId: sessionId,
              habitId: habit.id,
              startedAt: end.subtract(Duration(minutes: minutes)),
              endedAt: end,
              actualDurationMinutes: minutes,
              status: 'completed',
            ),
          );

      await FocusClockCallbackHandler.apply(
        callback('session-a', 25, endedAt),
        repository,
      );
      await FocusClockCallbackHandler.apply(
        callback('session-b', 15, endedAt.add(const Duration(minutes: 20))),
        repository,
      );
      expect(
        await FocusClockCallbackHandler.apply(
          callback('session-b', 15, endedAt.add(const Duration(minutes: 20))),
          repository,
        ),
        isFalse,
      );
      expect(
        await FocusClockCallbackHandler.apply(
          callback('session-a', 25, endedAt),
          repository,
        ),
        isFalse,
      );
      await FocusClockCallbackHandler.apply(
        callback('session-c', 10, endedAt.add(const Duration(minutes: 20))),
        repository,
      );
      await FocusClockCallbackHandler.apply(
        callback('session-b', 15, endedAt.add(const Duration(minutes: 20))),
        repository,
      );

      final date = DateFormat('yyyy-MM-dd').format(endedAt);
      final entry = (await repository.getEntriesForDateRange(
        date,
        date,
      )).single;
      expect(entry.actualDurationMinutes, 50);
      expect(entry.valueCompleted, 50);
      expect(
        await repository.getFocusClockSessionsForDateRange(date, date),
        hasLength(3),
      );
    },
  );

  test('does not mark a cancelled external session complete', () async {
    final (repository, habit) = await _repositoryWithHabit();
    final now = DateTime(2026, 11, 11, 16, 30);
    final uri = FocusSessionContract.buildSadarCompletedUri(
      FocusSessionResult(
        sessionId: 'session-2',
        habitId: habit.id,
        startedAt: now.subtract(const Duration(minutes: 5)),
        endedAt: now,
        actualDurationMinutes: 5,
        status: 'cancelled',
      ),
    );

    final applied = await FocusClockCallbackHandler.apply(uri, repository);
    final date = DateFormat('yyyy-MM-dd').format(now);

    expect(applied, isFalse);
    expect(await repository.getEntriesForDateRange(date, date), isEmpty);
  });
}
