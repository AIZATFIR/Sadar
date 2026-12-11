import 'package:firebase_core/firebase_core.dart';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/sync_operation.dart';
import 'firebase_account_service.dart';

class SharedFocusGoal {
  const SharedFocusGoal({
    required this.id,
    required this.title,
    this.why,
    this.targetDate,
  });

  final String id;
  final String title;
  final String? why;
  final String? targetDate;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'why': why,
    'targetDate': targetDate,
  };

  factory SharedFocusGoal.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    final why = json['why'];
    final targetDate = json['targetDate'];
    if (id is! String ||
        id.isEmpty ||
        title is! String ||
        title.isEmpty ||
        (why != null && why is! String) ||
        (targetDate != null && targetDate is! String)) {
      throw const FormatException('Invalid cached shared goal');
    }
    return SharedFocusGoal(
      id: id,
      title: title,
      why: why as String?,
      targetDate: targetDate as String?,
    );
  }
}

/// Read-only bridge for the explicitly shared, pinned Fitrah goal.
class SharedFocusGoalSyncService {
  SharedFocusGoalSyncService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FlutterSecureStorage? storage,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _storage = storage ?? const FlutterSecureStorage();

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FlutterSecureStorage _storage;

  Future<bool> hasConsent(String uid) async =>
      await _storage.read(key: _consentKey(uid)) == 'allowed';

  Future<void> grantConsent(String uid) =>
      _storage.write(key: _consentKey(uid), value: 'allowed');

  Future<void> revokeConsent(String uid) =>
      _storage.delete(key: _consentKey(uid));

  Future<SharedFocusGoal?> cachedGoal() async {
    final activeUid = _auth.currentUser?.uid;
    final uid = activeUid ?? await _storage.read(key: _lastGoalUidKey);
    if (uid == null) return null;
    final encoded = await _storage.read(key: _cacheKey(uid));
    if (encoded == null) return null;
    try {
      return SharedFocusGoal.fromJson(
        jsonDecode(encoded) as Map<String, dynamic>,
      );
    } on FormatException {
      await _storage.delete(key: _cacheKey(uid));
      return null;
    } on TypeError {
      await _storage.delete(key: _cacheKey(uid));
      return null;
    }
  }

  Future<SharedFocusGoal?> pullPinnedGoal() async {
    final user = _registeredUser();
    if (!await hasConsent(user.uid)) {
      throw StateError('Izin berbagi tujuan belum diaktifkan.');
    }

    final goals = <String, List<SyncOperation>>{};
    var query = _firestore
        .collection('users')
        .doc(user.uid)
        .collection('sync_v1')
        .where('entityType', isEqualTo: 'goal')
        .orderBy(FieldPath.documentId)
        .limit(200);

    while (true) {
      final page = await query.get();
      await _ensureSameConsent(user.uid);
      for (final document in page.docs) {
        final data = Map<String, dynamic>.from(document.data());
        if (data['operationId'] != document.id) {
          throw const FormatException('ID tujuan tidak cocok.');
        }
        final updatedAt = data['updatedAtUtc'];
        if (updatedAt is Timestamp) {
          data['updatedAtUtc'] = updatedAt.toDate().toUtc().toIso8601String();
        }
        final operation = SyncOperation.decode(data);
        if (operation.entityType != 'goal') continue;
        if (operation.tombstone) {
          throw StateError(
            'Penghapusan tujuan belum didukung. Periksa di Fitrah.',
          );
        }
        goals.putIfAbsent(operation.entityKey, () => []).add(operation);
      }
      if (page.docs.length < 200) break;
      query = query.startAfterDocument(page.docs.last);
    }
    await _ensureSameConsent(user.uid);

    final active = <SharedFocusGoal>[];
    for (final entry in goals.entries) {
      final goal = _latestUnbranchedGoal(entry.key, entry.value);
      if (goal != null && goal['pinned'] == true && goal['archived'] == false) {
        active.add(
          SharedFocusGoal(
            id: entry.key,
            title: goal['title'] as String,
            why: goal['why'] as String?,
            targetDate: goal['targetDate'] as String?,
          ),
        );
      }
    }
    if (active.length > 1) {
      throw StateError('Ada lebih dari satu tujuan utama. Periksa di Fitrah.');
    }
    final goal = active.isEmpty ? null : active.single;
    if (goal == null) {
      await _storage.delete(key: _cacheKey(user.uid));
    } else {
      await _storage.write(
        key: _cacheKey(user.uid),
        value: jsonEncode(goal.toJson()),
      );
    }
    await _storage.write(key: _lastGoalUidKey, value: user.uid);
    return goal;
  }

  Map<String, dynamic>? _latestUnbranchedGoal(
    String entityKey,
    List<SyncOperation> operations,
  ) {
    final byBaseRevision = <int, Map<String, dynamic>>{};
    final snapshotBases = <int>{};
    for (final operation in operations) {
      final payload = Map<String, dynamic>.from(operation.payload);
      final snapshotMarker = payload['_snapshot'];
      if (snapshotMarker != null && snapshotMarker is! bool) {
        throw const FormatException('Format tujuan tidak dikenal.');
      }
      final isSnapshot = snapshotMarker == true;
      final title = payload['title'];
      final why = payload['why'];
      final targetDate = payload['targetDate'];
      if (payload['id'] != entityKey ||
          payload['revision'] != operation.baseRevision + 1 ||
          !_isUuid(entityKey) ||
          title is! String ||
          title.trim().isEmpty ||
          title.trim().length > 120 ||
          (why != null && (why is! String || why.length > 500)) ||
          (targetDate != null && !_isLocalDate(targetDate)) ||
          (payload['pinned'] is! bool) ||
          (payload['archived'] is! bool) ||
          (payload['pinned'] == true && payload['archived'] == true)) {
        throw const FormatException('Format tujuan tidak dikenal.');
      }
      final current = byBaseRevision[operation.baseRevision];
      if (current != null &&
          _canonicalGoal(current) != _canonicalGoal(payload)) {
        throw StateError('Tujuan berubah di dua perangkat. Periksa di Fitrah.');
      }
      byBaseRevision[operation.baseRevision] = payload;
      if (isSnapshot) snapshotBases.add(operation.baseRevision);
    }

    if (snapshotBases.length > 1) {
      throw StateError('Tujuan berubah di dua perangkat. Periksa di Fitrah.');
    }
    var revision = byBaseRevision.containsKey(0)
        ? 0
        : snapshotBases.isEmpty
        ? 0
        : snapshotBases.single;
    if (revision != 0 && !byBaseRevision.containsKey(revision)) {
      throw StateError('Riwayat tujuan belum lengkap. Periksa di Fitrah.');
    }
    Map<String, dynamic>? latest;
    while (byBaseRevision.containsKey(revision)) {
      latest = byBaseRevision[revision];
      revision++;
    }
    if (latest == null && byBaseRevision.isNotEmpty) {
      throw StateError('Riwayat tujuan belum lengkap. Periksa di Fitrah.');
    }
    if (byBaseRevision.keys.any((base) => base >= revision)) {
      throw StateError('Riwayat tujuan belum lengkap. Periksa di Fitrah.');
    }
    return latest;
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
      throw StateError('Akun berubah. Pengambilan tujuan dihentikan.');
    }
    if (!await hasConsent(uid)) {
      throw StateError('Izin berbagi tujuan dicabut. Pengambilan dihentikan.');
    }
  }

  String _canonicalGoal(Map<String, dynamic> goal) => jsonEncode({
    'id': goal['id'],
    'title': goal['title'],
    'why': goal['why'],
    'targetDate': goal['targetDate'],
    'pinned': goal['pinned'],
    'archived': goal['archived'],
    'revision': goal['revision'],
  });

  bool _isUuid(String value) => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  ).hasMatch(value);

  bool _isLocalDate(Object? value) {
    if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      return false;
    }
    final parsed = DateTime.tryParse(value);
    return parsed != null &&
        '${parsed.year.toString().padLeft(4, '0')}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}' ==
            value;
  }

  String _consentKey(String uid) => 'sadar_goal_share_consent:$uid';
  String _cacheKey(String uid) => 'sadar_shared_goal_cache:$uid';
  static const _lastGoalUidKey = 'sadar_last_shared_goal_uid';
}

final sharedFocusGoalSyncServiceProvider = Provider<SharedFocusGoalSyncService>(
  (ref) {
    return SharedFocusGoalSyncService(auth: ref.watch(firebaseAuthProvider));
  },
);

final sharedFocusGoalProvider = FutureProvider<SharedFocusGoal?>((ref) {
  if (Firebase.apps.isEmpty) return null;
  final user = ref.watch(authStateChangesProvider).valueOrNull;
  final service = ref.watch(sharedFocusGoalSyncServiceProvider);
  return _loadSharedFocusGoal(service, user);
});

/// Re-checks the shared goal when the user returns to this app.
class SharedGoalRefreshOnResume extends ConsumerStatefulWidget {
  const SharedGoalRefreshOnResume({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SharedGoalRefreshOnResume> createState() =>
      _SharedGoalRefreshOnResumeState();
}

class _SharedGoalRefreshOnResumeState
    extends ConsumerState<SharedGoalRefreshOnResume>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(sharedFocusGoalProvider);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<SharedFocusGoal?> _loadSharedFocusGoal(
  SharedFocusGoalSyncService service,
  User? user,
) async {
  if (user == null || user.isAnonymous) return null;
  final cached = await service.cachedGoal();
  if (!await service.hasConsent(user.uid)) {
    return cached;
  }
  try {
    return await service.pullPinnedGoal();
  } catch (_) {
    // Keep the last locally cached cue visible when the network is unavailable.
    return cached;
  }
}
