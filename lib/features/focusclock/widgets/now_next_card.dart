import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/time_math.dart';
import '../../../models/activity.dart';
import '../../../providers/providers.dart';
import '../../activity_detail/activity_detail_sheet.dart';
import 'focus_session_view.dart';

class NowNextCard extends ConsumerWidget {
  const NowNextCard({
    super.key,
    required this.activities,
    required this.now,
    required this.date,
  });

  final List<Activity> activities;
  final DateTime now;
  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final is24h = ref.watch(
      settingsProvider.select((s) => s.valueOrNull?.is24hTime ?? false),
    );
    final half = halfOfNow(now);
    final nowMinute = minuteOfHalf(now);
    final isToday = dateOnly(date) == dateOnly(now);
    final isFutureDate = dateOnly(date).isAfter(dateOnly(now));

    Activity? current;
    Activity? next;

    if (isToday) {
      for (final activity in activities) {
        if (!activity.isCompleted &&
            activity.ampmHalf == half &&
            nowMinute >= activity.startMinute &&
            nowMinute < activity.endMinute) {
          current = activity;
          break;
        }
      }
    }

    if (isToday || isFutureDate) {
      final upcoming =
          activities.where((activity) {
            if (activity.isCompleted || identical(activity, current))
              return false;
            if (isFutureDate) return true;
            if (activity.ampmHalf == half)
              return activity.startMinute > nowMinute;
            return half == AmPmHalf.am && activity.ampmHalf == AmPmHalf.pm;
          }).toList()..sort((a, b) {
            final halfOrder = a.ampmHalf.index.compareTo(b.ampmHalf.index);
            return halfOrder != 0
                ? halfOrder
                : a.startMinute.compareTo(b.startMinute);
          });
      if (upcoming.isNotEmpty) next = upcoming.first;
    }

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 620),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppPalette.card.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: current == null
                ? _AgendaSummary(next: next, is24h: is24h)
                : _CurrentSummary(activity: current, nowMinute: nowMinute),
          ),
          const SizedBox(width: 12),
          if (current != null)
            FilledButton.icon(
              onPressed: () {
                HapticFeedback.mediumImpact();
                Navigator.of(context).push(
                  PageRouteBuilder<void>(
                    pageBuilder: (_, __, ___) => FocusSessionView(
                      activity: current!,
                      onClose: () => Navigator.of(context).pop(),
                    ),
                    transitionsBuilder: (_, animation, __, child) =>
                        FadeTransition(opacity: animation, child: child),
                  ),
                );
              },
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: const Text('Mulai'),
            )
          else
            FilledButton.icon(
              onPressed: () => _addActivity(context, now, date),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Tambah'),
            ),
        ],
      ),
    );
  }

  Future<void> _addActivity(
    BuildContext context,
    DateTime now,
    DateTime date,
  ) async {
    HapticFeedback.selectionClick();
    final start = snap5(minuteOfHalf(now)).clamp(0, 715);
    final createdAt = DateTime.now();
    final activity = Activity()
      ..title = ''
      ..startMinute = start
      ..endMinute = (start + 30).clamp(start + 5, 720)
      ..ampmHalf = halfOfNow(now)
      ..date = dateOnly(date)
      ..colorValue = AppPalette.accent.toARGB32()
      ..description = ''
      ..recurrence = 'none'
      ..createdAt = createdAt
      ..updatedAt = createdAt;
    await showActivityDetailSheet(
      context,
      activity: activity,
      mode: DetailMode.create,
    );
  }
}

class _CurrentSummary extends StatelessWidget {
  const _CurrentSummary({required this.activity, required this.nowMinute});

  final Activity activity;
  final int nowMinute;

  @override
  Widget build(BuildContext context) {
    final color = Color(activity.colorValue);
    final remaining = (activity.endMinute - nowMinute).clamp(0, 720);
    return Row(
      children: [
        Icon(Icons.track_changes_rounded, color: color, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                activity.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Sekarang · $remaining mnt tersisa',
                style: TextStyle(fontSize: 13, color: color),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AgendaSummary extends StatelessWidget {
  const _AgendaSummary({required this.next, required this.is24h});

  final Activity? next;
  final bool is24h;

  @override
  Widget build(BuildContext context) {
    final text = next == null
        ? 'Belum ada kegiatan terjadwal'
        : 'Berikutnya ${formatMinuteOfHalf(next!.startMinute, next!.ampmHalf, is24h: is24h)} · ${next!.title}';
    return Row(
      children: [
        const Icon(Icons.schedule_rounded, color: AppPalette.accent, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, color: AppPalette.text),
          ),
        ),
      ],
    );
  }
}
