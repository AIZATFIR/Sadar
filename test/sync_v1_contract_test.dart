import 'package:flutter_test/flutter_test.dart';
import 'package:sadar/core/time_math.dart';
import 'package:sadar/domain/activity_sync_codec.dart';
import 'package:sadar/domain/habit_sync_codec.dart';
import 'package:sadar/domain/reflection_sync_codec.dart';
import 'package:sadar/domain/sync_operation.dart';
import 'package:sadar/models/activity.dart';
import 'package:sadar/models/daily_reflection.dart';
import 'package:sadar/models/habit.dart';
import 'package:sadar/models/habit_entry.dart';

void main() {
  final now = DateTime.utc(2026, 12, 7, 12);

  SyncOperation operation(
    String type,
    String key,
    int baseRevision,
    Map<String, Object?> payload,
  ) => SyncOperation.create(
    operationId: 'operation-$type-$key',
    sourceStoreId: 'sadar-device',
    entityType: type,
    entityKey: key,
    baseRevision: baseRevision,
    payload: payload,
    updatedAtUtc: now,
  );

  void expectRoundTrip(SyncOperation value) {
    expect(SyncOperation.decode(value.encode()).payloadHash, value.payloadHash);
    expect(value.updatedAtUtc.isUtc, isTrue);
    expect(value.payloadHash, hasLength(64));
  }

  test('Sadar exposes the shared Firestore sync_v1 entity types', () {
    expect(
      SyncOperation.supportedEntityTypes,
      containsAll({'goal', 'activity', 'habit', 'habitEntry', 'reflection'}),
    );
  });

  test('activity payload uses the ecosystem v1 field set', () {
    final activity = Activity()
      ..title = 'Belajar LKS'
      ..startMinute = 600
      ..endMinute = 630
      ..ampmHalf = AmPmHalf.pm
      ..date = DateTime(2026, 12, 7)
      ..colorValue = 0xff335577
      ..revision = 1
      ..createdAt = now
      ..updatedAt = now;
    final payload = activitySyncPayload(activity);

    expect(
      payload.keys,
      unorderedEquals({
        'id',
        'title',
        'date',
        'startMinute',
        'endMinute',
        'ampmHalf',
        'description',
        'iconKey',
        'colorValue',
        'recurrence',
        'groupId',
        'importance',
        'deadline',
        'isCompleted',
        'actualDurationSeconds',
        'isLocked',
        'excludedDates',
        'createdAtUtc',
        'updatedAtUtc',
        'revision',
      }),
    );
    final activityOperation = operation(
      'activity',
      activity.syncId,
      0,
      payload,
    );
    expect(
      activityFromSyncPayload(
        Map<String, dynamic>.from(activityOperation.payload),
      ).syncId,
      activity.syncId,
    );
    expectRoundTrip(activityOperation);
  });

  test('habit and completion payloads use the shared v1 field sets', () {
    final habit = Habit()
      ..name = 'Belajar LKS'
      ..colorValue = 0xff335577
      ..createdAt = now;
    final habitPayload = encodeHabitSyncPayload(habit, revision: 1);
    expect(
      habitPayload.keys,
      unorderedEquals({
        'id',
        'name',
        'iconKey',
        'target',
        'unit',
        'thingType',
        'habitType',
        'progressionPlanJson',
        'currentProgressionIndex',
        'hybridSets',
        'hybridDurationSeconds',
        'hybridRestSeconds',
        'category',
        'preferredTime',
        'timerEnabled',
        'colorValue',
        'recurrence',
        'orderIndex',
        'isArchived',
        'createdAtUtc',
        'updatedAtUtc',
        'revision',
      }),
    );
    final habitOperation = operation('habit', habit.syncId, 0, habitPayload);
    expect(
      decodeHabitSyncPayload(
        Map<String, dynamic>.from(habitOperation.payload),
      ).syncId,
      habit.syncId,
    );
    expectRoundTrip(habitOperation);

    final entry = HabitEntry()
      ..habitId = habit.id
      ..dateString = '2026-12-07'
      ..updatedAt = now;
    final entryPayload = encodeHabitEntrySyncPayload(
      entry,
      habitSyncId: habit.syncId,
      revision: 1,
    );
    expect(
      entryPayload.keys,
      unorderedEquals({
        'id',
        'habitId',
        'dateString',
        'status',
        'valueCompleted',
        'targetSnapshot',
        'actualDurationMinutes',
        'actualDurationSeconds',
        'completedAtUtc',
        'source',
        'note',
        'progressionCompletionSnapshotJson',
        'createdAtUtc',
        'updatedAtUtc',
        'revision',
      }),
    );
    final entryOperation = operation(
      'habitEntry',
      entry.syncId,
      0,
      entryPayload,
    );
    expect(
      decodeHabitEntrySyncPayload(
        Map<String, dynamic>.from(entryOperation.payload),
        localHabitId: habit.id,
      ).syncId,
      entry.syncId,
    );
    expectRoundTrip(entryOperation);
  });

  test('reflection payload uses the shared v1 field set', () {
    final reflection = DailyReflection()
      ..dateString = '2026-12-07'
      ..updatedAt = now;
    final payload = encodeReflectionSyncPayload(reflection);
    expect(
      payload.keys,
      unorderedEquals({
        'id',
        'feeling',
        'proudOfToday',
        'note',
        'completedCount',
        'totalCount',
        'updatedAtUtc',
        'revision',
      }),
    );
    expectRoundTrip(operation('reflection', reflection.dateString, 0, payload));
  });
}
