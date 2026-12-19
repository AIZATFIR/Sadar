import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/time_math.dart';
import '../domain/sync_operation.dart';
import 'firebase_account_service.dart';

class SharedFocusActivity {
  const SharedFocusActivity({
    required this.syncId,
    required this.title,
    required this.date,
    required this.startMinute,
    required this.endMinute,
    required this.ampmHalf,
    required this.description,
    required this.isCompleted,
  });

  final String syncId;
  final String title;
  final DateTime date;
  final int startMinute;
  final int endMinute;
  final AmPmHalf ampmHalf;
  final String description;
  final bool isCompleted;

  int get start => startMinute + (ampmHalf == AmPmHalf.pm ? 720 : 0);
  int get end => endMinute + (ampmHalf == AmPmHalf.pm ? 720 : 0);
}

class SharedFocusTask {
  const SharedFocusTask({
    required this.syncId,
    required this.title,
    required this.description,
    required this.activitySyncId,
    required this.date,
    required this.startMinute,
    required this.endMinute,
    required this.ampmHalf,
    required this.category,
    required this.colorValue,
    required this.isCompleted,
  });

  final String syncId;
  final String title;
  final String description;
  final String? activitySyncId;
  final DateTime? date;
  final int? startMinute;
  final int? endMinute;
  final AmPmHalf ampmHalf;
  final String? category;
  final int? colorValue;
  final bool isCompleted;

  int? get start => startMinute == null
      ? null
      : startMinute! + (ampmHalf == AmPmHalf.pm ? 720 : 0);
  int? get end => endMinute == null
      ? null
      : endMinute! + (ampmHalf == AmPmHalf.pm ? 720 : 0);
}

class SharedFocusDayPlan {
  const SharedFocusDayPlan({this.activities = const [], this.tasks = const []});

  final List<SharedFocusActivity> activities;
  final List<SharedFocusTask> tasks;
}

class FocusClockSharedPlanService {
  FocusClockSharedPlanService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FlutterSecureStorage? storage,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _storage = storage ?? const FlutterSecureStorage();

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FlutterSecureStorage _storage;

  bool get hasRegisteredAccount =>
      _auth.currentUser != null && !_auth.currentUser!.isAnonymous;

  String? get currentUid => _auth.currentUser?.uid;

  Future<bool> hasCurrentConsent() async {
    final user = _registeredUserOrNull();
    if (user == null) return false;
    return await _storage.read(key: _consentKey(user.uid)) == 'allowed';
  }

  Future<void> grantConsent() async {
    final user = _registeredUser();
    await _storage.write(key: _consentKey(user.uid), value: 'allowed');
  }

  Future<void> revokeConsent() async {
    final user = _registeredUser();
    await _storage.delete(key: _consentKey(user.uid));
  }

  Stream<SharedFocusDayPlan> watchDay(String day) async* {
    final user = _registeredUser();
    await _ensureConsent(user.uid);
    final query = _firestore
        .collection('users')
        .doc(user.uid)
        .collection('sync_v1');
    await for (final page
        in query
            .where('entityType', whereIn: const ['activity', 'task'])
            .orderBy(FieldPath.documentId)
            .snapshots()) {
      await _ensureConsent(user.uid);
      final activities = <SyncOperation>[];
      final tasks = <SyncOperation>[];
      for (final document in page.docs) {
        final data = Map<String, dynamic>.from(document.data());
        if (data['operationId'] != document.id) {
          throw const FormatException('Operasi Focus Clock tidak cocok.');
        }
        final updatedAt = data['updatedAtUtc'];
        if (updatedAt is Timestamp) {
          data['updatedAtUtc'] = updatedAt.toDate().toUtc().toIso8601String();
        }
        final operation = SyncOperation.decode(data);
        if (!{'activity', 'task'}.contains(operation.entityType) ||
            operation.entityKey != operation.payload['id']) {
          throw const FormatException('Isi operasi Focus Clock tidak cocok.');
        }
        _validatePayload(operation);
        (operation.entityType == 'activity' ? activities : tasks).add(
          operation,
        );
      }
      yield _planFor(activities, tasks, day);
    }
  }

  SharedFocusDayPlan _planFor(
    List<SyncOperation> activities,
    List<SyncOperation> tasks,
    String day,
  ) => SharedFocusDayPlan(
    activities: _resolve(activities)
        .where((operation) => !operation.tombstone)
        .map((operation) => _activityFromPayload(operation.payload))
        .where(
          (activity) => !activity.isCompleted && _dateKey(activity.date) == day,
        )
        .toList(),
    tasks: _resolve(tasks)
        .where((operation) => !operation.tombstone)
        .map((operation) => _taskFromPayload(operation.payload))
        .where((task) => task.date == null || _dateKey(task.date!) == day)
        .toList(),
  );

  List<SyncOperation> _resolve(List<SyncOperation> operations) {
    final grouped = <String, List<SyncOperation>>{};
    for (final operation in operations) {
      grouped.putIfAbsent(operation.entityKey, () => []).add(operation);
    }
    final latest = <SyncOperation>[];
    for (final rows in grouped.values) {
      final byRevision = <int, List<SyncOperation>>{};
      for (final row in rows) {
        byRevision.putIfAbsent(row.baseRevision, () => []).add(row);
      }
      var revision = 0;
      SyncOperation? current;
      var conflicted = false;
      while (byRevision.containsKey(revision)) {
        final atRevision = byRevision[revision]!;
        final values = <String, SyncOperation>{};
        for (final row in atRevision) {
          values.putIfAbsent(_canonical(row.payload), () => row);
        }
        if (values.length != 1) {
          conflicted = true;
          break;
        }
        current = values.values.single;
        if (current.tombstone) break;
        final nextRevision = current.payload['revision'];
        if (nextRevision is! int || nextRevision != revision + 1) {
          conflicted = true;
          break;
        }
        revision = nextRevision;
      }
      if (current == null || conflicted) continue;
      if (byRevision.keys.any((base) => base > current!.baseRevision)) {
        continue;
      }
      latest.add(current);
    }
    return latest;
  }

  void _validatePayload(SyncOperation operation) {
    final payload = operation.payload;
    if (operation.tombstone) {
      if (payload.length != 1 || payload['id'] != operation.entityKey) {
        throw const FormatException('Penghapusan Focus Clock tidak cocok.');
      }
      return;
    }
    if (operation.entityType == 'activity') {
      if (payload['title'] is! String ||
          payload['date'] is! String ||
          payload['startMinute'] is! int ||
          payload['endMinute'] is! int ||
          !{'am', 'pm'}.contains(payload['ampmHalf']) ||
          payload['isCompleted'] is! bool) {
        throw const FormatException('Jadwal Focus Clock tidak valid.');
      }
    } else if (operation.entityType == 'task') {
      if (payload['title'] is! String ||
          (payload['startMinute'] != null && payload['startMinute'] is! int) ||
          (payload['endMinute'] != null && payload['endMinute'] is! int) ||
          (payload['date'] != null && payload['date'] is! String) ||
          !{'am', 'pm'}.contains(payload['ampmHalf'])) {
        throw const FormatException('Task Focus Clock tidak valid.');
      }
    }
  }

  SharedFocusActivity _activityFromPayload(Map<String, Object?> payload) =>
      SharedFocusActivity(
        syncId: payload['id'] as String,
        title: payload['title'] as String,
        date: DateTime.parse(payload['date'] as String),
        startMinute: payload['startMinute'] as int,
        endMinute: payload['endMinute'] as int,
        ampmHalf: payload['ampmHalf'] == 'pm' ? AmPmHalf.pm : AmPmHalf.am,
        description: payload['description'] as String? ?? '',
        isCompleted: payload['isCompleted'] as bool,
      );

  SharedFocusTask _taskFromPayload(Map<String, Object?> payload) =>
      SharedFocusTask(
        syncId: payload['id'] as String,
        title: payload['title'] as String,
        description: payload['description'] as String? ?? '',
        activitySyncId: payload['activitySyncId'] as String?,
        date: payload['date'] == null
            ? null
            : DateTime.parse(payload['date'] as String),
        startMinute: payload['startMinute'] as int?,
        endMinute: payload['endMinute'] as int?,
        ampmHalf: payload['ampmHalf'] == 'pm' ? AmPmHalf.pm : AmPmHalf.am,
        category: payload['category'] as String?,
        colorValue: (payload['colorValue'] as num?)?.toInt(),
        isCompleted: payload['isCompleted'] as bool? ?? false,
      );

  String _canonical(Object? value) {
    if (value is Map) {
      final keys = value.keys.cast<String>().toList()..sort();
      return '{${keys.map((key) => '"$key":${_canonical(value[key])}').join(',')}}';
    }
    if (value is List) return '[${value.map(_canonical).join(',')}]';
    return value == null
        ? 'null'
        : value is String
        ? jsonEncode(value)
        : '$value';
  }

  Future<void> _ensureConsent(String uid) async {
    if (_auth.currentUser?.uid != uid ||
        _auth.currentUser?.isAnonymous != false) {
      throw StateError('Akun berubah. Pembacaan Focus Clock dihentikan.');
    }
    if (await _storage.read(key: _consentKey(uid)) != 'allowed') {
      throw StateError('Izin menampilkan data Focus Clock dicabut.');
    }
  }

  User _registeredUser() =>
      _registeredUserOrNull() ??
      (throw StateError('Masuk dengan akun terdaftar terlebih dulu.'));

  User? _registeredUserOrNull() {
    final user = _auth.currentUser;
    return user == null || user.isAnonymous ? null : user;
  }

  String _consentKey(String uid) => 'sadar_focus_clock_plan_read:$uid';
  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

final focusClockSharedPlanServiceProvider =
    Provider<FocusClockSharedPlanService>((ref) {
      return FocusClockSharedPlanService(auth: ref.watch(firebaseAuthProvider));
    });

final sharedFocusClockDayPlanProvider =
    StreamProvider.family<SharedFocusDayPlan, String>((ref, day) async* {
      final user = ref.watch(authStateChangesProvider).valueOrNull;
      if (user == null || user.isAnonymous) {
        yield const SharedFocusDayPlan();
        return;
      }
      final service = ref.watch(focusClockSharedPlanServiceProvider);
      if (!await service.hasCurrentConsent()) {
        yield const SharedFocusDayPlan();
        return;
      }
      yield* service.watchDay(day);
    });
