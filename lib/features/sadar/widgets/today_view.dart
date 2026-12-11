import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme.dart';
import '../../../models/daily_reflection.dart';
import '../../../models/habit.dart';
import '../../../models/habit_entry.dart';
import '../../../providers/sadar_providers.dart';
import '../../../services/shared_focus_goal_sync_service.dart';
import '../../../widgets/habit_icon.dart';
import 'future_self_widget.dart';
import 'habit_editor_sheet.dart';
import 'reflection_sheet.dart';
import 'sadar_ypt_focus_view.dart';

class TodayView extends ConsumerStatefulWidget {
  const TodayView({super.key});

  @override
  ConsumerState<TodayView> createState() => _TodayViewState();
}

class _TodayViewState extends ConsumerState<TodayView> {
  late Timer _clockTimer;
  late DateTime _currentTime;

  @override
  void initState() {
    super.initState();
    _currentTime = DateTime.now();
    _clockTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) {
        setState(() => _currentTime = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    super.dispose();
  }

  String _greeting() {
    final hour = _currentTime.hour;
    if (hour < 12) return 'Selamat pagi';
    if (hour < 17) return 'Selamat siang';
    return 'Selamat malam';
  }

  String get _todayStr {
    final y = _currentTime.year.toString().padLeft(4, '0');
    final m = _currentTime.month.toString().padLeft(2, '0');
    final d = _currentTime.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  void _openHabitEditor([Habit? habit]) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => HabitEditorSheet(
        habit: habit,
        onSaved: () => Navigator.of(ctx).pop(),
      ),
    );
  }

  void _openReflection(DailyReflection? existingReflection) {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ReflectionSheet(
        dateString: _todayStr,
        existingReflection: existingReflection,
        onSaved: () => Navigator.of(ctx).pop(),
      ),
    );
  }

  void _startYptFocus(Habit habit) {
    HapticFeedback.mediumImpact();
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => SadarYptFocusView(
          habit: habit,
          onClose: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  Future<void> _incrementCount(Habit habit, int delta) async {
    HapticFeedback.selectionClick();
    await ref
        .read(sadarRepoProvider)
        .incrementHabitCount(
          habitId: habit.id,
          dateString: _todayStr,
          delta: delta,
        );

    ref.invalidate(dailyFulfillmentProvider);
    ref.invalidate(whatIRepeatProvider);
    ref.invalidate(awarenessStatsProvider);
  }

  Future<void> _toggleComplete(Habit habit, HabitStatus currentStatus) async {
    HapticFeedback.mediumImpact();
    final repo = ref.read(sadarRepoProvider);

    if (habit.effectiveHabitType == 'progression') {
      if (currentStatus != HabitStatus.yes) {
        final step = habit.currentStep;
        final target = step.target;
        await repo.recordEntryStatus(
          habitId: habit.id,
          dateString: _todayStr,
          status: HabitStatus.yes,
          valueCompleted: target,
        );
        await repo.advanceProgression(habit.id);
        ref.invalidate(dailyFulfillmentProvider);
        ref.invalidate(whatIRepeatProvider);
        ref.invalidate(awarenessStatsProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                step.isRest
                    ? '💤 Rest Day tercatat! Lanjut ke jadwal berikutnya.'
                    : '🔥 ${step.title} selesai! Lanjut ke jadwal berikutnya.',
              ),
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        await repo.recordEntryStatus(
          habitId: habit.id,
          dateString: _todayStr,
          status: HabitStatus.unmarked,
          valueCompleted: 0,
        );
      }
      return;
    }

    final newStatus = currentStatus == HabitStatus.yes
        ? HabitStatus.unmarked
        : HabitStatus.yes;
    await repo.recordEntryStatus(
      habitId: habit.id,
      dateString: _todayStr,
      status: newStatus,
      valueCompleted: newStatus == HabitStatus.yes ? habit.target : 0,
    );

    ref.invalidate(dailyFulfillmentProvider);
    ref.invalidate(whatIRepeatProvider);
    ref.invalidate(awarenessStatsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final habitsAsync = ref.watch(habitsStreamProvider);
    final rangeQuery = DateRangeQuery(start: _todayStr, end: _todayStr);
    final entriesAsync = ref.watch(habitEntriesStreamProvider(rangeQuery));
    final reflectionAsync = ref.watch(dailyReflectionProvider(_todayStr));
    final sharedGoal = ref.watch(sharedFocusGoalProvider).valueOrNull;

    final entriesMap = <int, HabitEntry>{};
    entriesAsync.whenData((entries) {
      for (final e in entries) {
        entriesMap[e.habitId] = e;
      }
    });

    final timeFormatted = DateFormat('h:mm a').format(_currentTime);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Salutation & Low-Cortisol Strategic Prompt
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _greeting(),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppPalette.text,
                            letterSpacing: -0.5,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Alokasi energi · Tenang · Bermakna',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppPalette.textDim,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.card,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppPalette.stroke),
                    ),
                    child: Text(
                      timeFormatted,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                        color: AppPalette.textDim,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              if (sharedGoal != null) ...[
                InkWell(
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: AppPalette.card,
                      title: const Text('Tujuan utama dari Fitrah'),
                      content: Text(
                        [
                          if (sharedGoal.why?.trim().isNotEmpty == true)
                            sharedGoal.why!.trim(),
                          if (sharedGoal.targetDate != null)
                            'Target: ${sharedGoal.targetDate}',
                          'Kelola tujuan utama di Fitrah Launcher.',
                        ].join('\n\n'),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Tutup'),
                        ),
                      ],
                    ),
                  ),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppPalette.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppPalette.stroke),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.flag_outlined,
                          color: AppPalette.accent,
                          size: 19,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'TUJUAN UTAMA · FITRAH',
                                style: TextStyle(
                                  fontSize: 10,
                                  letterSpacing: 0.7,
                                  fontWeight: FontWeight.w700,
                                  color: AppPalette.textDim,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                sharedGoal.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppPalette.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.open_in_new_rounded,
                          size: 15,
                          color: AppPalette.textDim,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 2. Strategic Cue Card & List of Things
              habitsAsync.when(
                data: (habits) {
                  if (habits.isEmpty) {
                    return Column(
                      children: [
                        FutureSelfWidget(
                          size: FutureSelfWidgetSize.large,
                          dateString: _todayStr,
                        ),
                        const SizedBox(height: 20),
                        OutlinedButton.icon(
                          onPressed: () => _openHabitEditor(),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Pilih yang Bermakna Hari Ini'),
                        ),
                      ],
                    );
                  }

                  final completedHabits = habits
                      .where((h) => entriesMap[h.id]?.status == HabitStatus.yes)
                      .toList();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // FUTURE SELF LIVING WIDGET
                      FutureSelfWidget(
                        size: FutureSelfWidgetSize.large,
                        dateString: _todayStr,
                      ),

                      const SizedBox(height: 28),

                      // Section Divider
                      Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 13,
                            color: AppPalette.accentDim,
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'KEBIASAAN HARI INI',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: AppPalette.accentDim,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              height: 0.8,
                              color: AppPalette.stroke,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${completedHabits.length}/${habits.length}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppPalette.textDim,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: habits.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final habit = habits[index];
                          final entry = entriesMap[habit.id];
                          final isDone = entry?.status == HabitStatus.yes;
                          final habitColor = Color(habit.colorValue);
                          final habitType = habit.effectiveHabitType;

                          return _buildHabitCard(
                            habit: habit,
                            entry: entry,
                            isDone: isDone,
                            habitColor: habitColor,
                            habitType: habitType,
                          );
                        },
                      ),

                      const SizedBox(height: 18),

                      // + Add & Progress Line
                      Row(
                        children: [
                          Flexible(
                            child: TextButton.icon(
                              onPressed: () => _openHabitEditor(),
                              icon: const Icon(
                                Icons.add_rounded,
                                size: 16,
                                color: AppPalette.accent,
                              ),
                              label: const Text(
                                'Kebiasaan Baru',
                                style: TextStyle(
                                  color: AppPalette.accent,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${completedHabits.length}/${habits.length} selesai',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppPalette.textDim,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text(
                  'Error: $e',
                  style: const TextStyle(color: Color(0xFFEF4444)),
                ),
              ),

              // 4. Today's Reflection Card
              reflectionAsync.when(
                data: (reflection) {
                  final hasReflected =
                      reflection != null &&
                      (reflection.proudOfToday.isNotEmpty ||
                          reflection.note.isNotEmpty);

                  return InkWell(
                    onTap: () => _openReflection(reflection),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppPalette.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: hasReflected
                              ? AppPalette.accent.withValues(alpha: 0.4)
                              : AppPalette.stroke,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.favorite_border_rounded,
                                size: 18,
                                color: AppPalette.accent,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Refleksi',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppPalette.text,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  hasReflected
                                      ? _feelingLabel(reflection.feeling)
                                      : 'Rasa hari ini',
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: hasReflected
                                        ? AppPalette.accent
                                        : AppPalette.textDim,
                                    fontWeight: hasReflected
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          if (hasReflected &&
                              reflection.proudOfToday.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              '“${reflection.proudOfToday}”',
                              style: const TextStyle(
                                fontSize: 13,
                                fontStyle: FontStyle.italic,
                                color: AppPalette.text,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  String _feelingLabel(ReflectionFeeling feeling) {
    switch (feeling) {
      case ReflectionFeeling.proud:
        return 'Puas 🌟';
      case ReflectionFeeling.good:
        return 'Baik 🌿';
      case ReflectionFeeling.okay:
        return 'Cukup ☁️';
      case ReflectionFeeling.notSatisfied:
        return 'Evaluasi 🌧️';
    }
  }

  Widget _buildHabitCard({
    required Habit habit,
    required HabitEntry? entry,
    required bool isDone,
    required Color habitColor,
    required String habitType,
  }) {
    String title = habit.name;
    String subtitle = '';
    Widget? trailingAction;

    if (habitType == 'timed') {
      final whitelistStr = habit.allowedPackages.isNotEmpty
          ? ' • ${habit.allowedPackages.length} app'
          : '';
      final preferredTime = habit.preferredTime?.trim();
      subtitle =
          '${habit.target} min'
          '${preferredTime == null || preferredTime.isEmpty ? '' : ' • $preferredTime'}'
          '$whitelistStr';
      if (!isDone) {
        trailingAction = FilledButton.tonal(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            minimumSize: const Size(40, 30),
            backgroundColor: AppPalette.accent.withValues(alpha: 0.18),
            foregroundColor: AppPalette.accent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onPressed: () => _startYptFocus(habit),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.play_arrow_rounded, size: 15),
              SizedBox(width: 2),
              Text(
                'Play Timer',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        );
      }
    } else if (habitType == 'progression') {
      final step = habit.currentStep;
      if (step.isRest) {
        title = '${step.dayName} • Rest Day';
        subtitle = 'Pemulihan tubuh';
        if (!isDone) {
          trailingAction = FilledButton.tonal(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: const Size(40, 30),
              backgroundColor: const Color(0xFF6366F1).withValues(alpha: 0.2),
              foregroundColor: const Color(0xFF818CF8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () =>
                _toggleComplete(habit, entry?.status ?? HabitStatus.unmarked),
            child: const Text(
              'Rest',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          );
        }
      } else {
        title = '${step.dayName} • ${step.title}';
        subtitle = '${step.target}x repetisi';
        if (!isDone) {
          trailingAction = FilledButton.tonal(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: const Size(40, 30),
              backgroundColor: const Color(0xFFEAB308).withValues(alpha: 0.2),
              foregroundColor: const Color(0xFFFDE047),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () =>
                _toggleComplete(habit, entry?.status ?? HabitStatus.unmarked),
            child: Text(
              '${step.target}x Selesai',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          );
        }
      }
    } else if (habitType == 'hybrid') {
      subtitle = '${habit.hybridSets} Set @ ${habit.hybridDurationSeconds}s';
      if (!isDone) {
        trailingAction = FilledButton.tonal(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            minimumSize: const Size(40, 30),
            backgroundColor: const Color(0xFFEC4899).withValues(alpha: 0.2),
            foregroundColor: const Color(0xFFF472B6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onPressed: () => _startYptFocus(habit),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.timer_outlined, size: 14),
              SizedBox(width: 2),
              Text(
                'Mulai',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        );
      }
    } else {
      // count mode
      if (habit.target > 1) {
        final currentVal = entry?.valueCompleted ?? 0;
        subtitle = '$currentVal / ${habit.target} kali';
        trailingAction = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(
                Icons.remove_circle_outline_rounded,
                size: 18,
                color: Colors.white54,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
              onPressed: currentVal > 0
                  ? () => _incrementCount(habit, -1)
                  : null,
            ),
            Text(
              '$currentVal',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isDone ? const Color(0xFF0A2518) : AppPalette.textDim,
              ),
            ),
            IconButton(
              icon: const Icon(
                Icons.add_circle_outline_rounded,
                size: 18,
                color: AppPalette.accent,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
              onPressed: () => _incrementCount(habit, 1),
            ),
          ],
        );
      } else {
        subtitle = '1x Selesai';
      }
    }

    String badgeLabel = 'Hitung';
    Color badgeColor = const Color(0xFF3B82F6);
    if (habitType == 'timed') {
      badgeLabel = 'Fokus';
      badgeColor = AppPalette.accent;
    } else if (habitType == 'progression') {
      badgeLabel = 'Rutin';
      badgeColor = const Color(0xFFEAB308);
    } else if (habitType == 'hybrid') {
      badgeLabel = 'Hybrid';
      badgeColor = const Color(0xFFEC4899);
    }

    return InkWell(
      onTap: () => _openHabitEditor(habit),
      onLongPress: () => _openHabitEditor(habit),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isDone
              ? AppPalette.accentDim.withValues(alpha: 0.12)
              : AppPalette.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDone
                ? AppPalette.accent.withValues(alpha: 0.40)
                : AppPalette.stroke,
            width: isDone ? 1.2 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                // Checkbox Button
                InkWell(
                  onTap: () => _toggleComplete(
                    habit,
                    entry?.status ?? HabitStatus.unmarked,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: isDone ? AppPalette.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: isDone ? AppPalette.accent : AppPalette.outline,
                        width: 1.6,
                      ),
                    ),
                    child: isDone
                        ? const Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: Color(0xFF0A2518),
                          )
                        : null,
                  ),
                ),
                const SizedBox(width: 8),

                HabitIcon(iconKey: habit.iconKey, size: 18),
                const SizedBox(width: 8),

                // Title
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isDone ? FontWeight.w500 : FontWeight.w700,
                      color: isDone ? AppPalette.textDim : AppPalette.text,
                      decoration: isDone ? TextDecoration.lineThrough : null,
                      decorationColor: AppPalette.textDim,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),

                if (trailingAction != null) ...[
                  const SizedBox(width: 6),
                  trailingAction,
                ],

                // Edit options button
                IconButton(
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    size: 16,
                    color: Colors.white38,
                  ),
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  tooltip: 'Ubah',
                  onPressed: () => _openHabitEditor(habit),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      badgeLabel,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: badgeColor,
                      ),
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.textDim,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
