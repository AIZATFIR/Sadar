import '../models/daily_reflection.dart';

Map<String, Object?> encodeReflectionSyncPayload(DailyReflection reflection) =>
    {
      'id': reflection.dateString,
      'feeling': reflection.feeling.name,
      'proudOfToday': reflection.proudOfToday,
      'note': reflection.note,
      'completedCount': reflection.completedCount,
      'totalCount': reflection.totalCount,
      'updatedAtUtc': reflection.updatedAt.toUtc().toIso8601String(),
      'revision': reflection.updatedAt.toUtc().millisecondsSinceEpoch,
    };

DailyReflection decodeReflectionSyncPayload(
  Map<String, dynamic> payload, {
  DailyReflection? existing,
}) => DailyReflection()
  ..id = existing?.id ?? DailyReflection().id
  ..dateString = payload['id'] as String
  ..feeling = ReflectionFeeling.values.byName(payload['feeling'] as String)
  ..proudOfToday = payload['proudOfToday'] as String
  ..note = payload['note'] as String
  ..completedCount = payload['completedCount'] as int
  ..totalCount = payload['totalCount'] as int
  ..updatedAt = DateTime.parse(payload['updatedAtUtc'] as String).toLocal();

void validateReflectionPayload(
  Map<String, dynamic> payload, {
  required String entityKey,
  required int baseRevision,
  required bool tombstone,
}) {
  if (tombstone) {
    if (payload.length != 1 || payload['id'] != entityKey) {
      throw const FormatException('Invalid reflection tombstone.');
    }
    return;
  }
  const fields = {
    'id',
    'feeling',
    'proudOfToday',
    'note',
    'completedCount',
    'totalCount',
    'updatedAtUtc',
    'revision',
  };
  final updatedAt = DateTime.tryParse(payload['updatedAtUtc'] as String? ?? '');
  final revision = payload['revision'];
  final date = payload['id'];
  final feeling = payload['feeling'];
  final proud = payload['proudOfToday'];
  final note = payload['note'];
  final completed = payload['completedCount'];
  final total = payload['totalCount'];
  if (payload.keys.toSet().difference(fields).isNotEmpty ||
      fields.difference(payload.keys.toSet()).isNotEmpty ||
      date != entityKey ||
      date is! String ||
      !_validDate(date) ||
      feeling is! String ||
      !ReflectionFeeling.values.any((value) => value.name == feeling) ||
      proud is! String ||
      proud.length > 3000 ||
      note is! String ||
      note.length > 10000 ||
      completed is! int ||
      completed < 0 ||
      completed > 1000000 ||
      total is! int ||
      total < 0 ||
      total > 1000000 ||
      updatedAt == null ||
      !updatedAt.isUtc ||
      revision is! int ||
      revision <= baseRevision ||
      revision != updatedAt.millisecondsSinceEpoch) {
    throw const FormatException('Invalid reflection sync payload.');
  }
}

bool _validDate(String value) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
  if (match == null) return false;
  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  final date = DateTime.utc(year, month, day);
  return date.year == year && date.month == month && date.day == day;
}
