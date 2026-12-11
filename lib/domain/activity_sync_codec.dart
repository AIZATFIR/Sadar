import '../core/time_math.dart';
import '../models/activity.dart';

const _activityFields = <String>{
  'id',
  'title',
  'date',
  'startMinute',
  'endMinute',
  'ampmHalf',
  'description',
  'iconKey',
  'colorValue',
  'recurrence',
  'groupId',
  'importance',
  'deadline',
  'isCompleted',
  'actualDurationSeconds',
  'isLocked',
  'excludedDates',
  'createdAtUtc',
  'updatedAtUtc',
  'revision',
};

Map<String, Object?> activitySyncPayload(Activity activity) => {
  'id': activity.syncId,
  'title': activity.title,
  'date': _dateText(activity.date),
  'startMinute': activity.startMinute,
  'endMinute': activity.endMinute,
  'ampmHalf': activity.ampmHalf.name,
  'description': activity.description,
  'iconKey': activity.iconKey,
  'colorValue': activity.colorValue,
  'recurrence': activity.recurrence,
  'groupId': activity.groupId,
  'importance': activity.importance,
  'deadline': activity.deadline == null ? null : _dateText(activity.deadline!),
  'isCompleted': activity.isCompleted,
  'actualDurationSeconds': activity.actualDurationSeconds,
  'isLocked': activity.isLocked,
  'excludedDates': activity.excludedDates.map(_dateText).toList()..sort(),
  'createdAtUtc': activity.createdAt.toUtc().toIso8601String(),
  'updatedAtUtc': activity.updatedAt.toUtc().toIso8601String(),
  'revision': activity.revision,
};

Activity activityFromSyncPayload(Map<String, dynamic> payload) {
  if (payload.keys.toSet().difference(_activityFields).isNotEmpty ||
      _activityFields.difference(payload.keys.toSet()).isNotEmpty) {
    throw const FormatException('Invalid activity sync payload fields.');
  }
  final id = payload['id'];
  final title = payload['title'];
  final date = _parseLocalDate(payload['date']);
  final start = payload['startMinute'];
  final end = payload['endMinute'];
  final half = payload['ampmHalf'];
  final description = payload['description'];
  final iconKey = payload['iconKey'];
  final colorValue = payload['colorValue'];
  final recurrence = payload['recurrence'];
  final groupId = payload['groupId'];
  final importance = payload['importance'];
  final deadline = payload['deadline'] == null
      ? null
      : _parseLocalDate(payload['deadline']);
  final isCompleted = payload['isCompleted'];
  final actualDurationSeconds = payload['actualDurationSeconds'];
  final isLocked = payload['isLocked'];
  final excludedRaw = payload['excludedDates'];
  final createdAt = _parseUtcTimestamp(payload['createdAtUtc']);
  final updatedAt = _parseUtcTimestamp(payload['updatedAtUtc']);
  final revision = payload['revision'];

  if (id is! String ||
      !_isUuid(id) ||
      title is! String ||
      title.trim().isEmpty ||
      title.length > 200 ||
      start is! int ||
      start < 0 ||
      start > 719 ||
      end is! int ||
      end < 1 ||
      end > 720 ||
      end <= start ||
      (half != 'am' && half != 'pm') ||
      description is! String ||
      description.length > 5000 ||
      (iconKey != null && (iconKey is! String || iconKey.length > 120)) ||
      colorValue is! int ||
      recurrence is! String ||
      !const {
        'none',
        'daily',
        'weekday',
        'weekly',
        'custom',
      }.contains(recurrence) ||
      (groupId != null &&
          (groupId is! String || groupId.isEmpty || groupId.length > 256)) ||
      importance is! int ||
      importance < 0 ||
      importance > 1 ||
      isCompleted is! bool ||
      actualDurationSeconds is! int ||
      actualDurationSeconds < 0 ||
      isLocked is! bool ||
      excludedRaw is! List ||
      excludedRaw.any((value) => _parseLocalDate(value) == null) ||
      revision is! int ||
      revision < 1 ||
      date == null ||
      (payload['deadline'] != null && deadline == null) ||
      createdAt == null ||
      updatedAt == null) {
    throw const FormatException('Invalid activity sync payload.');
  }
  final excluded = excludedRaw.map((value) => _parseLocalDate(value)!).toList();
  if (excluded.toSet().length != excluded.length) {
    throw const FormatException('Duplicate excluded activity date.');
  }

  return Activity()
    ..syncId = id
    ..revision = revision
    ..title = title
    ..date = date
    ..startMinute = start
    ..endMinute = end
    ..ampmHalf = half == 'am' ? AmPmHalf.am : AmPmHalf.pm
    ..description = description
    ..iconKey = iconKey as String?
    ..colorValue = colorValue
    ..recurrence = recurrence
    ..groupId = groupId as String?
    ..importance = importance
    ..deadline = deadline
    ..isCompleted = isCompleted
    ..actualDurationSeconds = actualDurationSeconds
    ..isLocked = isLocked
    ..excludedDates = excluded
    ..createdAt = createdAt
    ..updatedAt = updatedAt;
}

bool isValidActivityTombstone(Map<String, dynamic> payload, String entityKey) =>
    payload.length == 1 && payload['id'] == entityKey && _isUuid(entityKey);

String _dateText(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

DateTime? _parseLocalDate(Object? value) {
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    return null;
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null || _dateText(parsed) != value) return null;
  return dateOnly(parsed);
}

DateTime? _parseUtcTimestamp(Object? value) {
  if (value is! String) return null;
  final parsed = DateTime.tryParse(value);
  return parsed != null && parsed.isUtc ? parsed : null;
}

bool _isUuid(String value) => RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
).hasMatch(value);
