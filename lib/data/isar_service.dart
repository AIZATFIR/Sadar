import 'package:flutter/foundation.dart';
import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';

import '../models/activity.dart';
import '../models/app_settings.dart';
import '../models/preset.dart';
import '../models/task.dart';
import '../models/habit.dart';
import '../models/habit_entry.dart';
import '../models/daily_reflection.dart';
import '../models/timer_session.dart';
import '../models/focus_clock_session.dart';
import '../models/activity_sync_outbox.dart';
import '../core/theme.dart';
import 'browser_persistence.dart';

class IsarService {
  IsarService._(this.isar) : browserPersistence = null;
  IsarService.fallback({this.browserPersistence}) : isar = null;
  final Isar? isar;
  final BrowserPersistence? browserPersistence;

  static List<CollectionSchema<dynamic>> get schemas => [
    PresetSchema,
    ActivitySchema,
    AppSettingsSchema,
    TaskSchema,
    HabitSchema,
    HabitEntrySchema,
    DailyReflectionSchema,
    TimerSessionSchema,
    FocusClockSessionSchema,
    ActivitySyncOutboxSchema,
  ];

  static Future<IsarService> open() async {
    if (kIsWeb) {
      final browserPersistence = await BrowserPersistence.open();
      return IsarService.fallback(browserPersistence: browserPersistence);
    }

    final dir = await getApplicationDocumentsDirectory();
    final isar = await Isar.open(
      schemas,
      directory: dir.path,
      inspector: kDebugMode,
    );
    await _seed(isar);
    return IsarService._(isar);
  }

  static Future<void> _seed(Isar isar) async {
    final hasPresets = await isar.presets.count() > 0;
    if (!hasPresets) {
      await isar.writeTxn(() async {
        await isar.presets.putAll([
          Preset()
            ..name = 'Fokus mendalam'
            ..colorValue =
                presetColors[11] // Blue
            ..iconKey = 'computer'
            ..createdAt = DateTime.now(),
          Preset()
            ..name = 'Istirahat'
            ..colorValue =
                presetColors[15] // Pink
            ..iconKey = 'spa'
            ..createdAt = DateTime.now(),
          Preset()
            ..name = 'Sosial'
            ..colorValue =
                presetColors[2] // Orange
            ..iconKey = 'groups'
            ..createdAt = DateTime.now(),
          Preset()
            ..name = 'Hobi'
            ..colorValue =
                presetColors[14] // Purple
            ..iconKey = 'palette'
            ..createdAt = DateTime.now(),
          Preset()
            ..name = 'Olahraga'
            ..colorValue =
                presetColors[7] // Green
            ..iconKey = 'directions_run'
            ..createdAt = DateTime.now(),
          Preset()
            ..name = 'Menutup hari'
            ..colorValue =
                presetColors[13] // Deep Purple
            ..iconKey = 'spa'
            ..createdAt = DateTime.now(),
          Preset()
            ..name = 'Tidur'
            ..colorValue =
                presetColors[16] // Brown
            ..iconKey = 'bedtime'
            ..createdAt = DateTime.now(),
        ]);
      });
    }
    final hasSettings = await isar.appSettings.count() > 0;
    if (!hasSettings) {
      await isar.writeTxn(() async {
        await isar.appSettings.put(AppSettings());
      });
    }
  }
}
