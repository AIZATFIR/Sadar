import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'package:uuid/uuid.dart';

import '../data/browser_persistence.dart';
import '../data/sadar_sync_store.dart';
import '../domain/habit_sync_codec.dart';
import '../domain/sync_operation.dart';
import '../models/activity_sync_outbox.dart';
import '../models/habit.dart';
import '../models/habit_entry.dart';
import '../providers/providers.dart';
import '../providers/sadar_providers.dart';

class HabitSyncResult {
  const HabitSyncResult(this.uploaded, this.downloaded, this.conflicts);
  final int uploaded;
  final int downloaded;
  final int conflicts;
}

/// Syncs habit definitions and completion history only after separate consent.
class HabitSyncService {
  HabitSyncService({
    required Isar? isar,
    BrowserPersistence? browserPersistence,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FlutterSecureStorage? storage,
    void Function()? onLocalDataChanged,
  }) : _isar = isar,
       _syncStore = SadarSyncStore(
         isar: isar,
         browserPersistence: browserPersistence,
       ),
       _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _storage = storage ?? const FlutterSecureStorage(),
       _onLocalDataChanged = onLocalDataChanged;

  final Isar? _isar;
  final SadarSyncStore _syncStore;
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FlutterSecureStorage _storage;
  final void Function()? _onLocalDataChanged;

  bool get hasRegisteredAccount =>
      _auth.currentUser != null && !_auth.currentUser!.isAnonymous;
  String? get currentUid => _auth.currentUser?.uid;

  Future<bool> hasCurrentConsent() async {
    final user = _auth.currentUser;
    return user != null && !user.isAnonymous && await hasConsent(user.uid);
  }

  Future<bool> hasConsent(String uid) async =>
      await _storage.read(key: _consentKey(uid)) == 'allowed';

  Future<void> grantConsent() async {
    final uid = _registeredUser().uid;
    final isar = _isar;
    if (isar == null) {
      await _storage.write(key: _consentKey(uid), value: 'allowed');
      try {
        await _syncStore.transact((snapshot) {
          for (final row in snapshot.outbox.where(
            (row) => row.ownerUid == null,
          )) {
            if (_tryDecodeHabit(row) != null) row.ownerUid = uid;
          }
        });
      } catch (_) {
        await _storage.delete(key: _consentKey(uid));
        rethrow;
      }
      return;
    }
    await _storage.write(key: _consentKey(uid), value: 'allowed');
    await isar.writeTxn(() async {
      final rows = await isar.activitySyncOutboxs.where().findAll();
      for (final row in rows.where((row) => row.ownerUid == null)) {
        try {
          if ({'habit', 'habitEntry'}.contains(_decodeRecord(row).entityType)) {
            row.ownerUid = uid;
            await isar.activitySyncOutboxs.put(row);
          }
        } catch (_) {}
      }
    });
  }

  Future<void> revokeConsent() async =>
      _storage.delete(key: _consentKey(_registeredUser().uid));

  Future<bool> hasPendingOperations() async {
    final uid = currentUid;
    if (uid == null) return false;
    final isar = _isar;
    final rows = isar == null
        ? (await _syncStore.read()).outbox
        : await isar.activitySyncOutboxs.where().findAll();
    return rows.any((row) {
      if (row.state != 'pending' || row.ownerUid != uid) return false;
      try {
        return {'habit', 'habitEntry'}.contains(_decodeRecord(row).entityType);
      } catch (_) {
        return false;
      }
    });
  }

  Future<List<SyncOperation>> conflictOperations() async {
    final uid = currentUid;
    if (uid == null) return const [];
    final isar = _isar;
    final rows = isar == null
        ? (await _syncStore.read()).outbox
        : await isar.activitySyncOutboxs.where().findAll();
    return rows
        .where(
          (row) =>
              row.ownerUid == uid &&
              row.state == 'conflict' &&
              row.conflictReason == 'A different device version is available.',
        )
        .map(_decodeRecord)
        .where(
          (operation) => {'habit', 'habitEntry'}.contains(operation.entityType),
        )
        .toList();
  }

  Future<void> resolveConflict(
    SyncOperation selected, {
    required bool keepLocal,
  }) async {
    final isar = _isar;
    final user = _registeredUser();
    if (isar == null) {
      await _resolveConflictBrowser(user.uid, selected, keepLocal: keepLocal);
      return;
    }
    await _ensureConsent(user.uid);
    await isar.writeTxn(() async {
      final rows = await isar.activitySyncOutboxs.where().findAll();
      final conflicts = <(ActivitySyncOutbox, SyncOperation)>[];
      for (final row in rows.where(
        (row) => row.state == 'conflict' && row.ownerUid == user.uid,
      )) {
        final operation = _decodeRecord(row);
        if (operation.entityType == selected.entityType &&
            operation.entityKey == selected.entityKey) {
          conflicts.add((row, operation));
        }
      }
      final chosen = conflicts
          .where((item) => item.$2.operationId == selected.operationId)
          .firstOrNull;
      if (chosen == null ||
          jsonEncode(chosen.$2.encode()) != jsonEncode(selected.encode())) {
        throw StateError('This habit conflict is no longer available.');
      }
      final head = conflicts.fold<int>(selected.baseRevision, (revision, item) {
        final operation = item.$2;
        final next = operation.tombstone
            ? operation.baseRevision + 1
            : operation.payload['revision'] as int;
        return next > revision ? next : revision;
      });
      for (final (row, _) in conflicts) {
        row.state = 'resolved';
        await isar.activitySyncOutboxs.put(row);
      }
      for (final row in rows.where(
        (row) => row.state == 'pending' && row.ownerUid == user.uid,
      )) {
        final operation = _decodeRecord(row);
        if (operation.entityType == selected.entityType &&
            operation.entityKey == selected.entityKey) {
          row.state = 'resolved';
          await isar.activitySyncOutboxs.put(row);
        }
      }
      final local = selected.entityType == 'habit'
          ? (await isar.habits.where().findAll())
                .where((row) => row.syncId == selected.entityKey)
                .firstOrNull
          : (await isar.habitEntrys.where().findAll())
                .where((row) => row.syncId == selected.entityKey)
                .firstOrNull;
      final remove = keepLocal ? local == null : selected.tombstone;
      if (selected.entityType == 'habit') {
        if (remove) {
          if (local is Habit) await isar.habits.delete(local.id);
          await _queue(isar, _tombstone(selected, head, user.uid), user.uid);
        } else {
          final habit = keepLocal
              ? local as Habit
              : decodeHabitSyncPayload(
                  Map<String, dynamic>.from(selected.payload),
                  existing: local as Habit?,
                );
          final now = DateTime.now();
          habit
            ..syncRevision = head + 1
            ..updatedAt = now;
          await isar.habits.put(habit);
          await _queue(
            isar,
            SyncOperation.create(
              operationId: const Uuid().v4(),
              sourceStoreId: 'sadar-habit-${habit.syncId}',
              entityType: 'habit',
              entityKey: habit.syncId,
              baseRevision: head,
              payload: encodeHabitSyncPayload(habit, revision: head + 1),
              updatedAtUtc: now.toUtc(),
            ),
            user.uid,
          );
        }
      } else {
        if (remove) {
          if (local is HabitEntry) await isar.habitEntrys.delete(local.id);
          await _queue(isar, _tombstone(selected, head, user.uid), user.uid);
        } else {
          final payload = Map<String, dynamic>.from(selected.payload);
          final habitSyncId = keepLocal
              ? (await isar.habits.get((local as HabitEntry).habitId))?.syncId
              : payload['habitId'] as String?;
          final habit = (await isar.habits.where().findAll())
              .where((row) => row.syncId == habitSyncId)
              .firstOrNull;
          if (habit == null) throw StateError('Habit parent is unavailable.');
          final entry = keepLocal
              ? local as HabitEntry
              : decodeHabitEntrySyncPayload(
                  payload,
                  localHabitId: habit.id,
                  existing: local as HabitEntry?,
                );
          final now = DateTime.now();
          entry
            ..syncRevision = head + 1
            ..updatedAt = now;
          await isar.habitEntrys.put(entry);
          await _queue(
            isar,
            SyncOperation.create(
              operationId: const Uuid().v4(),
              sourceStoreId: 'sadar-habit-entry-${entry.syncId}',
              entityType: 'habitEntry',
              entityKey: entry.syncId,
              baseRevision: head,
              payload: encodeHabitEntrySyncPayload(
                entry,
                habitSyncId: habit.syncId,
                revision: head + 1,
              ),
              updatedAtUtc: now.toUtc(),
            ),
            user.uid,
          );
        }
      }
    });
    await _ensureConsent(user.uid);
  }

  Future<void> _resolveConflictBrowser(
    String uid,
    SyncOperation selected, {
    required bool keepLocal,
  }) async {
    if (!{'habit', 'habitEntry'}.contains(selected.entityType)) {
      throw const FormatException('Expected a habit sync operation.');
    }
    await _ensureConsent(uid);
    await _syncStore.transact((snapshot) {
      final conflicts = <(ActivitySyncOutbox, SyncOperation)>[];
      for (final row in snapshot.outbox.where(
        (row) => row.state == 'conflict' && row.ownerUid == uid,
      )) {
        try {
          final operation = _decodeRecord(row);
          if (operation.entityType == selected.entityType &&
              operation.entityKey == selected.entityKey) {
            conflicts.add((row, operation));
          }
        } catch (_) {}
      }
      final chosen = conflicts
          .where((item) => item.$2.operationId == selected.operationId)
          .firstOrNull;
      if (chosen == null ||
          jsonEncode(chosen.$2.encode()) != jsonEncode(selected.encode())) {
        throw StateError('This habit conflict is no longer available.');
      }
      final head = conflicts.fold<int>(selected.baseRevision, (revision, item) {
        final operation = item.$2;
        final next = operation.tombstone
            ? operation.baseRevision + 1
            : operation.payload['revision'] as int;
        return next > revision ? next : revision;
      });
      for (final (row, _) in conflicts) {
        row.state = 'resolved';
      }
      for (final row in snapshot.outbox.where(
        (row) => row.state == 'pending' && row.ownerUid == uid,
      )) {
        final operation = _tryDecodeHabit(row);
        if (operation?.entityType == selected.entityType &&
            operation?.entityKey == selected.entityKey) {
          row.state = 'resolved';
        }
      }
      final local = selected.entityType == 'habit'
          ? snapshot.habits
                .where((row) => row.syncId == selected.entityKey)
                .firstOrNull
          : snapshot.entries
                .where((row) => row.syncId == selected.entityKey)
                .firstOrNull;
      final remove = keepLocal ? local == null : selected.tombstone;
      if (selected.entityType == 'habit') {
        if (remove) {
          if (local is Habit) snapshot.habits.remove(local);
          _appendOutbox(snapshot.outbox, _tombstone(selected, head, uid), uid);
        } else {
          final habit = keepLocal
              ? local as Habit
              : decodeHabitSyncPayload(
                  Map<String, dynamic>.from(selected.payload),
                  existing: local as Habit?,
                );
          final now = DateTime.now();
          habit
            ..syncRevision = head + 1
            ..updatedAt = now;
          if (local == null) {
            snapshot.habits.add(habit);
          } else {
            snapshot.habits[snapshot.habits.indexOf(local as Habit)] = habit;
          }
          _appendOutbox(
            snapshot.outbox,
            SyncOperation.create(
              operationId: const Uuid().v4(),
              sourceStoreId: 'sadar-habit-${habit.syncId}',
              entityType: 'habit',
              entityKey: habit.syncId,
              baseRevision: head,
              payload: encodeHabitSyncPayload(habit, revision: head + 1),
              updatedAtUtc: now.toUtc(),
            ),
            uid,
          );
        }
      } else if (remove) {
        if (local is HabitEntry) snapshot.entries.remove(local);
        _appendOutbox(snapshot.outbox, _tombstone(selected, head, uid), uid);
      } else {
        final payload = Map<String, dynamic>.from(selected.payload);
        final habitSyncId = keepLocal
            ? snapshot.habits
                  .where((row) => row.id == (local as HabitEntry).habitId)
                  .firstOrNull
                  ?.syncId
            : payload['habitId'] as String?;
        final habit = snapshot.habits
            .where((row) => row.syncId == habitSyncId)
            .firstOrNull;
        if (habit == null) throw StateError('Habit parent is unavailable.');
        final entry = keepLocal
            ? local as HabitEntry
            : decodeHabitEntrySyncPayload(
                payload,
                localHabitId: habit.id,
                existing: local as HabitEntry?,
              );
        final now = DateTime.now();
        entry
          ..syncRevision = head + 1
          ..updatedAt = now;
        if (local == null) {
          snapshot.entries.add(entry);
        } else {
          snapshot.entries[snapshot.entries.indexOf(local as HabitEntry)] =
              entry;
        }
        _appendOutbox(
          snapshot.outbox,
          SyncOperation.create(
            operationId: const Uuid().v4(),
            sourceStoreId: 'sadar-habit-entry-${entry.syncId}',
            entityType: 'habitEntry',
            entityKey: entry.syncId,
            baseRevision: head,
            payload: encodeHabitEntrySyncPayload(
              entry,
              habitSyncId: habit.syncId,
              revision: head + 1,
            ),
            updatedAtUtc: now.toUtc(),
          ),
          uid,
        );
      }
    });
    await _ensureConsent(uid);
    _onLocalDataChanged?.call();
  }

  SyncOperation? _tryDecodeHabit(ActivitySyncOutbox row) {
    try {
      final operation = _decodeRecord(row);
      return {'habit', 'habitEntry'}.contains(operation.entityType)
          ? operation
          : null;
    } catch (_) {
      return null;
    }
  }

  SyncOperation _tombstone(SyncOperation selected, int base, String uid) =>
      SyncOperation.create(
        operationId: const Uuid().v4(),
        sourceStoreId:
            'sadar-${selected.entityType}-${selected.entityKey}-$uid',
        entityType: selected.entityType,
        entityKey: selected.entityKey,
        baseRevision: base,
        payload: {'id': selected.entityKey},
        updatedAtUtc: DateTime.now().toUtc(),
        tombstone: true,
      );

  Future<HabitSyncResult> syncHabits() async {
    final isar = _isar;
    final user = _registeredUser();
    await _ensureConsent(user.uid);
    if (isar == null) return _syncHabitsBrowser(user.uid);

    final remote = await _readOperations(user.uid);
    final remoteIds = remote.map((operation) => operation.entityKey).toSet();
    final conflicts = <String>{};
    var downloaded = 0;
    final ordered = remote.toList()..sort(_compare);
    for (final operation in ordered) {
      await _ensureConsent(user.uid);
      final key = '${operation.entityType}:${operation.entityKey}';
      if (conflicts.contains(key)) {
        await _markConflict(isar, operation, user.uid);
        continue;
      }
      final result = await _apply(isar, operation);
      if (result == _ApplyResult.applied) downloaded++;
      if (result == _ApplyResult.conflict) {
        conflicts.add(key);
        await _markConflict(isar, operation, user.uid);
      }
    }

    await _queueInitial(isar, user.uid, remoteIds);
    var uploaded = 0;
    final pending = await isar.activitySyncOutboxs.where().findAll();
    for (final record in pending.where(
      (record) => record.state == 'pending' && record.ownerUid == user.uid,
    )) {
      final operation = _decodeRecord(record);
      if (!{'habit', 'habitEntry'}.contains(operation.entityType) ||
          conflicts.contains(
            '${operation.entityType}:${operation.entityKey}',
          )) {
        continue;
      }
      await _ensureConsent(user.uid);
      _validate(operation);
      await _publish(user.uid, operation);
      await isar.writeTxn(() => isar.activitySyncOutboxs.delete(record.id));
      uploaded++;
    }
    return HabitSyncResult(uploaded, downloaded, conflicts.length);
  }

  Future<List<SyncOperation>> _readOperations(String uid) async {
    final result = <SyncOperation>[];
    for (final type in const ['habit', 'habitEntry']) {
      var query = _firestore
          .collection('users')
          .doc(uid)
          .collection('sync_v1')
          .where('entityType', isEqualTo: type)
          .orderBy(FieldPath.documentId)
          .limit(200);
      while (true) {
        final page = await query.get();
        await _ensureConsent(uid);
        for (final document in page.docs) {
          final data = Map<String, dynamic>.from(document.data());
          if (data['operationId'] != document.id) {
            throw const FormatException('Mismatched sync operation ID.');
          }
          if (data['updatedAtUtc'] is Timestamp) {
            data['updatedAtUtc'] = (data['updatedAtUtc'] as Timestamp)
                .toDate()
                .toUtc()
                .toIso8601String();
          }
          final operation = SyncOperation.decode(data);
          _validate(operation);
          result.add(operation);
        }
        if (page.docs.length < 200) break;
        query = query.startAfterDocument(page.docs.last);
      }
    }
    final isar = _isar;
    final rows = isar == null
        ? (await _syncStore.read()).outbox
        : await isar.activitySyncOutboxs.where().findAll();
    final resolved = rows
        .where((row) => row.state == 'resolved' && row.ownerUid == uid)
        .map(_decodeRecord)
        .map((operation) => operation.operationId)
        .toSet();
    return result
        .where((operation) => !resolved.contains(operation.operationId))
        .toList();
  }

  Future<_ApplyResult> _apply(Isar isar, SyncOperation operation) async {
    return isar.writeTxn(() async {
      if (operation.entityType == 'habit') {
        final rows = (await isar.habits.where().findAll())
            .where((habit) => habit.syncId == operation.entityKey)
            .toList();
        final local = rows.firstOrNull;
        if (operation.tombstone) {
          if (local == null) return _ApplyResult.unchanged;
          if (local.syncRevision > operation.baseRevision + 1) {
            return _ApplyResult.unchanged;
          }
          if (local.syncRevision != operation.baseRevision) {
            return _ApplyResult.conflict;
          }
          await isar.habits.delete(local.id);
          return _ApplyResult.applied;
        }
        final revision = operation.payload['revision'] as int;
        if (local != null && local.syncRevision > revision) {
          return _ApplyResult.unchanged;
        }
        if (local?.syncRevision == revision) {
          return _samePayload(
                encodeHabitSyncPayload(local!, revision: revision),
                operation.payload,
              )
              ? _ApplyResult.unchanged
              : _ApplyResult.conflict;
        }
        if ((local?.syncRevision ?? 0) != operation.baseRevision ||
            (local != null && local.syncRevision == 0)) {
          return _ApplyResult.conflict;
        }
        final imported = decodeHabitSyncPayload(
          Map<String, dynamic>.from(operation.payload),
          existing: local,
        );
        await isar.habits.put(imported);
        return _ApplyResult.applied;
      }

      final rows = (await isar.habitEntrys.where().findAll())
          .where((entry) => entry.syncId == operation.entityKey)
          .toList();
      final local = rows.firstOrNull;
      if (operation.tombstone) {
        if (local == null) return _ApplyResult.unchanged;
        if (local.syncRevision > operation.baseRevision + 1) {
          return _ApplyResult.unchanged;
        }
        if (local.syncRevision != operation.baseRevision) {
          return _ApplyResult.conflict;
        }
        await isar.habitEntrys.delete(local.id);
        return _ApplyResult.applied;
      }
      final payload = Map<String, dynamic>.from(operation.payload);
      final habits = (await isar.habits.where().findAll())
          .where((habit) => habit.syncId == payload['habitId'])
          .toList();
      final habit = habits.firstOrNull;
      if (habit == null) return _ApplyResult.conflict;
      final sameDay = (await isar.habitEntrys.where().findAll()).any(
        (entry) =>
            entry.habitId == habit.id &&
            entry.dateString == payload['dateString'] &&
            entry.syncId != operation.entityKey,
      );
      if (sameDay) return _ApplyResult.conflict;
      final revision = payload['revision'] as int;
      if (local != null && local.syncRevision > revision) {
        return _ApplyResult.unchanged;
      }
      if (local?.syncRevision == revision) {
        return _samePayload(
              encodeHabitEntrySyncPayload(
                local!,
                habitSyncId: habit.syncId,
                revision: revision,
              ),
              payload,
            )
            ? _ApplyResult.unchanged
            : _ApplyResult.conflict;
      }
      if ((local?.syncRevision ?? 0) != operation.baseRevision ||
          (local != null && local.syncRevision == 0)) {
        return _ApplyResult.conflict;
      }
      final imported = decodeHabitEntrySyncPayload(
        payload,
        localHabitId: habit.id,
        existing: local,
      );
      await isar.habitEntrys.put(imported);
      return _ApplyResult.applied;
    });
  }

  Future<HabitSyncResult> _syncHabitsBrowser(String uid) async {
    await _ensureConsent(uid);
    final remote = await _readOperations(uid);
    final remoteIds = remote.map((operation) => operation.entityKey).toSet();
    final conflicts = <String>{};
    var downloaded = 0;
    final ordered = remote.toList()..sort(_compare);
    for (final operation in ordered) {
      await _ensureConsent(uid);
      final key = '${operation.entityType}:${operation.entityKey}';
      if (conflicts.contains(key)) {
        await _markConflictBrowser(operation, uid);
        continue;
      }
      final result = await _applyBrowser(operation);
      if (result == _ApplyResult.applied) downloaded++;
      if (result == _ApplyResult.conflict) {
        conflicts.add(key);
        await _markConflictBrowser(operation, uid);
      }
    }

    await _queueInitialBrowser(uid, remoteIds);
    var uploaded = 0;
    final pending = (await _syncStore.read()).outbox;
    for (final record in pending.where(
      (record) => record.state == 'pending' && record.ownerUid == uid,
    )) {
      final operation = _decodeRecord(record);
      if (!{'habit', 'habitEntry'}.contains(operation.entityType) ||
          conflicts.contains(
            '${operation.entityType}:${operation.entityKey}',
          )) {
        continue;
      }
      await _ensureConsent(uid);
      _validate(operation);
      await _publish(uid, operation);
      await _syncStore.transact((snapshot) {
        snapshot.outbox.removeWhere((row) => row.id == record.id);
      });
      uploaded++;
    }
    await _ensureConsent(uid);
    _onLocalDataChanged?.call();
    return HabitSyncResult(uploaded, downloaded, conflicts.length);
  }

  Future<_ApplyResult> _applyBrowser(SyncOperation operation) =>
      _syncStore.transact((snapshot) {
        if (operation.entityType == 'habit') {
          final local = snapshot.habits
              .where((habit) => habit.syncId == operation.entityKey)
              .firstOrNull;
          if (operation.tombstone) {
            if (local == null) return _ApplyResult.unchanged;
            if (local.syncRevision > operation.baseRevision + 1) {
              return _ApplyResult.unchanged;
            }
            if (local.syncRevision != operation.baseRevision) {
              return _ApplyResult.conflict;
            }
            snapshot.habits.remove(local);
            return _ApplyResult.applied;
          }
          final revision = operation.payload['revision'] as int;
          if (local != null && local.syncRevision > revision) {
            return _ApplyResult.unchanged;
          }
          if (local?.syncRevision == revision) {
            return _samePayload(
                  encodeHabitSyncPayload(local!, revision: revision),
                  operation.payload,
                )
                ? _ApplyResult.unchanged
                : _ApplyResult.conflict;
          }
          if ((local?.syncRevision ?? 0) != operation.baseRevision ||
              (local != null && local.syncRevision == 0)) {
            return _ApplyResult.conflict;
          }
          final imported = decodeHabitSyncPayload(
            Map<String, dynamic>.from(operation.payload),
            existing: local,
          );
          if (local == null) {
            snapshot.habits.add(imported);
          } else {
            snapshot.habits[snapshot.habits.indexOf(local)] = imported;
          }
          return _ApplyResult.applied;
        }

        final local = snapshot.entries
            .where((entry) => entry.syncId == operation.entityKey)
            .firstOrNull;
        if (operation.tombstone) {
          if (local == null) return _ApplyResult.unchanged;
          if (local.syncRevision > operation.baseRevision + 1) {
            return _ApplyResult.unchanged;
          }
          if (local.syncRevision != operation.baseRevision) {
            return _ApplyResult.conflict;
          }
          snapshot.entries.remove(local);
          return _ApplyResult.applied;
        }
        final payload = Map<String, dynamic>.from(operation.payload);
        final habit = snapshot.habits
            .where((row) => row.syncId == payload['habitId'])
            .firstOrNull;
        if (habit == null) return _ApplyResult.conflict;
        final sameDay = snapshot.entries.any(
          (entry) =>
              entry.habitId == habit.id &&
              entry.dateString == payload['dateString'] &&
              entry.syncId != operation.entityKey,
        );
        if (sameDay) return _ApplyResult.conflict;
        final revision = payload['revision'] as int;
        if (local != null && local.syncRevision > revision) {
          return _ApplyResult.unchanged;
        }
        if (local?.syncRevision == revision) {
          return _samePayload(
                encodeHabitEntrySyncPayload(
                  local!,
                  habitSyncId: habit.syncId,
                  revision: revision,
                ),
                payload,
              )
              ? _ApplyResult.unchanged
              : _ApplyResult.conflict;
        }
        if ((local?.syncRevision ?? 0) != operation.baseRevision ||
            (local != null && local.syncRevision == 0)) {
          return _ApplyResult.conflict;
        }
        final imported = decodeHabitEntrySyncPayload(
          payload,
          localHabitId: habit.id,
          existing: local,
        );
        if (local == null) {
          snapshot.entries.add(imported);
        } else {
          snapshot.entries[snapshot.entries.indexOf(local)] = imported;
        }
        return _ApplyResult.applied;
      });

  Future<void> _queueInitialBrowser(String uid, Set<String> remoteIds) async {
    await _syncStore.transact((snapshot) {
      final pendingIds = snapshot.outbox
          .where((row) => row.state == 'pending' && row.ownerUid == uid)
          .map((row) => row.entityKey)
          .toSet();
      for (final habit in snapshot.habits) {
        if (remoteIds.contains(habit.syncId) ||
            pendingIds.contains(habit.syncId)) {
          continue;
        }
        final base = habit.syncRevision;
        habit
          ..syncRevision = base + 1
          ..updatedAt = DateTime.now();
        _appendOutbox(
          snapshot.outbox,
          SyncOperation.create(
            operationId: const Uuid().v4(),
            sourceStoreId: 'sadar-habit-${habit.syncId}',
            entityType: 'habit',
            entityKey: habit.syncId,
            baseRevision: base,
            payload: encodeHabitSyncPayload(habit, revision: base + 1),
            updatedAtUtc: habit.updatedAt!.toUtc(),
          ),
          uid,
        );
      }
      final habits = {for (final habit in snapshot.habits) habit.id: habit};
      for (final entry in snapshot.entries) {
        final habit = habits[entry.habitId];
        if (habit == null ||
            remoteIds.contains(entry.syncId) ||
            pendingIds.contains(entry.syncId)) {
          continue;
        }
        final base = entry.syncRevision;
        entry
          ..syncRevision = base + 1
          ..updatedAt = DateTime.now();
        _appendOutbox(
          snapshot.outbox,
          SyncOperation.create(
            operationId: const Uuid().v4(),
            sourceStoreId: 'sadar-habit-entry-${entry.syncId}',
            entityType: 'habitEntry',
            entityKey: entry.syncId,
            baseRevision: base,
            payload: encodeHabitEntrySyncPayload(
              entry,
              habitSyncId: habit.syncId,
              revision: base + 1,
            ),
            updatedAtUtc: entry.updatedAt.toUtc(),
          ),
          uid,
        );
      }
    });
  }

  Future<void> _markConflictBrowser(SyncOperation operation, String uid) async {
    await _syncStore.transact((snapshot) {
      final existing = snapshot.outbox
          .where((row) => row.ownerUid == uid)
          .where((row) => row.operationId == operation.operationId)
          .firstOrNull;
      for (final row in snapshot.outbox.where(
        (row) => row.state == 'pending' && row.ownerUid == uid,
      )) {
        try {
          final pending = _decodeRecord(row);
          if (pending.entityType == operation.entityType &&
              pending.entityKey == operation.entityKey) {
            row
              ..state = 'conflict'
              ..conflictReason = 'This device has an unsynced version.';
          }
        } catch (_) {}
      }
      if (existing != null) {
        existing
          ..state = 'conflict'
          ..conflictReason = 'A different device version is available.';
      } else {
        _appendOutbox(snapshot.outbox, operation, uid, state: 'conflict');
      }
    });
  }

  void _appendOutbox(
    List<ActivitySyncOutbox> outbox,
    SyncOperation operation,
    String uid, {
    String state = 'pending',
  }) {
    if (outbox.any((row) => row.operationId == operation.operationId)) return;
    outbox.add(
      ActivitySyncOutbox()
        ..operationId = operation.operationId
        ..entityKey = operation.entityKey
        ..ownerUid = uid
        ..operationJson = jsonEncode(operation.encode())
        ..state = state
        ..conflictReason = state == 'conflict'
            ? 'A different device version is available.'
            : null
        ..createdAt = DateTime.now(),
    );
  }

  Future<void> _queueInitial(
    Isar isar,
    String uid,
    Set<String> remoteIds,
  ) async {
    await isar.writeTxn(() async {
      final outbox = await isar.activitySyncOutboxs.where().findAll();
      final pendingIds = outbox
          .where((row) => row.state == 'pending' && row.ownerUid == uid)
          .map((row) => row.entityKey)
          .toSet();
      for (final habit in await isar.habits.where().findAll()) {
        if (remoteIds.contains(habit.syncId) ||
            pendingIds.contains(habit.syncId)) {
          continue;
        }
        final base = habit.syncRevision;
        habit
          ..syncRevision = base + 1
          ..updatedAt = DateTime.now();
        await isar.habits.put(habit);
        await _queue(
          isar,
          SyncOperation.create(
            operationId: const Uuid().v4(),
            sourceStoreId: 'sadar-habit-${habit.syncId}',
            entityType: 'habit',
            entityKey: habit.syncId,
            baseRevision: base,
            payload: encodeHabitSyncPayload(habit, revision: base + 1),
            updatedAtUtc: habit.updatedAt!.toUtc(),
          ),
          uid,
        );
      }
      final habits = {
        for (final habit in await isar.habits.where().findAll())
          habit.id: habit,
      };
      for (final entry in await isar.habitEntrys.where().findAll()) {
        final habit = habits[entry.habitId];
        if (habit == null ||
            remoteIds.contains(entry.syncId) ||
            pendingIds.contains(entry.syncId)) {
          continue;
        }
        final base = entry.syncRevision;
        entry
          ..syncRevision = base + 1
          ..updatedAt = DateTime.now();
        await isar.habitEntrys.put(entry);
        await _queue(
          isar,
          SyncOperation.create(
            operationId: const Uuid().v4(),
            sourceStoreId: 'sadar-habit-entry-${entry.syncId}',
            entityType: 'habitEntry',
            entityKey: entry.syncId,
            baseRevision: base,
            payload: encodeHabitEntrySyncPayload(
              entry,
              habitSyncId: habit.syncId,
              revision: base + 1,
            ),
            updatedAtUtc: entry.updatedAt.toUtc(),
          ),
          uid,
        );
      }
    });
  }

  Future<void> _publish(String uid, SyncOperation operation) async {
    final reference = _firestore
        .collection('users')
        .doc(uid)
        .collection('sync_v1')
        .doc(operation.operationId);
    await _firestore.runTransaction((transaction) async {
      await _ensureConsent(uid);
      final existing = await transaction.get(reference);
      if (existing.exists) {
        final data = Map<String, dynamic>.from(existing.data()!);
        if (data['updatedAtUtc'] is Timestamp) {
          data['updatedAtUtc'] = (data['updatedAtUtc'] as Timestamp)
              .toDate()
              .toUtc()
              .toIso8601String();
        }
        if (SyncOperation.decode(data).payloadHash != operation.payloadHash) {
          throw StateError('Sync operation ID already has different content.');
        }
        return;
      }
      transaction.set(reference, {
        ...operation.encode(),
        'updatedAtUtc': Timestamp.fromDate(operation.updatedAtUtc),
      });
    });
  }

  Future<void> _queue(
    Isar isar,
    SyncOperation operation,
    String ownerUid,
  ) async {
    await isar.activitySyncOutboxs.put(
      ActivitySyncOutbox()
        ..operationId = operation.operationId
        ..entityKey = operation.entityKey
        ..ownerUid = ownerUid
        ..operationJson = jsonEncode(operation.encode())
        ..createdAt = DateTime.now(),
    );
  }

  Future<void> _markConflict(
    Isar isar,
    SyncOperation operation,
    String ownerUid,
  ) async {
    await isar.writeTxn(() async {
      final records = await isar.activitySyncOutboxs.where().findAll();
      final existing = records
          .where(
            (record) =>
                record.ownerUid == ownerUid &&
                record.operationId == operation.operationId,
          )
          .firstOrNull;
      for (final record in records) {
        if (record.state != 'pending' || record.ownerUid != ownerUid) continue;
        try {
          final pending = _decodeRecord(record);
          if (pending.entityType == operation.entityType &&
              pending.entityKey == operation.entityKey) {
            record
              ..state = 'conflict'
              ..conflictReason = 'This device has an unsynced version.';
            await isar.activitySyncOutboxs.put(record);
          }
        } catch (_) {}
      }
      if (existing != null) {
        existing
          ..state = 'conflict'
          ..conflictReason = 'A different device version is available.';
        await isar.activitySyncOutboxs.put(existing);
        return;
      }
      await isar.activitySyncOutboxs.put(
        ActivitySyncOutbox()
          ..operationId = operation.operationId
          ..entityKey = operation.entityKey
          ..ownerUid = ownerUid
          ..operationJson = jsonEncode(operation.encode())
          ..state = 'conflict'
          ..conflictReason = 'A different device version is available.'
          ..createdAt = DateTime.now(),
      );
    });
  }

  SyncOperation _decodeRecord(ActivitySyncOutbox record) =>
      SyncOperation.decode(
        jsonDecode(record.operationJson) as Map<String, dynamic>,
      );

  void _validate(SyncOperation operation) {
    if (!{'habit', 'habitEntry'}.contains(operation.entityType)) {
      throw const FormatException('Unsupported habit sync operation.');
    }
    if (operation.tombstone) {
      if (operation.payload.length != 1 ||
          operation.payload['id'] != operation.entityKey) {
        throw const FormatException('Invalid habit tombstone.');
      }
      return;
    }
    if (operation.entityType == 'habit') {
      final habit = decodeHabitSyncPayload(
        Map<String, dynamic>.from(operation.payload),
      );
      if (habit.syncId != operation.entityKey ||
          habit.syncRevision != operation.baseRevision + 1) {
        throw const FormatException('Habit revision mismatch.');
      }
    } else {
      final entry = decodeHabitEntrySyncPayload(
        Map<String, dynamic>.from(operation.payload),
        localHabitId: 1,
      );
      if (entry.syncId != operation.entityKey ||
          entry.syncRevision != operation.baseRevision + 1) {
        throw const FormatException('Habit-entry revision mismatch.');
      }
    }
  }

  User _registeredUser() {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) throw StateError('Sign in first.');
    return user;
  }

  Future<void> _ensureConsent(String uid) async {
    if (_auth.currentUser?.uid != uid ||
        !await hasConsent(uid) ||
        _auth.currentUser?.uid != uid) {
      throw StateError('Habit sharing consent or account changed.');
    }
  }

  String _consentKey(String uid) => 'sadar_habit_share_consent:$uid';

  int _compare(SyncOperation a, SyncOperation b) {
    final order = (a.entityType == 'habit' ? 0 : 1).compareTo(
      b.entityType == 'habit' ? 0 : 1,
    );
    if (order != 0) return order;
    final entity = a.entityKey.compareTo(b.entityKey);
    if (entity != 0) return entity;
    return a.baseRevision.compareTo(b.baseRevision);
  }

  bool _samePayload(Map<String, Object?> left, Map<String, Object?> right) =>
      _canonical(left) == _canonical(right);

  String _canonical(Object? value) {
    if (value is Map) {
      final keys = value.keys.cast<String>().toList()..sort();
      return '{${keys.map((key) => '${jsonEncode(key)}:${_canonical(value[key])}').join(',')}}';
    }
    if (value is List) return '[${value.map(_canonical).join(',')}]';
    return jsonEncode(value);
  }
}

enum _ApplyResult { applied, unchanged, conflict }

final habitSyncServiceProvider = Provider<HabitSyncService>((ref) {
  return HabitSyncService(
    isar: ref.watch(isarProvider),
    browserPersistence: ref.watch(browserPersistenceProvider),
    onLocalDataChanged: () => ref.invalidate(sadarRepoProvider),
  );
});
