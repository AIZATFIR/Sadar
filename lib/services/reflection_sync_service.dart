import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:isar_community/isar.dart';
import 'package:uuid/uuid.dart';

import '../data/browser_persistence.dart';
import '../data/sadar_sync_store.dart';
import '../domain/reflection_sync_codec.dart';
import '../domain/sync_operation.dart';
import '../models/activity_sync_outbox.dart';
import '../models/daily_reflection.dart';
import '../providers/providers.dart';
import '../providers/sadar_providers.dart';

class ReflectionSyncResult {
  const ReflectionSyncResult(this.uploaded, this.downloaded, this.conflicts);
  final int uploaded;
  final int downloaded;
  final int conflicts;
}

/// Shares only daily reflection fields after a separate, explicit consent.
class ReflectionSyncService {
  ReflectionSyncService({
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

  static const dataScope = <String>[
    'Daily reflections: feeling, what you were glad about, private note, and completion counts.',
  ];

  final Isar? _isar;
  final SadarSyncStore _syncStore;
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FlutterSecureStorage _storage;
  final void Function()? _onLocalDataChanged;
  bool _running = false;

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
    final user = _registeredUser();
    final isar = _isar;
    if (isar == null) {
      await _syncStore.read();
      await _storage.write(key: _consentKey(user.uid), value: 'allowed');
      try {
        await _bindUnassignedBrowser(user.uid);
      } catch (_) {
        await _storage.delete(key: _consentKey(user.uid));
        rethrow;
      }
      return;
    }
    _requireStore();
    await _storage.write(key: _consentKey(user.uid), value: 'allowed');
    try {
      await _bindUnassigned(isar, user.uid);
    } catch (_) {
      await _storage.delete(key: _consentKey(user.uid));
      rethrow;
    }
  }

  Future<void> revokeConsent() async {
    final user = _registeredUser();
    final isar = _isar;
    if (isar == null) {
      await _bindUnassignedBrowser(user.uid);
    } else {
      await _bindUnassigned(isar, user.uid);
    }
    await _storage.delete(key: _consentKey(user.uid));
  }

  Future<bool> hasPendingOperations() async {
    final uid = currentUid;
    if (uid == null) return false;
    if (_isar == null) {
      return (await _syncStore.read()).outbox.any((record) {
        if (record.ownerUid != uid || record.state != 'pending') return false;
        return _tryDecode(record)?.entityType == 'reflection';
      });
    }
    final isar = _isar;
    return (await _records(isar)).any((record) {
      if (record.ownerUid != uid || record.state != 'pending') return false;
      return _tryDecode(record)?.entityType == 'reflection';
    });
  }

  Future<List<SyncOperation>> conflictOperations() async {
    final uid = currentUid;
    if (uid == null) return const [];
    if (_isar == null) {
      return (await _syncStore.read()).outbox
          .where(
            (record) => record.ownerUid == uid && record.state == 'conflict',
          )
          .map(_tryDecode)
          .whereType<SyncOperation>()
          .where((operation) => operation.entityType == 'reflection')
          .toList();
    }
    final isar = _isar;
    return (await _records(isar))
        .where((record) => record.ownerUid == uid && record.state == 'conflict')
        .map(_tryDecode)
        .whereType<SyncOperation>()
        .where((operation) => operation.entityType == 'reflection')
        .toList();
  }

  Future<ReflectionSyncResult> syncReflections() async {
    if (_running) throw StateError('Reflection sync is already running.');
    final user = _registeredUser();
    if (_isar == null) return _syncReflectionsBrowser(user.uid);
    final isar = _requireStore();
    await _ensureConsent(user.uid);
    _running = true;
    try {
      final remote = await _readRemote(user.uid);
      await _ensureConsent(user.uid);
      await _queueInitialSnapshots(isar, user.uid, remote);

      var downloaded = 0;
      var conflicts = 0;
      final grouped = <String, List<SyncOperation>>{};
      for (final operation in remote) {
        grouped.putIfAbsent(operation.entityKey, () => []).add(operation);
      }
      final records = await _records(isar);
      final resolutions = <String, SyncOperation>{};
      for (final record in records.where(
        (row) => row.ownerUid == user.uid && row.state == 'resolution',
      )) {
        final operation = _tryDecode(record);
        if (operation != null && operation.entityType == 'reflection') {
          resolutions[operation.entityKey] = operation;
        }
      }
      for (final entry in grouped.entries) {
        await _ensureConsent(user.uid);
        final operations = entry.value..sort(_compare);
        final latest = _latestUnbranched(
          entry.key,
          operations,
          anchor: resolutions[entry.key],
        );
        if (latest == null) {
          await _recordConflict(isar, user.uid, operations);
          conflicts++;
          continue;
        }
        final local = (await isar.dailyReflections.where().findAll())
            .where((row) => row.dateString == entry.key)
            .firstOrNull;
        final localPending = _pendingFor(records, user.uid, entry.key);
        for (final pending in [...localPending]) {
          final uploaded = operations
              .where(
                (operation) => operation.operationId == pending.operationId,
              )
              .firstOrNull;
          if (uploaded?.payloadHash == pending.payloadHash) {
            await _acknowledge(isar, pending.operationId);
            localPending.removeWhere(
              (operation) => operation.operationId == pending.operationId,
            );
          }
        }
        if (_hasUnresolvedConflict(records, user.uid, entry.key)) continue;

        final anchor = resolutions[entry.key];
        final chainHead =
            anchor != null &&
                localPending.any(
                  (operation) => operation.operationId == anchor.operationId,
                )
            ? anchor.baseRevision
            : _revision(latest);
        if (localPending.isNotEmpty &&
            !_pendingChainStartsAt(localPending, chainHead, local)) {
          await _recordConflict(isar, user.uid, operations);
          conflicts++;
          continue;
        }
        if (latest.tombstone) {
          if (local == null) continue;
          final revision = local.updatedAt.toUtc().millisecondsSinceEpoch;
          if (revision == latest.baseRevision && localPending.isEmpty) {
            await isar.dailyReflections.delete(local.id);
            downloaded++;
          } else if (revision != latest.baseRevision) {
            await _recordConflict(isar, user.uid, operations);
            conflicts++;
          }
          continue;
        }
        final remoteRevision = latest.payload['revision'] as int;
        final localRevision =
            local?.updatedAt.toUtc().millisecondsSinceEpoch ?? 0;
        if (local != null && localRevision == remoteRevision) {
          if (_sameValue(encodeReflectionSyncPayload(local), latest.payload)) {
            for (final operation in localPending) {
              await _acknowledge(isar, operation.operationId);
            }
          } else {
            await _recordConflict(isar, user.uid, operations);
            conflicts++;
          }
          continue;
        }
        if (localPending.isNotEmpty) {
          // The pending chain starts from the remote head; keep the newer local
          // reflection and upload it below instead of replacing it with the
          // remote version it was based on.
          continue;
        } else if (localRevision != latest.baseRevision) {
          if (local != null && localRevision > remoteRevision) {
            await _queueReflection(
              isar,
              user.uid,
              local,
              baseRevision: remoteRevision,
            );
          } else {
            await _recordConflict(isar, user.uid, operations);
            conflicts++;
            continue;
          }
        } else {
          await _ensureConsent(user.uid);
          final imported = decodeReflectionSyncPayload(
            Map<String, dynamic>.from(latest.payload),
            existing: local,
          );
          await isar.writeTxn(() async {
            await isar.dailyReflections.put(imported);
            await _ensureConsent(user.uid);
          });
          downloaded++;
        }
      }

      await _ensureConsent(user.uid);
      final remoteHeads = <String, int>{};
      final pendingRecords = await _pendingRecords(isar, user.uid);
      for (final entry in grouped.entries) {
        final latest = _latestUnbranched(
          entry.key,
          entry.value,
          anchor: resolutions[entry.key],
        );
        if (latest != null) {
          final anchor = resolutions[entry.key];
          final anchorIsPending =
              anchor != null &&
              pendingRecords.any(
                (row) => row.operationId == anchor.operationId,
              );
          remoteHeads[entry.key] = anchorIsPending
              ? anchor.baseRevision
              : _revision(latest);
        }
      }
      var uploaded = 0;
      pendingRecords.sort(
        (a, b) => _compare(_decodeRecord(a), _decodeRecord(b)),
      );
      for (final record in pendingRecords) {
        await _ensureConsent(user.uid);
        final operation = _decodeRecord(record);
        final head = remoteHeads[operation.entityKey] ?? 0;
        if (head != operation.baseRevision) {
          await _recordConflict(isar, user.uid, [
            ...?grouped[operation.entityKey],
            operation,
          ]);
          conflicts++;
          continue;
        }
        await _publish(user.uid, operation);
        await _acknowledge(isar, operation.operationId);
        remoteHeads[operation.entityKey] = _revision(operation);
        uploaded++;
      }
      await _ensureConsent(user.uid);
      return ReflectionSyncResult(uploaded, downloaded, conflicts);
    } finally {
      _running = false;
    }
  }

  Future<void> resolveConflict(
    SyncOperation selected, {
    required bool keepLocal,
  }) async {
    if (selected.entityType != 'reflection') {
      throw const FormatException('Expected a reflection operation.');
    }
    final user = _registeredUser();
    if (_isar == null) {
      await _resolveConflictBrowser(user.uid, selected, keepLocal: keepLocal);
      return;
    }
    final isar = _requireStore();
    await _ensureConsent(user.uid);
    await isar.writeTxn(() async {
      await _ensureConsent(user.uid);
      final records = await _records(isar);
      final conflicts = records
          .where((row) => row.ownerUid == user.uid && row.state == 'conflict')
          .map(_tryDecode)
          .whereType<SyncOperation>()
          .where(
            (operation) =>
                operation.entityType == 'reflection' &&
                operation.entityKey == selected.entityKey,
          )
          .toList();
      if (!conflicts.any(
        (operation) =>
            operation.operationId == selected.operationId &&
            operation.payloadHash == selected.payloadHash,
      )) {
        throw StateError('Reflection conflict is no longer available.');
      }
      final local = (await isar.dailyReflections.where().findAll())
          .where((row) => row.dateString == selected.entityKey)
          .firstOrNull;
      var head = local?.updatedAt.toUtc().millisecondsSinceEpoch ?? 0;
      for (final operation in conflicts) {
        final revision = _revision(operation);
        if (revision > head) head = revision;
      }
      for (final row in records.where(
        (row) =>
            row.ownerUid == user.uid &&
            {'pending', 'conflict'}.contains(row.state),
      )) {
        final operation = _tryDecode(row);
        if (operation?.entityType == 'reflection' &&
            operation?.entityKey == selected.entityKey) {
          row.state = 'resolved';
          await isar.activitySyncOutboxs.put(row);
        }
      }

      SyncOperation anchor;
      if (keepLocal) {
        if (local == null) {
          anchor = _tombstone(selected.entityKey, head);
          await _queue(isar, anchor, user.uid);
        } else {
          local.updatedAt = DateTime.fromMillisecondsSinceEpoch(
            head + 1,
            isUtc: true,
          );
          await isar.dailyReflections.put(local);
          anchor = _operation(local, head);
          await _queue(isar, anchor, user.uid);
        }
      } else {
        if (selected.tombstone) {
          if (local != null) await isar.dailyReflections.delete(local.id);
          anchor = _tombstone(selected.entityKey, head);
          await _queue(isar, anchor, user.uid);
        } else {
          final imported = decodeReflectionSyncPayload(
            Map<String, dynamic>.from(selected.payload),
            existing: local,
          );
          imported.updatedAt = DateTime.fromMillisecondsSinceEpoch(
            head + 1,
            isUtc: true,
          );
          await isar.dailyReflections.put(imported);
          anchor = _operation(imported, head);
          await _queue(isar, anchor, user.uid);
        }
      }
      await isar.activitySyncOutboxs.put(
        ActivitySyncOutbox()
          ..operationId = 'resolution-${const Uuid().v4()}'
          ..entityKey = selected.entityKey
          ..ownerUid = user.uid
          ..state = 'resolution'
          ..operationJson = jsonEncode(anchor.encode())
          ..createdAt = DateTime.now().toUtc(),
      );
      await _ensureConsent(user.uid);
    });
  }

  Future<ReflectionSyncResult> _syncReflectionsBrowser(String uid) async {
    if (_running) throw StateError('Reflection sync is already running.');
    _running = true;
    try {
      await _ensureConsent(uid);
      final remote = await _readRemote(uid);
      final grouped = <String, List<SyncOperation>>{};
      for (final operation in remote) {
        grouped.putIfAbsent(operation.entityKey, () => []).add(operation);
      }

      var downloaded = 0;
      var conflicts = 0;
      final resolutions = <String, SyncOperation>{};
      final before = await _syncStore.read();
      for (final row in before.outbox.where(
        (row) => row.ownerUid == uid && row.state == 'resolution',
      )) {
        final operation = _tryDecode(row);
        if (operation != null) resolutions[operation.entityKey] = operation;
      }

      await _syncStore.transact((snapshot) {
        final remoteKeys = grouped.keys.toSet();
        final pendingKeys = snapshot.outbox
            .where((row) => row.ownerUid == uid && row.state == 'pending')
            .map(_tryDecode)
            .whereType<SyncOperation>()
            .where((operation) => operation.entityType == 'reflection')
            .map((operation) => operation.entityKey)
            .toSet();
        for (final reflection in snapshot.reflections) {
          if (remoteKeys.contains(reflection.dateString) ||
              pendingKeys.contains(reflection.dateString)) {
            continue;
          }
          _appendOutbox(snapshot.outbox, _operation(reflection, 0), uid);
        }

        for (final entry in grouped.entries) {
          final operations = entry.value..sort(_compare);
          final latest = _latestUnbranched(
            entry.key,
            operations,
            anchor: resolutions[entry.key],
          );
          final local = snapshot.reflections
              .where((row) => row.dateString == entry.key)
              .firstOrNull;
          if (latest == null) {
            _markBrowserConflict(snapshot, uid, operations);
            conflicts++;
            continue;
          }
          final localPending = snapshot.outbox
              .where((row) => row.ownerUid == uid && row.state == 'pending')
              .map(_tryDecode)
              .whereType<SyncOperation>()
              .where(
                (operation) =>
                    operation.entityType == 'reflection' &&
                    operation.entityKey == entry.key,
              )
              .toList();
          if (snapshot.outbox.any((row) {
            if (row.ownerUid != uid || row.state != 'conflict') return false;
            final operation = _tryDecode(row);
            return operation?.entityType == 'reflection' &&
                operation?.entityKey == entry.key;
          })) {
            continue;
          }
          if (localPending.isNotEmpty) continue;
          final localRevision =
              local?.updatedAt.toUtc().millisecondsSinceEpoch ?? 0;
          if (latest.tombstone) {
            if (local == null) continue;
            if (localRevision == latest.baseRevision) {
              snapshot.reflections.removeWhere((row) => row.id == local.id);
              downloaded++;
            } else {
              _markBrowserConflict(snapshot, uid, operations);
              conflicts++;
            }
            continue;
          }
          final remoteRevision = _revision(latest);
          if (local != null && localRevision == remoteRevision) {
            if (!_sameValue(
              encodeReflectionSyncPayload(local),
              latest.payload,
            )) {
              _markBrowserConflict(snapshot, uid, operations);
              conflicts++;
            }
            continue;
          }
          if (localRevision == latest.baseRevision) {
            final imported = decodeReflectionSyncPayload(
              Map<String, dynamic>.from(latest.payload),
              existing: local,
            );
            if (local == null) {
              snapshot.reflections.add(imported);
            } else {
              snapshot.reflections[snapshot.reflections.indexOf(local)] =
                  imported;
            }
            downloaded++;
          } else if (local != null && localRevision > remoteRevision) {
            _appendOutbox(
              snapshot.outbox,
              _operation(local, remoteRevision),
              uid,
            );
          } else {
            _markBrowserConflict(snapshot, uid, operations);
            conflicts++;
          }
        }
      });

      await _ensureConsent(uid);
      final heads = <String, int>{};
      for (final entry in grouped.entries) {
        final latest = _latestUnbranched(
          entry.key,
          entry.value,
          anchor: resolutions[entry.key],
        );
        if (latest != null) heads[entry.key] = _revision(latest);
      }
      final pending =
          (await _syncStore.read()).outbox
              .where((row) => row.ownerUid == uid && row.state == 'pending')
              .where((row) => _tryDecode(row)?.entityType == 'reflection')
              .toList()
            ..sort((a, b) => _compare(_decodeRecord(a), _decodeRecord(b)));
      var uploaded = 0;
      for (final row in pending) {
        await _ensureConsent(uid);
        final operation = _decodeRecord(row);
        final head = heads[operation.entityKey] ?? 0;
        if (head != operation.baseRevision) {
          final remoteForKey = grouped[operation.entityKey] ?? const [];
          await _syncStore.transact((snapshot) {
            _markBrowserConflict(snapshot, uid, [...remoteForKey, operation]);
          });
          conflicts++;
          continue;
        }
        _validate(operation);
        await _publish(uid, operation);
        await _syncStore.transact((snapshot) {
          snapshot.outbox.removeWhere(
            (record) => record.operationId == row.operationId,
          );
        });
        heads[operation.entityKey] = _revision(operation);
        uploaded++;
      }
      await _ensureConsent(uid);
      _onLocalDataChanged?.call();
      return ReflectionSyncResult(uploaded, downloaded, conflicts);
    } finally {
      _running = false;
    }
  }

  Future<void> _resolveConflictBrowser(
    String uid,
    SyncOperation selected, {
    required bool keepLocal,
  }) async {
    await _ensureConsent(uid);
    await _syncStore.transact((snapshot) {
      final conflicts = snapshot.outbox
          .where((row) => row.ownerUid == uid && row.state == 'conflict')
          .map(_tryDecode)
          .whereType<SyncOperation>()
          .where(
            (operation) =>
                operation.entityType == 'reflection' &&
                operation.entityKey == selected.entityKey,
          )
          .toList();
      if (!conflicts.any(
        (operation) =>
            operation.operationId == selected.operationId &&
            operation.payloadHash == selected.payloadHash,
      )) {
        throw StateError('Reflection conflict is no longer available.');
      }
      final local = snapshot.reflections
          .where((row) => row.dateString == selected.entityKey)
          .firstOrNull;
      var head = local?.updatedAt.toUtc().millisecondsSinceEpoch ?? 0;
      for (final operation in conflicts) {
        final revision = _revision(operation);
        if (revision > head) head = revision;
      }
      for (final row in snapshot.outbox.where(
        (row) =>
            row.ownerUid == uid && {'pending', 'conflict'}.contains(row.state),
      )) {
        final operation = _tryDecode(row);
        if (operation?.entityType == 'reflection' &&
            operation?.entityKey == selected.entityKey) {
          row.state = 'resolved';
        }
      }
      SyncOperation anchor;
      if (keepLocal) {
        if (local == null) {
          anchor = _tombstone(selected.entityKey, head);
        } else {
          local.updatedAt = DateTime.fromMillisecondsSinceEpoch(
            head + 1,
            isUtc: true,
          );
          anchor = _operation(local, head);
        }
      } else if (selected.tombstone) {
        if (local != null) snapshot.reflections.remove(local);
        anchor = _tombstone(selected.entityKey, head);
      } else {
        final imported =
            decodeReflectionSyncPayload(
                Map<String, dynamic>.from(selected.payload),
                existing: local,
              )
              ..updatedAt = DateTime.fromMillisecondsSinceEpoch(
                head + 1,
                isUtc: true,
              );
        if (local == null) {
          snapshot.reflections.add(imported);
        } else {
          snapshot.reflections[snapshot.reflections.indexOf(local)] = imported;
        }
        anchor = _operation(imported, head);
      }
      _appendOutbox(snapshot.outbox, anchor, uid);
      snapshot.outbox.add(
        ActivitySyncOutbox()
          ..operationId = 'resolution-${const Uuid().v4()}'
          ..entityKey = selected.entityKey
          ..ownerUid = uid
          ..state = 'resolution'
          ..operationJson = jsonEncode(anchor.encode())
          ..createdAt = DateTime.now().toUtc(),
      );
    });
    await _ensureConsent(uid);
    _onLocalDataChanged?.call();
  }

  void _markBrowserConflict(
    SadarSyncSnapshot snapshot,
    String uid,
    List<SyncOperation> operations,
  ) {
    if (operations.isEmpty) return;
    final entityKey = operations.first.entityKey;
    for (final row in snapshot.outbox.where(
      (row) => row.ownerUid == uid && row.state == 'pending',
    )) {
      final operation = _tryDecode(row);
      if (operation?.entityType == 'reflection' &&
          operation?.entityKey == entityKey) {
        row
          ..state = 'conflict'
          ..conflictReason = 'A different device version is available.';
      }
    }
    for (final operation in operations) {
      final existing = snapshot.outbox
          .where((row) => row.ownerUid == uid)
          .where((row) => row.operationId == operation.operationId)
          .firstOrNull;
      if (existing != null) {
        existing
          ..state = 'conflict'
          ..conflictReason = 'A different device version is available.';
      } else {
        _appendOutbox(snapshot.outbox, operation, uid, state: 'conflict');
      }
    }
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
        ..state = state
        ..conflictReason = state == 'conflict'
            ? 'A different device version is available.'
            : null
        ..operationJson = jsonEncode(operation.encode())
        ..createdAt = DateTime.now().toUtc(),
    );
  }

  Future<void> _bindUnassignedBrowser(String uid) async {
    await _syncStore.transact((snapshot) {
      for (final row in snapshot.outbox.where((row) => row.ownerUid == null)) {
        if (_tryDecode(row)?.entityType == 'reflection') row.ownerUid = uid;
      }
    });
  }

  Future<void> _queueInitialSnapshots(
    Isar isar,
    String uid,
    List<SyncOperation> remote,
  ) async {
    final known = remote.map((operation) => operation.entityKey).toSet();
    final pending = (await _pendingRecords(
      isar,
      uid,
    )).map((record) => _decodeRecord(record).entityKey).toSet();
    final rows = await isar.dailyReflections.where().findAll();
    await isar.writeTxn(() async {
      for (final row in rows) {
        if (known.contains(row.dateString) ||
            pending.contains(row.dateString)) {
          continue;
        }
        await _queue(isar, _operation(row, 0), uid);
      }
    });
  }

  Future<List<SyncOperation>> _readRemote(String uid) async {
    final result = <SyncOperation>[];
    var query = _firestore
        .collection('users')
        .doc(uid)
        .collection('sync_v1')
        .where('entityType', isEqualTo: 'reflection')
        .orderBy(FieldPath.documentId)
        .limit(200);
    while (true) {
      await _ensureConsent(uid);
      final page = await query.get();
      for (final document in page.docs) {
        final data = Map<String, dynamic>.from(document.data());
        if (data['operationId'] != document.id) {
          throw const FormatException('Reflection operation ID mismatch.');
        }
        if (data['updatedAtUtc'] is Timestamp) {
          data['updatedAtUtc'] = (data['updatedAtUtc'] as Timestamp)
              .toDate()
              .toUtc()
              .toIso8601String();
        }
        final operation = SyncOperation.decode(data);
        if (operation.entityType != 'reflection') continue;
        _validate(operation);
        result.add(operation);
      }
      await _ensureConsent(uid);
      if (page.docs.length < 200) break;
      query = query.startAfterDocument(page.docs.last);
    }
    result.sort(_compare);
    return result;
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
          throw StateError('Reflection operation ID already used.');
        }
        return;
      }
      transaction.set(reference, {
        ...operation.encode(),
        'updatedAtUtc': Timestamp.fromDate(operation.updatedAtUtc),
      });
    });
  }

  Future<void> _recordConflict(
    Isar isar,
    String uid,
    List<SyncOperation> operations,
  ) async {
    if (operations.isEmpty) return;
    await isar.writeTxn(() async {
      final records = await _records(isar);
      final entityKey = operations.first.entityKey;
      for (final row in records.where(
        (row) => row.ownerUid == uid && row.state == 'pending',
      )) {
        final operation = _tryDecode(row);
        if (operation?.entityType == 'reflection' &&
            operation?.entityKey == entityKey) {
          row
            ..state = 'conflict'
            ..conflictReason = 'A different device version is available.';
          await isar.activitySyncOutboxs.put(row);
        }
      }
      for (final operation in operations) {
        final existing = records
            .where(
              (row) =>
                  row.ownerUid == uid &&
                  row.operationId == operation.operationId,
            )
            .firstOrNull;
        if (existing != null) {
          existing
            ..state = 'conflict'
            ..conflictReason = 'A different device version is available.';
          await isar.activitySyncOutboxs.put(existing);
        } else {
          await _queue(isar, operation, uid, state: 'conflict');
        }
      }
    });
  }

  Future<void> _queue(
    Isar isar,
    SyncOperation operation,
    String uid, {
    String state = 'pending',
  }) async {
    final records = await _records(isar);
    if (records.any((row) => row.operationId == operation.operationId)) return;
    await isar.activitySyncOutboxs.put(
      ActivitySyncOutbox()
        ..operationId = operation.operationId
        ..entityKey = operation.entityKey
        ..ownerUid = uid
        ..state = state
        ..conflictReason = state == 'conflict'
            ? 'A different device version is available.'
            : null
        ..operationJson = jsonEncode(operation.encode())
        ..createdAt = DateTime.now().toUtc(),
    );
  }

  Future<void> _queueReflection(
    Isar isar,
    String uid,
    DailyReflection reflection, {
    required int baseRevision,
  }) async => _queue(isar, _operation(reflection, baseRevision), uid);

  Future<void> _bindUnassigned(Isar isar, String uid) async {
    await isar.writeTxn(() async {
      final rows = await _records(isar);
      for (final row in rows.where((row) => row.ownerUid == null)) {
        if (_tryDecode(row)?.entityType == 'reflection') {
          row.ownerUid = uid;
          await isar.activitySyncOutboxs.put(row);
        }
      }
    });
  }

  Future<List<ActivitySyncOutbox>> _records(Isar isar) =>
      isar.activitySyncOutboxs.where().findAll();

  Future<List<ActivitySyncOutbox>> _pendingRecords(
    Isar isar,
    String uid,
  ) async => (await _records(isar))
      .where((row) => row.ownerUid == uid && row.state == 'pending')
      .where((row) => _tryDecode(row)?.entityType == 'reflection')
      .toList();

  List<SyncOperation> _pendingFor(
    List<ActivitySyncOutbox> records,
    String uid,
    String entityKey,
  ) => records
      .where((row) => row.ownerUid == uid && row.state == 'pending')
      .map(_tryDecode)
      .whereType<SyncOperation>()
      .where(
        (operation) =>
            operation.entityType == 'reflection' &&
            operation.entityKey == entityKey,
      )
      .toList();

  bool _pendingChainStartsAt(
    List<SyncOperation> pending,
    int headRevision,
    DailyReflection? local,
  ) {
    final ordered = [...pending]..sort(_compare);
    var expected = headRevision;
    for (final operation in ordered) {
      if (operation.baseRevision != expected) return false;
      expected = _revision(operation);
    }
    if (local != null) {
      return expected == local.updatedAt.toUtc().millisecondsSinceEpoch;
    }
    return ordered.last.tombstone && expected == ordered.last.baseRevision + 1;
  }

  bool _hasUnresolvedConflict(
    List<ActivitySyncOutbox> records,
    String uid,
    String entityKey,
  ) => records.any((row) {
    if (row.ownerUid != uid || row.state != 'conflict') return false;
    final operation = _tryDecode(row);
    return operation?.entityType == 'reflection' &&
        operation?.entityKey == entityKey;
  });

  Future<void> _acknowledge(Isar isar, String operationId) async {
    final record = (await _records(
      isar,
    )).where((row) => row.operationId == operationId).firstOrNull;
    if (record != null) {
      await isar.activitySyncOutboxs.delete(record.id);
    }
  }

  SyncOperation _operation(DailyReflection reflection, int baseRevision) =>
      SyncOperation.create(
        operationId: const Uuid().v4(),
        sourceStoreId: 'sadar-reflection-${reflection.dateString}',
        entityType: 'reflection',
        entityKey: reflection.dateString,
        baseRevision: baseRevision,
        payload: encodeReflectionSyncPayload(reflection),
        updatedAtUtc: reflection.updatedAt.toUtc(),
      );

  SyncOperation _tombstone(String date, int baseRevision) =>
      SyncOperation.create(
        operationId: const Uuid().v4(),
        sourceStoreId: 'sadar-reflection-$date',
        entityType: 'reflection',
        entityKey: date,
        baseRevision: baseRevision,
        payload: {'id': date},
        updatedAtUtc: DateTime.now().toUtc(),
        tombstone: true,
      );

  SyncOperation? _latestUnbranched(
    String entityKey,
    List<SyncOperation> operations, {
    SyncOperation? anchor,
  }) {
    final byBase = <int, SyncOperation>{};
    for (final operation in operations) {
      final previous = byBase[operation.baseRevision];
      if (previous != null && !_sameOperation(previous, operation)) return null;
      if (previous == null ||
          operation.operationId.compareTo(previous.operationId) < 0) {
        byBase[operation.baseRevision] = operation;
      }
    }
    var revision = anchor == null
        ? 0
        : anchor.tombstone
        ? anchor.baseRevision + 1
        : anchor.payload['revision'] as int;
    SyncOperation? latest = anchor;
    while (byBase.containsKey(revision)) {
      latest = byBase[revision];
      revision = _revision(latest!);
    }
    if (latest == null || byBase.keys.any((base) => base >= revision)) {
      return null;
    }
    if (latest.entityKey != entityKey) return null;
    return latest;
  }

  int _revision(SyncOperation operation) => operation.tombstone
      ? operation.baseRevision + 1
      : operation.payload['revision'] as int;

  void _validate(SyncOperation operation) {
    if (operation.entityType != 'reflection') {
      throw const FormatException('Unsupported reflection sync operation.');
    }
    validateReflectionPayload(
      Map<String, dynamic>.from(operation.payload),
      entityKey: operation.entityKey,
      baseRevision: operation.baseRevision,
      tombstone: operation.tombstone,
    );
  }

  int _compare(SyncOperation a, SyncOperation b) {
    final entity = a.entityKey.compareTo(b.entityKey);
    if (entity != 0) return entity;
    final revision = a.baseRevision.compareTo(b.baseRevision);
    return revision != 0 ? revision : a.operationId.compareTo(b.operationId);
  }

  bool _sameOperation(SyncOperation a, SyncOperation b) =>
      a.tombstone == b.tombstone && _sameValue(a.payload, b.payload);

  bool _sameValue(Object? a, Object? b) => _canonical(a) == _canonical(b);

  String _canonical(Object? value) {
    if (value is Map) {
      final keys = value.keys.cast<String>().toList()..sort();
      return '{${keys.map((key) => '${jsonEncode(key)}:${_canonical(value[key])}').join(',')}}';
    }
    if (value is List) return '[${value.map(_canonical).join(',')}]';
    return jsonEncode(value);
  }

  SyncOperation _decodeRecord(ActivitySyncOutbox record) =>
      SyncOperation.decode(
        jsonDecode(record.operationJson) as Map<String, dynamic>,
      );

  SyncOperation? _tryDecode(ActivitySyncOutbox record) {
    try {
      final operation = _decodeRecord(record);
      return operation.entityType == 'reflection' ? operation : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _ensureConsent(String uid) async {
    if (_auth.currentUser?.uid != uid ||
        _auth.currentUser?.isAnonymous != false) {
      throw StateError('Account changed; reflection sync stopped.');
    }
    if (!await hasConsent(uid)) {
      throw StateError('Reflection sync permission was revoked.');
    }
    if (_auth.currentUser?.uid != uid) {
      throw StateError('Account changed; reflection sync stopped.');
    }
  }

  User _registeredUser() {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      throw StateError('Sign in with a registered account first.');
    }
    return user;
  }

  Isar _requireStore() {
    final isar = _isar;
    if (isar == null) throw StateError('Local storage is unavailable.');
    return isar;
  }

  String _consentKey(String uid) => 'sadar_reflection_share_consent:$uid';
}

final reflectionSyncServiceProvider = Provider<ReflectionSyncService>((ref) {
  return ReflectionSyncService(
    isar: ref.watch(isarProvider),
    browserPersistence: ref.watch(browserPersistenceProvider),
    onLocalDataChanged: () => ref.invalidate(sadarRepoProvider),
  );
});
