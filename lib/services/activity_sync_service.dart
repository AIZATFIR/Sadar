import 'package:firebase_core/firebase_core.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../data/repositories/activity_repository.dart';
import '../domain/activity_sync_codec.dart';
import '../domain/sync_operation.dart';
import '../models/activity.dart';
import '../providers/providers.dart';
import 'firebase_account_service.dart';
import 'habit_sync_service.dart';
import 'reflection_sync_service.dart';

class ActivitySyncResult {
  const ActivitySyncResult({
    required this.uploadedOperations,
    required this.conflictedEntities,
  });

  final int uploadedOperations;
  final int conflictedEntities;
}

/// Syncs only the user's explicitly shared activities through immutable
/// `sync_v1` activity operations.
class ActivitySyncService {
  ActivitySyncService({
    required ActivityRepository activities,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FlutterSecureStorage? storage,
  }) : _activities = activities,
       _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _storage = storage ?? const FlutterSecureStorage();

  final ActivityRepository _activities;
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FlutterSecureStorage _storage;

  bool get hasRegisteredAccount =>
      _auth.currentUser != null && !_auth.currentUser!.isAnonymous;

  String? get currentUid => _auth.currentUser?.uid;

  Future<bool> hasCurrentConsent() async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) return false;
    return hasConsent(user.uid);
  }

  Future<bool> hasConsent(String uid) async =>
      await _storage.read(key: _consentKey(uid)) == 'allowed';

  Future<void> grantConsent() async {
    final user = _registeredUser();
    await _storage.write(key: _consentKey(user.uid), value: 'allowed');
    await _activities.bindUnassignedOperations(user.uid);
  }

  Future<void> revokeConsent() async {
    final user = _registeredUser();
    await _storage.delete(key: _consentKey(user.uid));
  }

  Future<ActivitySyncResult> syncActivities() async {
    final user = _registeredUser();
    if (!await hasConsent(user.uid)) {
      throw StateError('Izin berbagi aktivitas belum diaktifkan.');
    }

    var operations = await _readActivityOperations(user.uid);
    await _ensureSameConsent(user.uid);
    await _activities.queueActivitiesMissingFromRemote(
      operations.map((operation) => operation.entityKey).toSet(),
    );

    var uploaded = 0;
    for (final record in await _activities.pendingSyncOperations(user.uid)) {
      await _ensureSameConsent(user.uid);
      final operation = SyncOperation.decode(
        jsonDecode(record.operationJson) as Map<String, dynamic>,
      );
      _validateActivityOperation(operation);
      await _publishOperation(user.uid, operation);
      await _activities.acknowledgeSyncOperation(operation.operationId);
      uploaded++;
    }

    operations = await _readActivityOperations(user.uid);
    await _ensureSameConsent(user.uid);
    final byEntity = <String, List<SyncOperation>>{};
    for (final operation in operations) {
      byEntity.putIfAbsent(operation.entityKey, () => []).add(operation);
    }

    final imported = <String, Activity>{};
    final tombstones = <String, int>{};
    final conflicted = <String>{};
    final anchors = await _activities.resolutionAnchors(user.uid);
    final resolvedIds = await _activities.resolvedActivityOperationIds(
      user.uid,
    );
    for (final entry in byEntity.entries) {
      final activeOperations = entry.value
          .where((operation) => !resolvedIds.contains(operation.operationId))
          .toList();
      final latest = _latestUnbranchedActivity(
        entry.key,
        activeOperations,
        anchor: anchors[entry.key],
      );
      if (latest == null) {
        conflicted.add(entry.key);
      } else if (latest.tombstone) {
        tombstones[entry.key] = latest.baseRevision + 1;
      } else {
        imported[entry.key] = activityFromSyncPayload(
          Map<String, dynamic>.from(latest.payload),
        );
      }
    }

    final localConflicts = await _activities.applySyncSnapshot(
      ownerUid: user.uid,
      activities: imported,
      tombstones: tombstones,
      conflictedEntityKeys: conflicted,
      operationsByEntity: byEntity,
    );
    await _ensureSameConsent(user.uid);
    return ActivitySyncResult(
      uploadedOperations: uploaded,
      conflictedEntities: localConflicts.length,
    );
  }

  Future<List<SyncOperation>> _readActivityOperations(String uid) async {
    final result = <SyncOperation>[];
    var query = _firestore
        .collection('users')
        .doc(uid)
        .collection('sync_v1')
        .where('entityType', isEqualTo: 'activity')
        .orderBy(FieldPath.documentId)
        .limit(200);
    while (true) {
      final page = await query.get();
      await _ensureSameConsent(uid);
      for (final document in page.docs) {
        final data = Map<String, dynamic>.from(document.data());
        if (data['operationId'] != document.id) {
          throw const FormatException('ID operasi aktivitas tidak cocok.');
        }
        final updatedAt = data['updatedAtUtc'];
        if (updatedAt is Timestamp) {
          data['updatedAtUtc'] = updatedAt.toDate().toUtc().toIso8601String();
        }
        final operation = SyncOperation.decode(data);
        if (operation.entityType != 'activity') continue;
        _validateActivityOperation(operation);
        result.add(operation);
      }
      if (page.docs.length < 200) break;
      query = query.startAfterDocument(page.docs.last);
    }
    return result;
  }

  Future<void> _publishOperation(String uid, SyncOperation operation) async {
    final reference = _firestore
        .collection('users')
        .doc(uid)
        .collection('sync_v1')
        .doc(operation.operationId);
    await _firestore.runTransaction((transaction) async {
      final existing = await transaction.get(reference);
      if (existing.exists) {
        final data = Map<String, dynamic>.from(existing.data()!);
        final updatedAt = data['updatedAtUtc'];
        if (updatedAt is Timestamp) {
          data['updatedAtUtc'] = updatedAt.toDate().toUtc().toIso8601String();
        }
        final stored = SyncOperation.decode(data);
        if (stored.payloadHash != operation.payloadHash ||
            stored.operationId != operation.operationId) {
          throw StateError('ID operasi aktivitas sudah dipakai.');
        }
        return;
      }
      transaction.set(reference, {
        ...operation.encode(),
        'updatedAtUtc': Timestamp.fromDate(operation.updatedAtUtc),
      });
    });
  }

  void _validateActivityOperation(SyncOperation operation) {
    if (operation.entityType != 'activity') {
      throw const FormatException('Jenis operasi aktivitas tidak dikenal.');
    }
    final payload = Map<String, dynamic>.from(operation.payload);
    if (operation.tombstone) {
      if (!isValidActivityTombstone(payload, operation.entityKey)) {
        throw const FormatException(
          'Format penghapusan aktivitas tidak dikenal.',
        );
      }
      return;
    }
    final activity = activityFromSyncPayload(payload);
    if (activity.syncId != operation.entityKey ||
        activity.revision != operation.baseRevision + 1) {
      throw const FormatException('Revisi aktivitas tidak cocok.');
    }
  }

  SyncOperation? _latestUnbranchedActivity(
    String entityKey,
    List<SyncOperation> operations, {
    SyncOperation? anchor,
  }) {
    final byBaseRevision = <int, SyncOperation>{};
    for (final operation in operations) {
      final previous = byBaseRevision[operation.baseRevision];
      if (previous != null && !_sameOperationValue(previous, operation)) {
        return null;
      }
      if (previous == null ||
          operation.operationId.compareTo(previous.operationId) < 0) {
        byBaseRevision[operation.baseRevision] = operation;
      }
    }

    var revision = anchor == null
        ? 0
        : (anchor.tombstone
              ? anchor.baseRevision + 1
              : anchor.payload['revision'] as int);
    SyncOperation? latest = anchor;
    while (byBaseRevision.containsKey(revision)) {
      latest = byBaseRevision[revision];
      revision++;
    }
    if (latest == null || byBaseRevision.keys.any((base) => base >= revision)) {
      return null;
    }
    if (latest.entityKey != entityKey) return null;
    return latest;
  }

  bool _sameOperationValue(SyncOperation first, SyncOperation second) =>
      first.tombstone == second.tombstone &&
      _canonical(first.payload) == _canonical(second.payload);

  String _canonical(Object? value) {
    if (value is Map) {
      final keys = value.keys.cast<String>().toList()..sort();
      return '{${keys.map((key) => '${jsonEncode(key)}:${_canonical(value[key])}').join(',')}}';
    }
    if (value is List) return '[${value.map(_canonical).join(',')}]';
    return jsonEncode(value);
  }

  User _registeredUser() {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      throw StateError('Masuk dengan akun terdaftar terlebih dulu.');
    }
    return user;
  }

  Future<void> _ensureSameConsent(String uid) async {
    if (_auth.currentUser?.uid != uid ||
        _auth.currentUser?.isAnonymous != false) {
      throw StateError('Akun berubah. Sinkronisasi aktivitas dihentikan.');
    }
    if (!await hasConsent(uid)) {
      throw StateError(
        'Izin berbagi aktivitas dicabut. Sinkronisasi dihentikan.',
      );
    }
  }

  String _consentKey(String uid) => 'sadar_activity_share_consent:$uid';
}

final activitySyncServiceProvider = Provider<ActivitySyncService>((ref) {
  return ActivitySyncService(
    activities: ref.watch(activityRepoProvider),
    auth: ref.watch(firebaseAuthProvider),
  );
});

/// Retries consented activity uploads after sign-in, local queue changes, and
/// app resume. Consent is checked by the sync service before every write.
class ActivitySyncRefreshOnResume extends ConsumerStatefulWidget {
  const ActivitySyncRefreshOnResume({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ActivitySyncRefreshOnResume> createState() =>
      _ActivitySyncRefreshOnResumeState();
}

class _ActivitySyncRefreshOnResumeState
    extends ConsumerState<ActivitySyncRefreshOnResume>
    with WidgetsBindingObserver {
  StreamSubscription<void>? _queueSubscription;
  Timer? _debounce;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncIfAllowed());
    ref.listenManual(
      authStateChangesProvider,
      (previous, next) => _syncIfAllowed(),
    );
    _queueSubscription = ref.read(activityRepoProvider).watchSyncQueue().listen(
      (_) {
        _debounce?.cancel();
        _debounce = Timer(
          const Duration(milliseconds: 500),
          () => _syncIfAllowed(pendingOnly: true),
        );
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    _queueSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _syncIfAllowed();
  }

  Future<void> _syncIfAllowed({bool pendingOnly = false}) async {
    if (_syncing || Firebase.apps.isEmpty) return;
    final service = ref.read(activitySyncServiceProvider);
    final habitService = ref.read(habitSyncServiceProvider);
    final reflectionService = ref.read(reflectionSyncServiceProvider);
    final activityAllowed = await service.hasCurrentConsent();
    final habitsAllowed = await habitService.hasCurrentConsent();
    final reflectionsAllowed = await reflectionService.hasCurrentConsent();
    if (!activityAllowed && !habitsAllowed && !reflectionsAllowed) return;
    if (pendingOnly &&
        (!activityAllowed ||
            (await ref
                    .read(activityRepoProvider)
                    .pendingSyncOperations(service.currentUid!))
                .isEmpty) &&
        (!habitsAllowed || !await habitService.hasPendingOperations()) &&
        (!reflectionsAllowed ||
            !await reflectionService.hasPendingOperations())) {
      return;
    }
    _syncing = true;
    try {
      if (activityAllowed) {
        try {
          await service.syncActivities();
        } catch (_) {}
      }
      if (habitsAllowed) {
        try {
          await habitService.syncHabits();
        } catch (_) {}
      }
      if (reflectionsAllowed) {
        try {
          await reflectionService.syncReflections();
        } catch (_) {}
      }
    } finally {
      _syncing = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
