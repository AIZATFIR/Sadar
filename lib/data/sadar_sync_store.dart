import 'dart:async';

import 'package:isar_community/isar.dart';

import '../models/activity_sync_outbox.dart';
import '../models/daily_reflection.dart';
import '../models/habit.dart';
import '../models/habit_entry.dart';
import 'browser_persistence.dart';

class SadarSyncSnapshot {
  SadarSyncSnapshot({
    required this.habits,
    required this.entries,
    required this.reflections,
    required this.outbox,
  });

  final List<Habit> habits;
  final List<HabitEntry> entries;
  final List<DailyReflection> reflections;
  final List<ActivitySyncOutbox> outbox;
}

/// Keeps sync local writes transactional on Isar and browser SQLite.
class SadarSyncStore {
  SadarSyncStore({required Isar? isar, BrowserPersistence? browserPersistence})
    : _isar = isar,
      _browserPersistence = browserPersistence;

  static final _schemas = <CollectionSchema<dynamic>>[
    HabitSchema,
    HabitEntrySchema,
    DailyReflectionSchema,
    ActivitySyncOutboxSchema,
  ];

  final Isar? _isar;
  final BrowserPersistence? _browserPersistence;

  Future<SadarSyncSnapshot> read() async {
    final isar = _isar;
    if (isar != null) return _readIsar(isar);
    final browser = _browserPersistence;
    if (browser != null) {
      return SadarSyncSnapshot(
        habits: browser.load(HabitSchema),
        entries: browser.load(HabitEntrySchema),
        reflections: browser.load(DailyReflectionSchema),
        outbox: browser.load(ActivitySyncOutboxSchema),
      );
    }
    throw StateError('Local storage is unavailable.');
  }

  Future<T> transact<T>(FutureOr<T> Function(SadarSyncSnapshot) update) async {
    final isar = _isar;
    if (isar != null) {
      return isar.writeTxn(() async {
        final snapshot = await _readIsar(isar);
        final previousIds = _Ids.from(snapshot);
        final result = await update(snapshot);
        _assignMissingIds(snapshot);
        await _persistIsar(isar, snapshot, previousIds);
        return result;
      });
    }
    final browser = _browserPersistence;
    if (browser != null) {
      return browser.updateCollections<T>(
        schemas: _schemas,
        update: (collections) async {
          final snapshot = SadarSyncSnapshot(
            habits: collections[HabitSchema.name]!.cast<Habit>(),
            entries: collections[HabitEntrySchema.name]!.cast<HabitEntry>(),
            reflections: collections[DailyReflectionSchema.name]!
                .cast<DailyReflection>(),
            outbox: collections[ActivitySyncOutboxSchema.name]!
                .cast<ActivitySyncOutbox>(),
          );
          final result = await update(snapshot);
          _assignMissingIds(snapshot);
          collections[HabitSchema.name] = snapshot.habits;
          collections[HabitEntrySchema.name] = snapshot.entries;
          collections[DailyReflectionSchema.name] = snapshot.reflections;
          collections[ActivitySyncOutboxSchema.name] = snapshot.outbox;
          return result;
        },
      );
    }
    throw StateError('Local storage is unavailable.');
  }

  Future<SadarSyncSnapshot> _readIsar(Isar isar) async => SadarSyncSnapshot(
    habits: await isar.habits.where().findAll(),
    entries: await isar.habitEntrys.where().findAll(),
    reflections: await isar.dailyReflections.where().findAll(),
    outbox: await isar.activitySyncOutboxs.where().findAll(),
  );

  Future<void> _persistIsar(
    Isar isar,
    SadarSyncSnapshot snapshot,
    _Ids previous,
  ) async {
    final habits = snapshot.habits.map((row) => row.id).toSet();
    final entries = snapshot.entries.map((row) => row.id).toSet();
    final reflections = snapshot.reflections.map((row) => row.id).toSet();
    final outbox = snapshot.outbox.map((row) => row.id).toSet();
    await isar.habits.deleteAll(previous.habits.difference(habits).toList());
    await isar.habitEntrys.deleteAll(
      previous.entries.difference(entries).toList(),
    );
    await isar.dailyReflections.deleteAll(
      previous.reflections.difference(reflections).toList(),
    );
    await isar.activitySyncOutboxs.deleteAll(
      previous.outbox.difference(outbox).toList(),
    );
    if (snapshot.habits.isNotEmpty) await isar.habits.putAll(snapshot.habits);
    if (snapshot.entries.isNotEmpty) {
      await isar.habitEntrys.putAll(snapshot.entries);
    }
    if (snapshot.reflections.isNotEmpty) {
      await isar.dailyReflections.putAll(snapshot.reflections);
    }
    if (snapshot.outbox.isNotEmpty) {
      await isar.activitySyncOutboxs.putAll(snapshot.outbox);
    }
  }

  void _assignMissingIds(SadarSyncSnapshot snapshot) {
    _assignIds(snapshot.habits, (row) => row.id, (row, id) => row.id = id);
    _assignIds(snapshot.entries, (row) => row.id, (row, id) => row.id = id);
    _assignIds(snapshot.reflections, (row) => row.id, (row, id) => row.id = id);
    _assignIds(snapshot.outbox, (row) => row.id, (row, id) => row.id = id);
  }

  void _assignIds<T>(
    List<T> rows,
    int Function(T) getId,
    void Function(T, int) setId,
  ) {
    var next = rows.fold<int>(0, (max, row) {
      final id = getId(row);
      return id > max ? id : max;
    });
    for (final row in rows) {
      if (getId(row) <= 0) setId(row, ++next);
    }
  }
}

class _Ids {
  _Ids({
    required this.habits,
    required this.entries,
    required this.reflections,
    required this.outbox,
  });

  final Set<int> habits;
  final Set<int> entries;
  final Set<int> reflections;
  final Set<int> outbox;

  factory _Ids.from(SadarSyncSnapshot snapshot) => _Ids(
    habits: snapshot.habits.map((row) => row.id).toSet(),
    entries: snapshot.entries.map((row) => row.id).toSet(),
    reflections: snapshot.reflections.map((row) => row.id).toSet(),
    outbox: snapshot.outbox.map((row) => row.id).toSet(),
  );
}
