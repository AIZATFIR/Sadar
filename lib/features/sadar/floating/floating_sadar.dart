import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:window_manager/window_manager.dart';

import 'sadar_floating_pip_stub.dart'
    if (dart.library.js_interop) 'sadar_floating_pip_web.dart';

import '../../../core/time_math.dart';
import '../../../models/activity.dart';
import '../../../models/habit_entry.dart';
import '../../../models/task.dart';
import '../../../providers/providers.dart';
import '../../../providers/sadar_providers.dart';
import '../../../services/sadar_timer_engine.dart';
import '../../../services/visible_focus_session.dart';
import '../../../services/focus_clock_shared_plan_service.dart';

bool get _desktop =>
    !kIsWeb &&
    {
      TargetPlatform.linux,
      TargetPlatform.windows,
      TargetPlatform.macOS,
    }.contains(defaultTargetPlatform);
bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
const _channel = MethodChannel('com.aizatfir.sadar/floating');

final floatingSadarProvider = StateProvider<bool>((ref) => false);
final floatingActivitiesProvider =
    StreamProvider.family<List<Activity>, String>((ref, day) {
      return ref.watch(activityRepoProvider).watchByDate(DateTime.parse(day));
    });

class FloatingSadarHost extends ConsumerStatefulWidget {
  const FloatingSadarHost({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<FloatingSadarHost> createState() => _FloatingSadarHostState();
}

class _FloatingSadarHostState extends ConsumerState<FloatingSadarHost>
    with WidgetsBindingObserver {
  bool _compact = false;
  bool _busy = false;
  bool _pendingPermission = false;
  bool _nativeVisible = false;
  bool _webPiPOpen = false;
  Offset _position = const Offset(16, 16);
  Rect? _savedBounds;
  Timer? _tick;
  DateTime _now = DateTime.now();
  Map<String, Object?> _snapshot = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && ref.read(floatingSadarProvider)) {
        if (kIsWeb && _webPiPOpen && !sadarFloatingPipIsOpen) {
          _webPiPOpen = false;
          ref.read(floatingSadarProvider.notifier).state = false;
        }
        setState(() => _now = DateTime.now());
      }
    });
    ref.listenManual(floatingSadarProvider, (_, enabled) {
      unawaited(_changeMode(enabled));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _android) unawaited(_refreshNativeState());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _pendingPermission) {
      _pendingPermission = false;
      unawaited(_startAndroid());
    } else if (state == AppLifecycleState.resumed && _android) {
      unawaited(_refreshNativeState());
    }
  }

  Future<void> _refreshNativeState() async {
    final visible = await _channel.invokeMethod<bool>('isVisible') ?? false;
    if (!mounted) return;
    _nativeVisible = visible;
    ref.read(floatingSadarProvider.notifier).state = visible;
  }

  Future<void> _startAndroid() async {
    try {
      if (await _channel.invokeMethod<bool>('hasPermission') != true) {
        ref.read(floatingSadarProvider.notifier).state = false;
        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(
              content: Text(
                'Izinkan Sadar tampil di atas aplikasi, lalu aktifkan panel lagi.',
              ),
            ),
          );
        }
        return;
      }
      await _channel.invokeMethod<void>('show', _snapshot);
      _nativeVisible = true;
    } on PlatformException catch (error) {
      ref.read(floatingSadarProvider.notifier).state = false;
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(error.message ?? 'Panel belum dapat dibuka.')),
        );
      }
    }
  }

  Future<void> _changeMode(bool enabled) async {
    if (_android && enabled == _nativeVisible) return;
    if (_busy) return;
    _busy = true;
    try {
      if (_android) {
        if (!enabled) {
          _nativeVisible = false;
          await _channel.invokeMethod<void>('hide');
        } else if (await _channel.invokeMethod<bool>('hasPermission') == true) {
          await _startAndroid();
        } else {
          _pendingPermission = true;
          await _channel.invokeMethod<void>('requestPermission');
        }
      } else if (kIsWeb) {
        if (enabled && sadarFloatingPipSupported) {
          final opened = await openSadarFloatingPip(jsonEncode(_snapshot));
          if (!opened) {
            _webPiPOpen = false;
            if (mounted) {
              setState(() {});
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                const SnackBar(
                  content: Text(
                    'Jendela PiP tidak tersedia. Panel tetap bisa dipakai di Sadar.',
                  ),
                ),
              );
            }
          } else {
            _webPiPOpen = true;
            if (mounted) setState(() {});
          }
        } else {
          closeSadarFloatingPip();
          _webPiPOpen = false;
          if (enabled && mounted) {
            setState(() {});
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              const SnackBar(
                content: Text(
                  'Browser ini tidak mendukung panel di atas aplikasi lain. Panel tetap tampil di Sadar.',
                ),
              ),
            );
          }
        }
      } else if (_desktop) {
        if (enabled) {
          _savedBounds = await windowManager.getBounds();
          await windowManager.setMinimumSize(const Size(48, 48));
          await windowManager.setTitleBarStyle(TitleBarStyle.hidden);
          await windowManager.setAlwaysOnTop(true);
          await windowManager.setResizable(false);
          await windowManager.setSize(const Size(320, 380));
          await windowManager.setPosition(const Offset(24, 40));
          await windowManager.show();
        } else {
          await windowManager.setAlwaysOnTop(false);
          await windowManager.setTitleBarStyle(TitleBarStyle.normal);
          await windowManager.setResizable(true);
          await windowManager.setMinimumSize(const Size(540, 600));
          if (_savedBounds != null) {
            await windowManager.setBounds(_savedBounds!);
          }
          _compact = false;
        }
      }
    } catch (error) {
      ref.read(floatingSadarProvider.notifier).state = false;
      if (_desktop) {
        await windowManager.setAlwaysOnTop(false);
        await windowManager.setTitleBarStyle(TitleBarStyle.normal);
        await windowManager.setResizable(true);
        await windowManager.setMinimumSize(const Size(540, 600));
        if (_savedBounds != null) await windowManager.setBounds(_savedBounds!);
      }
      debugPrint('Floating Sadar: $error');
    } finally {
      _busy = false;
    }
  }

  Future<void> _collapse() async {
    setState(() => _compact = !_compact);
    if (_desktop) {
      await windowManager.setSize(
        _compact ? const Size(48, 48) : const Size(320, 380),
      );
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final day = DateFormat('yyyy-MM-dd').format(_now);
    final habits = ref.watch(habitsStreamProvider).valueOrNull ?? [];
    final entries =
        ref
            .watch(
              habitEntriesStreamProvider(DateRangeQuery(start: day, end: day)),
            )
            .valueOrNull ??
        [];
    final recorded = entries
        .where((e) => e.status != HabitStatus.unmarked)
        .map((e) => e.habitId)
        .toSet();
    final pendingHabits = habits
        .where((h) => !h.isArchived && !recorded.contains(h.id))
        .take(5)
        .toList();
    final activities =
        ref.watch(floatingActivitiesProvider(day)).valueOrNull ?? [];
    final tasks = ref.watch(eisenhowerTasksProvider).valueOrNull ?? [];
    final sharedPlan =
        ref.watch(sharedFocusClockDayPlanProvider(day)).valueOrNull ??
        const SharedFocusDayPlan();
    final note =
        ref.watch(dailyReflectionProvider(day)).valueOrNull?.note ?? '';
    final preview = ref.watch(visibleFocusSessionProvider);
    final TimerState timer =
        preview?.timer ?? ref.watch<TimerState>(timerEngineProvider);
    final minute = _now.hour * 60 + _now.minute;
    int start(Activity a) =>
        a.startMinute + (a.ampmHalf == AmPmHalf.pm ? 720 : 0);
    int end(Activity a) => a.endMinute + (a.ampmHalf == AmPmHalf.pm ? 720 : 0);
    int taskStart(Task task) =>
        task.startMinute! + (task.ampmHalf == AmPmHalf.pm ? 720 : 0);
    int taskEnd(Task task) =>
        task.endMinute! + (task.ampmHalf == AmPmHalf.pm ? 720 : 0);
    String formatMinute(int minute) =>
        '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
    bool isTodayTask(Task task) =>
        task.date == null || DateFormat('yyyy-MM-dd').format(task.date!) == day;
    final scheduled = activities.where((a) => !a.isCompleted).toList()
      ..sort((a, b) => start(a).compareTo(start(b)));
    final current = scheduled
        .where((a) => start(a) <= minute && end(a) > minute)
        .firstOrNull;
    final next = scheduled.where((a) => start(a) > minute).firstOrNull;
    final sharedActivities = sharedPlan.activities;
    final sharedTasks = sharedPlan.tasks.where((task) => !task.isCompleted);
    final sharedCurrent = sharedActivities
        .where((a) => a.start <= minute && a.end > minute)
        .firstOrNull;
    final sharedNext = sharedActivities
        .where((a) => a.start > minute)
        .firstOrNull;
    final currentActivitySyncId = sharedCurrent?.syncId ?? current?.syncId;
    final nextActivitySyncId = sharedNext?.syncId ?? next?.syncId;
    final currentTask = current == null
        ? null
        : tasks
              .where(
                (task) =>
                    !task.isCompleted &&
                    isTodayTask(task) &&
                    task.activityId == current.id &&
                    task.startMinute != null &&
                    task.endMinute != null &&
                    taskStart(task) <= minute &&
                    taskEnd(task) > minute,
              )
              .firstOrNull;
    final sharedCurrentTask = sharedTasks
        .where(
          (task) =>
              task.activitySyncId == currentActivitySyncId &&
              task.start != null &&
              task.end != null &&
              task.start! <= minute &&
              task.end! > minute,
        )
        .firstOrNull;
    final currentNextTasks =
        current == null
              ? <Task>[]
              : tasks.where((task) {
                  return !task.isCompleted &&
                      isTodayTask(task) &&
                      task.activityId == current.id &&
                      task.startMinute != null &&
                      task.endMinute != null &&
                      taskStart(task) > minute;
                }).toList()
          ..sort((a, b) => taskStart(a).compareTo(taskStart(b)));
    final nextTasks =
        next == null
              ? <Task>[]
              : tasks.where((task) {
                  return !task.isCompleted &&
                      isTodayTask(task) &&
                      task.activityId == next.id &&
                      task.startMinute != null &&
                      task.endMinute != null;
                }).toList()
          ..sort((a, b) => taskStart(a).compareTo(taskStart(b)));
    final nextTask = currentNextTasks.firstOrNull ?? nextTasks.firstOrNull;
    final sharedNextTask =
        sharedTasks
            .where(
              (task) =>
                  task.start != null &&
                  task.end != null &&
                  task.start! > minute &&
                  (task.activitySyncId == currentActivitySyncId ||
                      task.activitySyncId == nextActivitySyncId ||
                      task.activitySyncId == null),
            )
            .toList()
          ..sort((a, b) => a.start!.compareTo(b.start!));
    final sharedUpcomingTask = sharedNextTask.firstOrNull;
    final sharedUpcomingProject = sharedUpcomingTask == null
        ? null
        : sharedUpcomingTask.activitySyncId == currentActivitySyncId
        ? sharedCurrent?.title ?? current?.title
        : sharedNext?.title ?? next?.title;
    final nextTitle = sharedUpcomingTask == null
        ? sharedNext?.title ?? nextTask?.title ?? next?.title ?? ''
        : [
            if (sharedUpcomingProject?.isNotEmpty == true)
              sharedUpcomingProject,
            sharedUpcomingTask.title,
          ].join(' · ');
    final nextStart =
        sharedNextTask.firstOrNull?.start ??
        sharedNext?.start ??
        (nextTask != null
            ? taskStart(nextTask)
            : next == null
            ? null
            : start(next));
    final nextLabel = nextStart == null
        ? nextTitle
        : '${formatMinute(nextStart)} · $nextTitle';
    final displayedTask =
        sharedCurrent == null &&
            (!timer.isActive || timer.habitName == currentTask?.title)
        ? currentTask
        : null;
    final sharedDisplayedTask =
        !timer.isActive || timer.habitName == sharedCurrentTask?.title
        ? sharedCurrentTask
        : null;
    final visibleTasks =
        tasks
            .where(
              (t) =>
                  !t.isCompleted &&
                  isTodayTask(t) &&
                  t.id != displayedTask?.id &&
                  t.id != nextTask?.id &&
                  ((current != null && t.activityId == current.id) ||
                      (t.activityId == null &&
                          (t.date == null ||
                              DateFormat('yyyy-MM-dd').format(t.date!) ==
                                  day))),
            )
            .toList()
          ..sort((a, b) {
            final aStart = a.startMinute == null ? 1441 : taskStart(a);
            final bStart = b.startMinute == null ? 1441 : taskStart(b);
            return aStart.compareTo(bStart);
          });
    final allTasks =
        tasks.where((task) => !task.isCompleted && isTodayTask(task)).toList()
          ..sort((a, b) {
            final aStart = a.startMinute == null ? 1441 : taskStart(a);
            final bStart = b.startMinute == null ? 1441 : taskStart(b);
            return aStart.compareTo(bStart);
          });
    final sharedVisibleTasks =
        sharedTasks
            .where(
              (task) =>
                  task.syncId != sharedDisplayedTask?.syncId &&
                  task.syncId != sharedNextTask.firstOrNull?.syncId,
            )
            .toList()
          ..sort((a, b) => (a.start ?? 1441).compareTo(b.start ?? 1441));
    if (sharedVisibleTasks.length > 5) {
      sharedVisibleTasks.removeRange(5, sharedVisibleTasks.length);
    }
    final localActivitySyncIds = scheduled.map((a) => a.syncId).toSet();
    final nativeActivities = [
      ...scheduled.map(
        (a) => {
          'id': a.id,
          'syncId': a.syncId,
          'title': a.title,
          'start': start(a),
          'end': end(a),
          'note': a.description,
        },
      ),
      ...sharedActivities
          .where((a) => !localActivitySyncIds.contains(a.syncId))
          .map(
            (a) => {
              'id': null,
              'syncId': a.syncId,
              'title': a.title,
              'start': a.start,
              'end': a.end,
              'note': a.description,
            },
          ),
    ]..sort((a, b) => (a['start'] as int).compareTo(b['start'] as int));
    final title = timer.isActive
        ? timer.habitName
        : sharedDisplayedTask?.title ??
              sharedCurrentTask?.title ??
              sharedCurrent?.title ??
              displayedTask?.title ??
              current?.title ??
              '';
    final currentEndMinute =
        sharedDisplayedTask?.end ??
        sharedCurrentTask?.end ??
        sharedCurrent?.end ??
        (displayedTask != null
            ? taskEnd(displayedTask)
            : current == null
            ? null
            : end(current));
    final remaining = timer.isActive
        ? timer.remainingSeconds
        : currentEndMinute == null
        ? null
        : DateTime(
            _now.year,
            _now.month,
            _now.day,
          ).add(Duration(minutes: currentEndMinute)).difference(_now).inSeconds;
    final details = [
      if (sharedDisplayedTask?.description.trim().isNotEmpty == true)
        sharedDisplayedTask!.description.trim(),
      if (sharedCurrentTask?.description.trim().isNotEmpty == true)
        sharedCurrentTask!.description.trim(),
      if (sharedCurrent?.description.trim().isNotEmpty == true)
        sharedCurrent!.description.trim(),
      if (displayedTask?.description?.trim().isNotEmpty == true)
        displayedTask!.description!.trim(),
      if (current?.description.trim().isNotEmpty == true &&
          sharedCurrent == null)
        current!.description,
      if (note.trim().isNotEmpty) note,
    ].join('\n');
    _snapshot = {
      'day': day,
      'reflectionNote': note,
      'habits': pendingHabits.map((h) => h.name).toList(),
      'title': title,
      'category': sharedDisplayedTask?.category,
      'next': nextLabel,
      'note': details,
      'tasks': [
        ...visibleTasks.map((t) => t.title),
        ...sharedVisibleTasks.map(
          (t) => t.category?.isNotEmpty == true
              ? '${t.category} · ${t.title}'
              : t.title,
        ),
      ],
      'visibleTaskDetails': [
        ...visibleTasks.map(
          (t) => {
            'title': t.title,
            'start': t.startMinute == null ? null : taskStart(t),
            'note': t.description ?? '',
            'steps': t.subtaskList
                .where((step) => !step.isCompleted)
                .take(2)
                .map((step) => step.title)
                .toList(),
          },
        ),
        ...sharedVisibleTasks.map(
          (t) => {
            'title': t.title,
            'start': t.start,
            'note': t.description,
            'category': t.category,
            'colorValue': t.colorValue,
          },
        ),
      ],
      'allTasks': [
        ...allTasks.map(
          (t) => {
            'id': t.id,
            'title': t.title,
            'activityId': t.activityId,
            'activitySyncId': activities
                .where((a) => a.id == t.activityId)
                .firstOrNull
                ?.syncId,
            'start': t.startMinute == null ? null : taskStart(t),
            'end': t.endMinute == null ? null : taskEnd(t),
            'note': t.description ?? '',
            'steps': t.subtaskList
                .where((step) => !step.isCompleted)
                .take(2)
                .map((step) => step.title)
                .toList(),
            'colorValue': null,
          },
        ),
        ...sharedTasks.map(
          (t) => {
            'id': t.syncId,
            'title': t.title,
            'activityId': null,
            'activitySyncId': t.activitySyncId,
            'start': t.start,
            'end': t.end,
            'note': t.description,
            'colorValue': t.colorValue,
            'category': t.category,
          },
        ),
      ],
      'sharedTasks': sharedVisibleTasks
          .map(
            (t) => {
              'id': t.syncId,
              'title': t.title,
              'activitySyncId': t.activitySyncId,
              'start': t.start,
              'end': t.end,
              'note': t.description,
              'colorValue': t.colorValue,
              'category': t.category,
            },
          )
          .toList(),
      'timerActive': timer.isActive,
      'paused': timer.isPaused,
      'remainingSeconds': remaining ?? 0,
      'deadlineMs': remaining == null
          ? 0
          : _now.millisecondsSinceEpoch + remaining * 1000,
      'activities': nativeActivities,
    };
    if (_nativeVisible) {
      unawaited(
        _channel.invokeMethod<void>('update', _snapshot).catchError((
          Object error,
        ) {
          debugPrint('Floating snapshot update: $error');
        }),
      );
    }
    if (kIsWeb && _webPiPOpen) {
      updateSadarFloatingPip(jsonEncode(_snapshot));
    }
    final enabled = ref.watch(floatingSadarProvider);
    final app = Offstage(
      offstage: _desktop && enabled,
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: _desktop && enabled ? (_savedBounds?.width ?? 820) : null,
        maxWidth: _desktop && enabled ? (_savedBounds?.width ?? 820) : null,
        minHeight: _desktop && enabled ? (_savedBounds?.height ?? 720) : null,
        maxHeight: _desktop && enabled ? (_savedBounds?.height ?? 720) : null,
        child: widget.child,
      ),
    );
    if (!enabled || _android || (kIsWeb && _webPiPOpen)) {
      return LayoutBuilder(builder: (context, box) => Stack(children: [app]));
    }
    final scheme = Theme.of(context).colorScheme;
    Widget panel = Material(
      color: scheme.surface,
      elevation: 6,
      borderRadius: BorderRadius.circular(_compact ? 24 : 18),
      clipBehavior: Clip.antiAlias,
      child: _compact
          ? IconButton(
              tooltip: 'Buka panel Sadar',
              onPressed: _collapse,
              icon: const Icon(Icons.track_changes_rounded),
            )
          : Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) {
                    if (_desktop) unawaited(windowManager.startDragging());
                  },
                  onPanUpdate: (event) {
                    if (!_desktop) setState(() => _position += event.delta);
                  },
                  child: Row(
                    children: [
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Text(
                          'Sadar',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Ciutkan panel',
                        onPressed: _collapse,
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      IconButton(
                        tooltip: 'Kembali ke aplikasi',
                        onPressed: () =>
                            ref.read(floatingSadarProvider.notifier).state =
                                false,
                        icon: const Icon(Icons.open_in_full_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    children: [
                      if (title.isNotEmpty) ...[
                        Text(
                          timer.isPaused ? 'Dijeda' : 'Sekarang',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (remaining != null)
                          Text(
                            '${(remaining ~/ 60).toString().padLeft(2, '0')}:${(remaining % 60).toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              fontSize: 34,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        if (timer.isActive)
                          Row(
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () {
                                  if (preview != null) {
                                    preview.togglePause();
                                    return;
                                  }
                                  final engine = ref.read(
                                    timerEngineProvider.notifier,
                                  );
                                  timer.isRunning
                                      ? engine.pause()
                                      : engine.resume();
                                },
                                icon: Icon(
                                  timer.isRunning
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                ),
                                label: Text(
                                  timer.isRunning ? 'Jeda' : 'Lanjut',
                                ),
                              ),
                            ],
                          ),
                      ],
                      if (nextLabel.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            'Berikutnya · $nextLabel',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      for (final task in visibleTasks)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            task.startMinute == null
                                ? task.title
                                : '${formatMinute(taskStart(task))} · ${task.title}',
                          ),
                          subtitle: _taskDetailText(
                            task.description,
                            task.subtaskList
                                .where((step) => !step.isCompleted)
                                .take(2)
                                .map((step) => step.title)
                                .join(' · '),
                            scheme.onSurfaceVariant,
                          ),
                          value: false,
                          onChanged: (_) => ref
                              .read(taskRepoProvider)
                              .toggleCompletion(task.id),
                        ),
                      for (final task in sharedVisibleTasks)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (task.colorValue != null) ...[
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Color(task.colorValue!),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${task.start == null ? '' : '${formatMinute(task.start!)} · '}${task.category?.isNotEmpty == true ? '${task.category} · ' : ''}${task.title}',
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    if (task.description.trim().isNotEmpty)
                                      Text(
                                        task.description.trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: scheme.onSurfaceVariant,
                                          fontSize: 13,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (pendingHabits.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.only(top: 12),
                          child: Text('Belum dicatat hari ini'),
                        ),
                        for (final habit in pendingHabits)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              habit.name,
                              style: const TextStyle(fontSize: 17),
                            ),
                          ),
                      ],
                      if (details.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: SelectableText(
                            details,
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      if (title.isEmpty &&
                          next == null &&
                          visibleTasks.isEmpty &&
                          sharedVisibleTasks.isEmpty &&
                          pendingHabits.isEmpty &&
                          details.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            'Belum ada kegiatan.',
                            style: TextStyle(fontSize: 20),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
    panel = Overlay.wrap(child: panel);
    if (_desktop) {
      if (_compact) {
        panel = GestureDetector(
          onPanStart: (_) => windowManager.startDragging(),
          child: panel,
        );
      }
      return LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            app,
            Positioned.fill(
              child: Scaffold(body: SizedBox.expand(child: panel)),
            ),
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final width = _compact ? 48.0 : (box.maxWidth - 24).clamp(48.0, 320.0);
        final height = _compact
            ? 48.0
            : (box.maxHeight - 24).clamp(48.0, 380.0);
        final x = _position.dx.clamp(
          0.0,
          (box.maxWidth - width).clamp(0.0, double.infinity),
        );
        final y = _position.dy.clamp(
          0.0,
          (box.maxHeight - height).clamp(0.0, double.infinity),
        );
        return Stack(
          children: [
            app,
            Positioned(
              left: x,
              top: y,
              width: width,
              height: height,
              child: GestureDetector(
                onPanUpdate: _compact
                    ? (e) => setState(() => _position = Offset(x, y) + e.delta)
                    : null,
                child: panel,
              ),
            ),
          ],
        );
      },
    );
  }
}

Widget? _taskDetailText(String? note, String steps, Color color) {
  final lines = [
    if (note?.trim().isNotEmpty == true) note!.trim(),
    if (steps.isNotEmpty) steps,
  ];
  if (lines.isEmpty) return null;
  return Text(
    lines.join(' · '),
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(color: color),
  );
}
