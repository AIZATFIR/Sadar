import 'dart:async';
import 'dart:convert';

import 'package:isar_community/isar.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';

import '../../core/time_math.dart';
import '../../domain/activity_sync_codec.dart';
import '../../domain/sync_operation.dart';
import '../../models/activity_sync_outbox.dart';
import '../../models/app_settings.dart';
import '../../models/activity.dart';
import '../../services/notification_service.dart';
import '../browser_persistence.dart';

class ActivityRepository {
  ActivityRepository(
    this._isar,
    this._notifier, {
    BrowserPersistence? browserPersistence,
  }) : _browserPersistence = browserPersistence {
    if (_isar == null && _browserPersistence != null) {
      for (final activity in _browserPersistence.load(ActivitySchema)) {
        _memStore[activity.id] = activity;
      }
      for (final record in _browserPersistence.load(ActivitySyncOutboxSchema)) {
        _memoryOutbox[record.id] = record;
      }
      _memorySourceStoreId = _browserPersistence.loadRaw(
        'activity_source_store_id',
      );
      if (_memStore.isNotEmpty) {
        _memIdCounter = _memStore.keys.reduce((a, b) => a > b ? a : b) + 1;
      }
    }
  }

  final Isar? _isar;
  final NotificationService _notifier;
  final BrowserPersistence? _browserPersistence;

  // In-Memory Fallback when Isar is unavailable (Web without IndexedDB/WASM or test runner)
  final Map<int, Activity> _memStore = {};
  int _memIdCounter = 1;
  final StreamController<void> _memController =
      StreamController<void>.broadcast();
  final Map<int, ActivitySyncOutbox> _memoryOutbox = {};
  String? _memorySourceStoreId;

  Future<void> _persistMemory() async {
    final storage = _browserPersistence;
    if (_isar != null || storage == null) return;
    final rawRecords = <String, String>{};
    final sourceStoreId = _memorySourceStoreId;
    if (sourceStoreId != null) {
      rawRecords['activity_source_store_id'] = sourceStoreId;
    }
    await storage.saveBatch(
      collections: [
        (schema: ActivitySchema, values: _memStore.values),
        (schema: ActivitySyncOutboxSchema, values: _memoryOutbox.values),
      ],
      rawRecords: rawRecords,
    );
  }

  String? _currentOwnerUid() {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  Future<List<Activity>> getSyncableActivities() async {
    if (_isar == null) return List<Activity>.from(_memStore.values);
    return _isar.activitys.where().findAll();
  }

  /// Queues existing local activities once after a user grants sync consent.
  Future<void> queueActivitiesMissingFromRemote(
    Set<String> remoteEntityKeys,
  ) async {
    final ownerUid = _currentOwnerUid();
    if (ownerUid == null) throw StateError('Registered account required.');
    if (_isar == null) {
      for (final activity in _memStore.values.toList()) {
        if (remoteEntityKeys.contains(activity.syncId) ||
            _memoryOutbox.values.any(
              (item) =>
                  item.entityKey == activity.syncId &&
                  item.state == 'pending' &&
                  item.ownerUid == ownerUid &&
                  _isActivityRecord(item),
            )) {
          continue;
        }
        await _stageActivityOperation(activity, existing: activity);
      }
      _memController.add(null);
      await _persistMemory();
      return;
    }
    await _isar.writeTxn(() async {
      final activities = await _isar.activitys.where().findAll();
      final outbox = await _isar.activitySyncOutboxs.where().findAll();
      for (final activity in activities) {
        if (remoteEntityKeys.contains(activity.syncId) ||
            outbox.any(
              (item) =>
                  item.entityKey == activity.syncId &&
                  item.state == 'pending' &&
                  item.ownerUid == ownerUid &&
                  _isActivityRecord(item),
            )) {
          continue;
        }
        await _stageActivityOperation(activity, existing: activity);
        await _isar.activitys.put(activity);
      }
    });
  }

  Stream<void> watchSyncQueue() => _isar == null
      ? _memController.stream
      : _isar.activitySyncOutboxs.watchLazy().map((_) {});

  Future<List<SyncOperation>> activityConflictOperations(
    String ownerUid,
  ) async {
    final records = _isar == null
        ? _memoryOutbox.values
              .where(
                (row) =>
                    row.ownerUid == ownerUid &&
                    row.state == 'conflict' &&
                    _isActivityRecord(row),
              )
              .toList()
        : (await _isar.activitySyncOutboxs.where().findAll())
              .where(
                (row) =>
                    row.ownerUid == ownerUid &&
                    row.state == 'conflict' &&
                    _isActivityRecord(row),
              )
              .toList();
    return records
        .map(
          (row) => SyncOperation.decode(
            jsonDecode(row.operationJson) as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  Future<Set<String>> resolvedActivityOperationIds(String ownerUid) async {
    final records = _isar == null
        ? _memoryOutbox.values
              .where(
                (row) =>
                    row.ownerUid == ownerUid &&
                    row.state == 'resolved' &&
                    _isActivityRecord(row),
              )
              .toList()
        : (await _isar.activitySyncOutboxs.where().findAll())
              .where(
                (row) =>
                    row.ownerUid == ownerUid &&
                    row.state == 'resolved' &&
                    _isActivityRecord(row),
              )
              .toList();
    return records.map((row) => row.operationId).toSet();
  }

  Future<Map<String, SyncOperation>> resolutionAnchors(String ownerUid) async {
    final records = _isar == null
        ? _memoryOutbox.values
              .where(
                (row) =>
                    row.ownerUid == ownerUid &&
                    row.state == 'resolution' &&
                    _isActivityRecord(row),
              )
              .toList()
        : (await _isar.activitySyncOutboxs.where().findAll())
              .where(
                (row) =>
                    row.ownerUid == ownerUid &&
                    row.state == 'resolution' &&
                    _isActivityRecord(row),
              )
              .toList();
    records.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final anchors = <String, SyncOperation>{};
    for (final row in records) {
      anchors[row.entityKey] = SyncOperation.decode(
        jsonDecode(row.operationJson) as Map<String, dynamic>,
      );
    }
    return anchors;
  }

  Future<void> resolveActivityConflict(
    SyncOperation selectedOperation, {
    required String ownerUid,
    required bool keepLocal,
    required Future<bool> Function() isStillAuthorized,
  }) async {
    if (selectedOperation.entityType != 'activity') {
      throw const FormatException('Expected an activity operation.');
    }
    if (!await isStillAuthorized()) {
      throw StateError('Account or activity consent changed.');
    }
    final isar = _isar;
    Activity? changedActivity;
    var removedActivityId = 0;

    Future<void> resolve() async {
      if (!await isStillAuthorized()) {
        throw StateError('Account or activity consent changed.');
      }
      final outbox = isar == null
          ? _memoryOutbox.values.toList()
          : await isar.activitySyncOutboxs.where().findAll();
      final entityConflicts = outbox.where((row) {
        if (row.ownerUid != ownerUid ||
            row.state != 'conflict' ||
            row.entityKey != selectedOperation.entityKey) {
          return false;
        }
        final op = SyncOperation.decode(
          jsonDecode(row.operationJson) as Map<String, dynamic>,
        );
        return op.entityType == 'activity';
      }).toList();
      final chosenRecord = entityConflicts
          .where((row) => row.operationId == selectedOperation.operationId)
          .firstOrNull;
      if (chosenRecord == null ||
          chosenRecord.operationJson !=
              jsonEncode(selectedOperation.encode())) {
        throw StateError('This activity conflict is no longer available.');
      }
      final conflicts = entityConflicts
          .map(
            (row) => SyncOperation.decode(
              jsonDecode(row.operationJson) as Map<String, dynamic>,
            ),
          )
          .toList();
      final remoteHead = conflicts.fold<int>(0, (head, op) {
        final revision = op.tombstone
            ? op.baseRevision + 1
            : op.payload['revision'] as int;
        return revision > head ? revision : head;
      });
      final localRows = isar == null
          ? _memStore.values
                .where((a) => a.syncId == selectedOperation.entityKey)
                .toList()
          : (await isar.activitys.where().findAll())
                .where((a) => a.syncId == selectedOperation.entityKey)
                .toList();
      final local = localRows.firstOrNull;
      for (final record in outbox.where(
        (row) =>
            row.ownerUid == ownerUid &&
            row.entityKey == selectedOperation.entityKey &&
            (row.state == 'pending' || row.state == 'conflict') &&
            _isActivityRecord(row),
      )) {
        record.state = 'resolved';
        if (isar == null) {
          _memoryOutbox[record.id] = record;
        } else {
          await isar.activitySyncOutboxs.put(record);
        }
      }

      late SyncOperation anchor;
      if (keepLocal) {
        final now = DateTime.now().toUtc();
        if (local == null) {
          final tombstone = Activity()
            ..syncId = selectedOperation.entityKey
            ..revision = remoteHead
            ..updatedAt = now;
          await _stageActivityOperation(tombstone, tombstone: true);
        } else {
          local.revision = remoteHead;
          local.updatedAt = now;
          await _stageActivityOperation(local, existing: local);
          if (isar == null) {
            _memStore[local.id] = local;
          } else {
            await isar.activitys.put(local);
          }
          changedActivity = local;
        }
        final pending =
            (isar == null
                    ? _memoryOutbox.values
                    : (await isar.activitySyncOutboxs.where().findAll()))
                .where(
                  (row) =>
                      row.entityKey == selectedOperation.entityKey &&
                      row.state == 'pending',
                )
                .firstOrNull;
        if (pending == null) {
          throw StateError(
            'Could not stage the selected local activity version.',
          );
        }
        anchor = SyncOperation.decode(
          jsonDecode(pending.operationJson) as Map<String, dynamic>,
        );
      } else if (selectedOperation.tombstone) {
        if (local != null) {
          if (isar == null) {
            _memStore.remove(local.id);
          } else {
            await isar.activitys.delete(local.id);
          }
          removedActivityId = local.id;
        }
        anchor = selectedOperation;
      } else {
        final imported = activityFromSyncPayload(
          Map<String, dynamic>.from(selectedOperation.payload),
        )..presetId = local?.presetId;
        if (local != null) imported.id = local.id;
        if (isar == null) {
          imported.id = local?.id ?? _memIdCounter++;
          _memStore[imported.id] = imported;
        } else {
          await isar.activitys.put(imported);
        }
        changedActivity = imported;
        anchor = selectedOperation;
      }
      final marker = ActivitySyncOutbox()
        ..operationId = 'resolution-${const Uuid().v4()}'
        ..entityKey = selectedOperation.entityKey
        ..ownerUid = _currentOwnerUid()
        ..state = 'resolution'
        ..operationJson = jsonEncode(anchor.encode())
        ..createdAt = DateTime.now().toUtc();
      if (isar == null) {
        final id = _memoryOutbox.isEmpty
            ? 1
            : _memoryOutbox.keys.reduce((a, b) => a > b ? a : b) + 1;
        marker.id = id;
        _memoryOutbox[id] = marker;
      } else {
        await isar.activitySyncOutboxs.put(marker);
      }
      if (!await isStillAuthorized()) {
        throw StateError('Account or activity consent changed.');
      }
    }

    if (isar == null) {
      await resolve();
      _memController.add(null);
      await _persistMemory();
    } else {
      await isar.writeTxn(resolve);
    }
    if (removedActivityId > 0) {
      await _notifier.cancelForActivity(removedActivityId);
    }
    if (changedActivity != null) {
      await _notifier.scheduleForActivity(changedActivity!);
    }
  }

  Future<void> bindUnassignedOperations(String ownerUid) async {
    final isar = _isar;
    if (isar == null) {
      for (final row in _memoryOutbox.values) {
        if (row.ownerUid == null && _isActivityRecord(row)) {
          row.ownerUid = ownerUid;
        }
      }
      return;
    }
    await isar.writeTxn(() async {
      final rows = await isar.activitySyncOutboxs.where().findAll();
      for (final row in rows) {
        if (row.ownerUid == null && _isActivityRecord(row)) {
          row.ownerUid = ownerUid;
          await isar.activitySyncOutboxs.put(row);
        }
      }
    });
  }

  Future<List<ActivitySyncOutbox>> pendingSyncOperations(
    String ownerUid,
  ) async {
    if (_isar == null) {
      return _memoryOutbox.values
          .where(
            (item) =>
                item.ownerUid == ownerUid &&
                item.state == 'pending' &&
                _isActivityRecord(item),
          )
          .toList();
    }
    final all = await _isar.activitySyncOutboxs.where().findAll();
    return all
        .where(
          (item) =>
              item.ownerUid == ownerUid &&
              item.state == 'pending' &&
              _isActivityRecord(item),
        )
        .toList();
  }

  bool _isActivityRecord(ActivitySyncOutbox record) {
    try {
      return SyncOperation.decode(
            jsonDecode(record.operationJson) as Map<String, dynamic>,
          ).entityType ==
          'activity';
    } catch (_) {
      return false;
    }
  }

  Future<void> acknowledgeSyncOperation(String operationId) async {
    if (_isar == null) {
      _memoryOutbox.removeWhere((_, item) => item.operationId == operationId);
      return;
    }
    final all = await _isar.activitySyncOutboxs.where().findAll();
    final record = _firstOrNull(
      all.where((item) => item.operationId == operationId),
    );
    if (record != null) {
      await _isar.writeTxn(() => _isar.activitySyncOutboxs.delete(record.id));
    }
  }

  /// Applies validated remote snapshots as one transaction, leaving local
  /// edits intact when their revision or pending outbox has diverged.
  Future<Set<String>> applySyncSnapshot({
    required String ownerUid,
    required Map<String, Activity> activities,
    required Map<String, int> tombstones,
    required Set<String> conflictedEntityKeys,
    required Map<String, List<SyncOperation>> operationsByEntity,
  }) async {
    final conflictIds = <String>{...conflictedEntityKeys};
    final changed = <Activity>[];
    final removedIds = <int>[];

    bool hasPending(String entityKey, List<ActivitySyncOutbox> outbox) =>
        outbox.any(
          (item) =>
              item.entityKey == entityKey &&
              item.state == 'pending' &&
              item.ownerUid == ownerUid &&
              _isActivityRecord(item),
        );

    if (_isar == null) {
      for (final entry in activities.entries) {
        final existing = _firstOrNull(
          _memStore.values.where((a) => a.syncId == entry.key),
        );
        final pending = hasPending(entry.key, _memoryOutbox.values.toList());
        if (existing != null &&
            (pending ||
                existing.revision > entry.value.revision ||
                (existing.revision == entry.value.revision &&
                    jsonEncode(activitySyncPayload(existing)) !=
                        jsonEncode(activitySyncPayload(entry.value))))) {
          conflictIds.add(entry.key);
          continue;
        }
        final incoming = entry.value;
        if (existing != null) {
          incoming
            ..id = existing.id
            ..presetId = existing.presetId;
        } else {
          incoming.id = _memIdCounter++;
        }
        _memStore[incoming.id] = incoming;
        changed.add(incoming);
      }
      for (final entry in tombstones.entries) {
        final existing = _firstOrNull(
          _memStore.values.where((a) => a.syncId == entry.key),
        );
        final pending = hasPending(entry.key, _memoryOutbox.values.toList());
        if (existing == null) continue;
        if (pending || existing.revision >= entry.value) {
          conflictIds.add(entry.key);
          continue;
        }
        _memStore.remove(existing.id);
        removedIds.add(existing.id);
      }
      for (final id in conflictIds) {
        for (final item in _memoryOutbox.values.where(
          (item) =>
              item.ownerUid == ownerUid &&
              item.entityKey == id &&
              _isActivityRecord(item),
        )) {
          item.state = 'conflict';
          item.conflictReason = 'Activity changed on another device.';
        }
      }
      for (final id in conflictIds) {
        final operations = operationsByEntity[id] ?? const <SyncOperation>[];
        for (final operation in operations) {
          _preserveConflictInMemory(
            operation,
            'Concurrent activity changes.',
            ownerUid,
          );
        }
      }
      if (changed.isNotEmpty ||
          removedIds.isNotEmpty ||
          conflictIds.isNotEmpty) {
        _memController.add(null);
        await _persistMemory();
      }
      for (final id in removedIds) {
        await _notifier.cancelForActivity(id);
      }
      for (final activity in changed) {
        await _notifier.scheduleForActivity(activity);
      }
      return conflictIds;
    }

    await _isar.writeTxn(() async {
      final localRows = await _isar.activitys.where().findAll();
      final outbox = await _isar.activitySyncOutboxs.where().findAll();
      for (final entry in activities.entries) {
        final existing = _firstOrNull(
          localRows.where((a) => a.syncId == entry.key),
        );
        final pending = hasPending(entry.key, outbox);
        if (existing != null &&
            (pending ||
                existing.revision > entry.value.revision ||
                (existing.revision == entry.value.revision &&
                    jsonEncode(activitySyncPayload(existing)) !=
                        jsonEncode(activitySyncPayload(entry.value))))) {
          conflictIds.add(entry.key);
          continue;
        }
        final incoming = entry.value;
        if (existing != null) {
          incoming
            ..id = existing.id
            ..presetId = existing.presetId;
        }
        await _isar.activitys.put(incoming);
        changed.add(incoming);
      }
      for (final entry in tombstones.entries) {
        final existing = _firstOrNull(
          localRows.where((a) => a.syncId == entry.key),
        );
        final pending = hasPending(entry.key, outbox);
        if (existing == null) continue;
        if (pending || existing.revision >= entry.value) {
          conflictIds.add(entry.key);
          continue;
        }
        await _isar.activitys.delete(existing.id);
        removedIds.add(existing.id);
      }
      for (final item in outbox.where(
        (item) =>
            item.ownerUid == ownerUid &&
            conflictIds.contains(item.entityKey) &&
            _isActivityRecord(item),
      )) {
        item
          ..state = 'conflict'
          ..conflictReason = 'Activity changed on another device.';
        await _isar.activitySyncOutboxs.put(item);
      }
      final storedIds = outbox
          .where((item) => item.ownerUid == ownerUid && _isActivityRecord(item))
          .map((item) => item.operationId)
          .toSet();
      for (final id in conflictIds) {
        for (final operation
            in operationsByEntity[id] ?? const <SyncOperation>[]) {
          if (storedIds.contains(operation.operationId)) continue;
          await _isar.activitySyncOutboxs.put(
            ActivitySyncOutbox()
              ..operationId = operation.operationId
              ..entityKey = operation.entityKey
              ..ownerUid = ownerUid
              ..state = 'conflict'
              ..operationJson = jsonEncode(operation.encode())
              ..conflictReason = 'Concurrent activity changes.'
              ..createdAt = DateTime.now().toUtc(),
          );
        }
      }
    });

    for (final id in removedIds) {
      await _notifier.cancelForActivity(id);
    }
    for (final activity in changed) {
      await _notifier.scheduleForActivity(activity);
    }
    return conflictIds;
  }

  Stream<List<Activity>> watchByDateAndHalf(DateTime date, AmPmHalf half) {
    final d = dateOnly(date);
    if (_isar == null) {
      return _watchMemoryByDate(d, half: half);
    }
    // Direct activities for this date+half
    final direct = _isar.activitys
        .filter()
        .dateEqualTo(d)
        .ampmHalfEqualTo(half)
        .sortByStartMinute()
        .watch(fireImmediately: true);

    // Merge with recurring activities
    return _mergeWithRecurring(direct, d, half: half);
  }

  Stream<List<Activity>> watchByDate(DateTime date) {
    final d = dateOnly(date);
    if (_isar == null) {
      return _watchMemoryByDate(d);
    }
    final direct = _isar.activitys
        .filter()
        .dateEqualTo(d)
        .sortByAmpmHalf()
        .thenByStartMinute()
        .watch(fireImmediately: true);

    return _mergeWithRecurring(direct, d);
  }

  Stream<List<Activity>> _watchMemoryByDate(
    DateTime targetDate, {
    AmPmHalf? half,
  }) async* {
    List<Activity> query() {
      final list = _memStore.values.where((a) {
        if (dateOnly(a.date) != targetDate) return false;
        if (half != null && a.ampmHalf != half) return false;
        return true;
      }).toList();
      list.sort((a, b) {
        final hc = a.ampmHalf.index.compareTo(b.ampmHalf.index);
        return hc != 0 ? hc : a.startMinute.compareTo(b.startMinute);
      });
      return list;
    }

    yield query();
    await for (final _ in _memController.stream) {
      yield query();
    }
  }

  /// Merges direct activities with projected recurring activities.
  Stream<List<Activity>> _mergeWithRecurring(
    Stream<List<Activity>> direct,
    DateTime targetDate, {
    AmPmHalf? half,
  }) {
    return direct.asyncMap((list) async {
      final recurring = await _getRecurring(targetDate, half: half);
      // Only add recurring entries not already covered by an explicit entry
      final existingTitles = list
          .map((a) => '${a.title}_${a.startMinute}')
          .toSet();
      final projected = recurring.where(
        (r) => !existingTitles.contains('${r.title}_${r.startMinute}'),
      );
      final all = [...list, ...projected];
      all.sort((a, b) {
        final halfCmp = a.ampmHalf.index.compareTo(b.ampmHalf.index);
        if (halfCmp != 0) return halfCmp;
        return a.startMinute.compareTo(b.startMinute);
      });
      return all;
    });
  }

  Future<List<Activity>> _getRecurring(
    DateTime targetDate, {
    AmPmHalf? half,
  }) async {
    if (_isar == null) return [];
    // Fetch all recurring activities
    final all = await _isar.activitys
        .filter()
        .not()
        .recurrenceEqualTo('none')
        .findAll();

    return all
        .where((a) {
          // Skip same-date originals (already included directly)
          if (dateOnly(a.date) == targetDate) return false;
          if (half != null && a.ampmHalf != half) return false;

          // Skip excluded dates (single-day deletions)
          if (a.excludedDates.any((d) => dateOnly(d) == targetDate)) {
            return false;
          }

          if (a.recurrence == 'daily') return true;
          if (a.recurrence == 'weekday') {
            return targetDate.weekday >= 1 && targetDate.weekday <= 5;
          }
          if (a.recurrence == 'weekly') {
            return a.date.weekday == targetDate.weekday;
          }
          return false;
        })
        .map((a) {
          // Project to target date (keep same time/half)
          final projected = Activity()
            ..id = a
                .id // same id = tap opens original
            ..presetId = a.presetId
            ..iconKey = a.iconKey
            ..title = a.title
            ..startMinute = a.startMinute
            ..endMinute = a.endMinute
            ..ampmHalf = a.ampmHalf
            ..date = targetDate
            ..description = a.description
            ..colorValue = a.colorValue
            ..recurrence = a.recurrence
            ..isLocked = a.isLocked
            ..excludedDates = a.excludedDates
            ..createdAt = a.createdAt
            ..updatedAt = a.updatedAt;
          return projected;
        })
        .toList();
  }

  Future<int> upsert(Activity a, {int notifLeadMinutes = 1}) async {
    a.date = dateOnly(a.date);
    a.updatedAt = DateTime.now();
    if (_isar == null) {
      final existing = a.id <= 0 ? null : _memStore[a.id];
      if (existing != null) a.syncId = existing.syncId;
      if (a.syncId.isEmpty) a.syncId = const Uuid().v4();
      if (a.id == Isar.autoIncrement || a.id <= 0) {
        a.id = _memIdCounter++;
      }
      await _stageActivityOperation(a, existing: existing);
      _memStore[a.id] = a;
      _memController.add(null);
      await _persistMemory();
      return a.id;
    }
    final id = await _isar.writeTxn(() async {
      if (a.id != Isar.autoIncrement && a.id > 0) {
        final existing = await _isar.activitys.get(a.id);
        if (existing != null) {
          a
            ..syncId = existing.syncId
            ..revision = existing.revision;
        }
      }
      if (a.syncId.isEmpty) a.syncId = const Uuid().v4();
      final existing = a.id == Isar.autoIncrement || a.id <= 0
          ? null
          : await _isar.activitys.get(a.id);
      await _stageActivityOperation(a, existing: existing);
      return _isar.activitys.put(a);
    });
    await _notifier.scheduleForActivity(a, leadMinutes: notifLeadMinutes);
    return id;
  }

  /// Delete only a single instance of a recurring activity for [targetDate].
  Future<void> deleteSingleInstance(Activity a, DateTime targetDate) async {
    final target = dateOnly(targetDate);
    if (_isar == null) {
      final existing = _memStore[a.id];
      if (existing != null) {
        await _stageActivityOperation(existing, tombstone: true);
      }
      _memStore.remove(a.id);
      _memController.add(null);
      await _persistMemory();
      return;
    }
    final dbActivity = await _isar.activitys.get(a.id);

    if (dbActivity != null && dbActivity.recurrence != 'none') {
      if (!dbActivity.excludedDates.any((d) => dateOnly(d) == target)) {
        dbActivity.excludedDates = [...dbActivity.excludedDates, target];
        dbActivity.updatedAt = DateTime.now();
        await _isar.writeTxn(() async {
          await _stageActivityOperation(dbActivity, existing: dbActivity);
          await _isar.activitys.put(dbActivity);
        });
      }
    } else {
      await deleteGroupOf(a);
    }
  }

  /// Duplicate [a] as a new standalone activity on [targetDate].
  Future<int> duplicateActivity(Activity a, DateTime targetDate) async {
    final now = DateTime.now();
    final copy = Activity()
      ..presetId = a.presetId
      ..iconKey = a.iconKey
      ..title = '${a.title} (Copy)'
      ..startMinute = a.startMinute
      ..endMinute = a.endMinute
      ..ampmHalf = a.ampmHalf
      ..date = dateOnly(targetDate)
      ..description = a.description
      ..colorValue = a.colorValue
      ..recurrence = 'none'
      ..importance = a.importance
      ..deadline = a.deadline
      ..isCompleted = false
      ..isLocked = false
      ..createdAt = now
      ..updatedAt = now;

    return upsert(copy);
  }

  /// Toggle lock status of [a].
  Future<void> toggleLock(Activity a, bool locked) async {
    if (_isar == null) {
      final memAct = _memStore[a.id];
      if (memAct != null) {
        memAct.isLocked = locked;
        memAct.updatedAt = DateTime.now();
        await _stageActivityOperation(memAct, existing: memAct);
        _memController.add(null);
        await _persistMemory();
      }
      return;
    }
    final dbActivity = await _isar.activitys.get(a.id);
    if (dbActivity == null) return;
    dbActivity.isLocked = locked;
    dbActivity.updatedAt = DateTime.now();
    await _isar.writeTxn(() async {
      await _stageActivityOperation(dbActivity, existing: dbActivity);
      await _isar.activitys.put(dbActivity);
    });
  }

  Future<List<Activity>> getGroup(String groupId) async {
    if (_isar == null) {
      return _memStore.values.where((a) => a.groupId == groupId).toList();
    }
    return _isar.activitys
        .filter()
        .groupIdEqualTo(groupId)
        .sortByDate()
        .findAll();
  }

  /// Replace [original] (and its whole group, if any) with [segments]
  /// in one transaction. Used for cross-midnight spans.
  Future<void> replaceSpan({
    required Activity original,
    required List<Activity> segments,
    int notifLeadMinutes = 1,
  }) async {
    final oldRows = original.groupId != null
        ? await getGroup(original.groupId!)
        : [if (await get(original.id) case final Activity row) row];
    oldRows.sort((a, b) {
      final date = dateOnly(a.date).compareTo(dateOnly(b.date));
      if (date != 0) return date;
      final half = a.ampmHalf.index.compareTo(b.ampmHalf.index);
      return half != 0 ? half : a.startMinute.compareTo(b.startMinute);
    });
    for (var i = 0; i < segments.length && i < oldRows.length; i++) {
      segments[i]
        ..syncId = oldRows[i].syncId
        ..revision = oldRows[i].revision;
    }
    final now = DateTime.now();
    for (final s in segments) {
      s.date = dateOnly(s.date);
      s.updatedAt = now;
    }
    if (_isar == null) {
      for (var i = 0; i < oldRows.length; i++) {
        if (i < segments.length) {
          await _stageActivityOperation(segments[i], existing: oldRows[i]);
        } else {
          await _stageActivityOperation(oldRows[i], tombstone: true);
        }
      }
      for (var i = oldRows.length; i < segments.length; i++) {
        await _stageActivityOperation(segments[i]);
      }
      if (original.groupId != null) {
        _memStore.removeWhere((_, a) => a.groupId == original.groupId);
      } else {
        _memStore.remove(original.id);
      }
      for (final s in segments) {
        if (s.id == Isar.autoIncrement || s.id <= 0) {
          s.id = _memIdCounter++;
        }
        _memStore[s.id] = s;
      }
      _memController.add(null);
      await _persistMemory();
      return;
    }
    final oldIds = <int>[];
    await _isar.writeTxn(() async {
      for (var i = 0; i < oldRows.length; i++) {
        if (i < segments.length) {
          await _stageActivityOperation(segments[i], existing: oldRows[i]);
        } else {
          await _stageActivityOperation(oldRows[i], tombstone: true);
        }
      }
      for (var i = oldRows.length; i < segments.length; i++) {
        await _stageActivityOperation(segments[i]);
      }
      if (original.groupId != null) {
        final olds = await _isar.activitys
            .filter()
            .groupIdEqualTo(original.groupId)
            .findAll();
        oldIds.addAll(olds.map((o) => o.id));
        await _isar.activitys.deleteAll(oldIds);
      } else if (original.id != Isar.autoIncrement) {
        oldIds.add(original.id);
        await _isar.activitys.delete(original.id);
      }
      await _isar.activitys.putAll(segments);
    });
    for (final id in oldIds) {
      await _notifier.cancelForActivity(id);
    }
    // One reminder at the block's true start (first segment)
    await _notifier.scheduleForActivity(
      segments.first,
      leadMinutes: notifLeadMinutes,
    );
  }

  /// Delete activity; if it belongs to a group, delete every segment.
  Future<void> deleteGroupOf(Activity a) async {
    if (_isar == null) {
      if (a.groupId == null) {
        final existing = _memStore[a.id];
        if (existing != null) {
          await _stageActivityOperation(existing, tombstone: true);
        }
        _memStore.remove(a.id);
      } else {
        final group = _memStore.values
            .where((act) => act.groupId == a.groupId)
            .toList();
        for (final activity in group) {
          await _stageActivityOperation(activity, tombstone: true);
        }
        _memStore.removeWhere((_, act) => act.groupId == a.groupId);
      }
      _memController.add(null);
      await _persistMemory();
      return;
    }
    if (a.groupId == null) {
      await delete(a.id);
      return;
    }
    final group = await getGroup(a.groupId!);
    await _isar.writeTxn(() async {
      for (final activity in group) {
        await _stageActivityOperation(activity, tombstone: true);
      }
      await _isar.activitys.deleteAll(group.map((x) => x.id).toList());
    });
    for (final g in group) {
      await _notifier.cancelForActivity(g.id);
    }
  }

  Future<bool> delete(int id) async {
    if (_isar == null) {
      final existing = _memStore[id];
      if (existing != null) {
        await _stageActivityOperation(existing, tombstone: true);
      }
      _memStore.remove(id);
      _memController.add(null);
      await _persistMemory();
      return true;
    }
    final result = await _isar.writeTxn(() async {
      final existing = await _isar.activitys.get(id);
      if (existing != null) {
        await _stageActivityOperation(existing, tombstone: true);
      }
      return _isar.activitys.delete(id);
    });
    await _notifier.cancelForActivity(id);
    return result;
  }

  Future<Activity?> get(int id) async {
    if (_isar == null) return _memStore[id];
    return _isar.activitys.get(id);
  }

  /// Watch activities for a whole week (Mon–Sun containing [date]).
  Stream<List<Activity>> watchWeek(DateTime date) {
    final d = dateOnly(date);
    final monday = d.subtract(Duration(days: d.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    if (_isar == null) {
      return Stream.value(
        _memStore.values.where((a) {
          final ad = dateOnly(a.date);
          return !ad.isBefore(monday) && !ad.isAfter(sunday);
        }).toList(),
      );
    }
    return _isar.activitys
        .filter()
        .dateBetween(monday, sunday)
        .sortByDate()
        .thenByAmpmHalf()
        .thenByStartMinute()
        .watch(fireImmediately: true);
  }

  /// Watch all activities from today through the next [days] days (for Eisenhower).
  Stream<List<Activity>> watchUpcoming({int days = 14}) {
    final today = dateOnly(DateTime.now());
    final end = today.add(Duration(days: days));
    if (_isar == null) {
      return Stream.value(
        _memStore.values.where((a) {
          final ad = dateOnly(a.date);
          return !ad.isBefore(today) && !ad.isAfter(end);
        }).toList(),
      );
    }
    return _isar.activitys
        .filter()
        .dateBetween(today, end)
        .sortByDate()
        .thenByAmpmHalf()
        .thenByStartMinute()
        .watch(fireImmediately: true);
  }

  Future<void> markComplete(Activity activity, bool done) async {
    if (_isar == null) {
      final act = _memStore[activity.id];
      if (act != null) {
        act.isCompleted = done;
        act.updatedAt = DateTime.now();
        await _stageActivityOperation(act, existing: act);
        _memController.add(null);
        await _persistMemory();
      }
      return;
    }
    final dbActivity = await _isar.activitys.get(activity.id);
    if (dbActivity == null) return;

    if (dbActivity.recurrence != 'none' &&
        dateOnly(dbActivity.date) != dateOnly(activity.date)) {
      final clone = _cloneForSpecificDate(dbActivity, activity.date)
        ..isCompleted = done;
      await _isar.writeTxn(() async {
        await _stageActivityOperation(clone);
        await _isar.activitys.put(clone);
      });
    } else {
      dbActivity.isCompleted = done;
      dbActivity.updatedAt = DateTime.now();
      await _isar.writeTxn(() async {
        await _stageActivityOperation(dbActivity, existing: dbActivity);
        await _isar.activitys.put(dbActivity);
      });
    }
  }

  Future<void> setImportance(Activity activity, int importance) async {
    if (_isar == null) {
      final act = _memStore[activity.id];
      if (act != null) {
        act.importance = importance;
        act.updatedAt = DateTime.now();
        await _stageActivityOperation(act, existing: act);
        _memController.add(null);
        await _persistMemory();
      }
      return;
    }
    final dbActivity = await _isar.activitys.get(activity.id);
    if (dbActivity == null) return;

    if (dbActivity.recurrence != 'none' &&
        dateOnly(dbActivity.date) != dateOnly(activity.date)) {
      final clone = _cloneForSpecificDate(dbActivity, activity.date)
        ..importance = importance;
      await _isar.writeTxn(() async {
        await _stageActivityOperation(clone);
        await _isar.activitys.put(clone);
      });
    } else {
      dbActivity.importance = importance;
      dbActivity.updatedAt = DateTime.now();
      await _isar.writeTxn(() async {
        await _stageActivityOperation(dbActivity, existing: dbActivity);
        await _isar.activitys.put(dbActivity);
      });
    }
  }

  Future<void> setDeadline(Activity activity, DateTime? deadline) async {
    if (_isar == null) {
      final act = _memStore[activity.id];
      if (act != null) {
        act.deadline = deadline;
        act.updatedAt = DateTime.now();
        await _stageActivityOperation(act, existing: act);
        _memController.add(null);
        await _persistMemory();
      }
      return;
    }
    final dbActivity = await _isar.activitys.get(activity.id);
    if (dbActivity == null) return;

    if (dbActivity.recurrence != 'none' &&
        dateOnly(dbActivity.date) != dateOnly(activity.date)) {
      final clone = _cloneForSpecificDate(dbActivity, activity.date)
        ..deadline = deadline;
      await _isar.writeTxn(() async {
        await _stageActivityOperation(clone);
        await _isar.activitys.put(clone);
      });
    } else {
      dbActivity.deadline = deadline;
      dbActivity.updatedAt = DateTime.now();
      await _isar.writeTxn(() async {
        await _stageActivityOperation(dbActivity, existing: dbActivity);
        await _isar.activitys.put(dbActivity);
      });
    }
  }

  Activity _cloneForSpecificDate(Activity dbActivity, DateTime targetDate) {
    return Activity()
      ..presetId = dbActivity.presetId
      ..iconKey = dbActivity.iconKey
      ..title = dbActivity.title
      ..startMinute = dbActivity.startMinute
      ..endMinute = dbActivity.endMinute
      ..ampmHalf = dbActivity.ampmHalf
      ..date = dateOnly(targetDate)
      ..description = dbActivity.description
      ..colorValue = dbActivity.colorValue
      ..recurrence = 'none'
      ..importance = dbActivity.importance
      ..deadline = dbActivity.deadline
      ..isCompleted = dbActivity.isCompleted
      ..createdAt = DateTime.now()
      ..updatedAt = DateTime.now();
  }

  Future<void> _stageActivityOperation(
    Activity activity, {
    Activity? existing,
    bool tombstone = false,
  }) async {
    final syncId = activity.syncId.isEmpty
        ? const Uuid().v4()
        : activity.syncId;
    activity.syncId = syncId;
    final pending = _isar == null
        ? _firstOrNull(
            _memoryOutbox.values.where(
              (item) =>
                  item.entityKey == syncId &&
                  item.state == 'pending' &&
                  item.ownerUid == _currentOwnerUid() &&
                  _isActivityRecord(item),
            ),
          )
        : _firstOrNull(
            (await _isar.activitySyncOutboxs.where().findAll()).where(
              (item) =>
                  item.entityKey == syncId &&
                  item.state == 'pending' &&
                  item.ownerUid == _currentOwnerUid() &&
                  _isActivityRecord(item),
            ),
          );
    final pendingOperation = pending == null
        ? null
        : SyncOperation.decode(
            jsonDecode(pending.operationJson) as Map<String, dynamic>,
          );
    final baseRevision =
        pendingOperation?.baseRevision ??
        existing?.revision ??
        activity.revision;
    if (!tombstone) activity.revision = baseRevision + 1;

    String sourceStoreId;
    if (_isar == null) {
      sourceStoreId = _memorySourceStoreId ??= const Uuid().v4();
    } else {
      final settings = await _isar.appSettings.get(0) ?? AppSettings();
      if (settings.activitySyncSourceStoreId.isEmpty) {
        settings.activitySyncSourceStoreId = const Uuid().v4();
        await _isar.appSettings.put(settings);
      }
      sourceStoreId = settings.activitySyncSourceStoreId;
    }

    final operation = SyncOperation.create(
      operationId: const Uuid().v4(),
      sourceStoreId: sourceStoreId,
      entityType: 'activity',
      entityKey: syncId,
      baseRevision: baseRevision,
      payload: tombstone ? {'id': syncId} : activitySyncPayload(activity),
      updatedAtUtc: DateTime.now().toUtc(),
      tombstone: tombstone,
    );
    final record = ActivitySyncOutbox()
      ..operationId = operation.operationId
      ..entityKey = syncId
      ..ownerUid = _currentOwnerUid()
      ..state = 'pending'
      ..operationJson = jsonEncode(operation.encode())
      ..createdAt = DateTime.now().toUtc();

    if (_isar == null) {
      if (pending != null) _memoryOutbox.remove(pending.id);
      final id = _memoryOutbox.isEmpty
          ? 1
          : _memoryOutbox.keys.reduce((a, b) => a > b ? a : b) + 1;
      record.id = id;
      _memoryOutbox[id] = record;
      return;
    }
    if (pending != null) await _isar.activitySyncOutboxs.delete(pending.id);
    await _isar.activitySyncOutboxs.put(record);
  }

  void _preserveConflictInMemory(
    SyncOperation operation,
    String reason,
    String ownerUid,
  ) {
    final existing = _memoryOutbox.values.where(
      (item) => item.operationId == operation.operationId,
    );
    if (existing.isNotEmpty) {
      final record = existing.first;
      record
        ..state = 'conflict'
        ..conflictReason = reason;
      return;
    }
    final id = _memoryOutbox.isEmpty
        ? 1
        : _memoryOutbox.keys.reduce((a, b) => a > b ? a : b) + 1;
    _memoryOutbox[id] = ActivitySyncOutbox()
      ..id = id
      ..operationId = operation.operationId
      ..entityKey = operation.entityKey
      ..ownerUid = ownerUid
      ..state = 'conflict'
      ..operationJson = jsonEncode(operation.encode())
      ..conflictReason = reason
      ..createdAt = DateTime.now().toUtc();
  }

  Future<List<Activity>> getByDate(DateTime date) async {
    final d = dateOnly(date);
    if (_isar == null) {
      final list = _memStore.values
          .where((a) => dateOnly(a.date) == d)
          .toList();
      list.sort((a, b) {
        final hc = a.ampmHalf.index.compareTo(b.ampmHalf.index);
        return hc != 0 ? hc : a.startMinute.compareTo(b.startMinute);
      });
      return list;
    }
    final direct = await _isar.activitys
        .filter()
        .dateEqualTo(d)
        .sortByAmpmHalf()
        .thenByStartMinute()
        .findAll();
    final recurring = await _getRecurring(d);
    final existingTitles = direct
        .map((a) => '${a.title}_${a.startMinute}')
        .toSet();
    final projected = recurring.where(
      (r) => !existingTitles.contains('${r.title}_${r.startMinute}'),
    );
    final all = [...direct, ...projected];
    all.sort((a, b) {
      final hc = a.ampmHalf.index.compareTo(b.ampmHalf.index);
      return hc != 0 ? hc : a.startMinute.compareTo(b.startMinute);
    });
    return all;
  }

  Future<List<Activity>> getConflicting(
    DateTime date,
    AmPmHalf half,
    int start,
    int end, {
    int? excludeId,
  }) async {
    final all = await getByDate(date);
    return all.where((a) {
      if (excludeId != null && a.id == excludeId) return false;
      if (a.ampmHalf != half) return false;
      return rangesOverlap(a.startMinute, a.endMinute, start, end);
    }).toList();
  }
}

T? _firstOrNull<T>(Iterable<T> values) {
  final iterator = values.iterator;
  return iterator.moveNext() ? iterator.current : null;
}
