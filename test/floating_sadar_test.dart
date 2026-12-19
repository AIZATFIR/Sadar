import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:sadar/features/sadar/floating/floating_sadar.dart';
import 'package:sadar/models/task.dart';
import 'package:sadar/models/habit.dart';
import 'package:sadar/services/visible_focus_session.dart';
import 'package:sadar/features/sadar/widgets/sadar_timer_view.dart';
import 'package:sadar/providers/providers.dart';
import 'package:sadar/providers/sadar_providers.dart';

void main() {
  testWidgets(
    'floating panel keeps today tasks, collapses and restores without overflow',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final now = DateTime.now();
      final today = DateFormat('yyyy-MM-dd').format(now);
      final container = ProviderContainer(
        overrides: [
          floatingActivitiesProvider(
            today,
          ).overrideWith((ref) => Stream.value([])),
          eisenhowerTasksProvider.overrideWith(
            (ref) => Stream.value([
              Task()
                ..id = 1
                ..title = 'Read the current chapter'
                ..description = 'Chapter 4, pages 20–28'
                ..subtaskList = [
                  SubTask(title: 'Mark key ideas'),
                  SubTask(title: 'Write a short summary'),
                ]
                ..createdAt = now
                ..date = now,
              Task()
                ..id = 2
                ..title = 'Tomorrow only'
                ..createdAt = now
                ..date = now.add(const Duration(days: 1)),
            ]),
          ),
          dailyReflectionProvider(today).overrideWith((ref) async => null),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            builder: (context, child) => FloatingSadarHost(child: child!),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => Scaffold(
                        body: Center(
                          child: TextButton(
                            onPressed: () =>
                                container
                                        .read(floatingSadarProvider.notifier)
                                        .state =
                                    true,
                            child: const Text('Float this route'),
                          ),
                        ),
                      ),
                    ),
                  ),
                  child: const Text('Show panel'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Show panel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Float this route'));
      await tester.pump();
      expect(find.text('Read the current chapter'), findsOneWidget);
      expect(
        tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile).first)
            .subtitle,
        isNotNull,
      );
      expect(find.textContaining('Chapter 4'), findsOneWidget);
      expect(find.textContaining('Mark key ideas'), findsOneWidget);
      expect(find.text('Tomorrow only'), findsNothing);
      await tester.tap(find.byTooltip('Ciutkan panel'));
      await tester.pump();
      expect(find.text('Read the current chapter'), findsNothing);
      expect(find.byTooltip('Buka panel Sadar'), findsOneWidget);
      await tester.tap(find.byTooltip('Buka panel Sadar'));
      await tester.pump();
      expect(find.text('Read the current chapter'), findsOneWidget);
      await tester.tap(find.byTooltip('Kembali ke aplikasi'));
      await tester.pump();
      expect(find.text('Read the current chapter'), findsNothing);
      expect(find.text('Float this route'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    },
  );
  testWidgets(
    'fallback focus timer publishes remaining time and clears on close',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final habit = Habit()
        ..id = 73
        ..name = 'Current focus'
        ..colorValue = 0xff64756c
        ..iconKey = 'focus'
        ..target = 20;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: SadarTimerView(habit: habit, onClose: () {}),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      final session = container.read(visibleFocusSessionProvider);
      expect(session?.timer.habitName, 'Current focus');
      expect(session?.timer.isRunning, true);
      expect(session!.timer.remainingSeconds, lessThanOrEqualTo(1200));
      session.togglePause();
      await tester.pump();
      expect(container.read(visibleFocusSessionProvider)?.timer.isPaused, true);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(container.read(visibleFocusSessionProvider), isNull);
    },
  );
}
