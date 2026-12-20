import 'package:isar_community/isar.dart';

part 'external_focus_session_receipt.g.dart';

/// Durable idempotency record for a completed/interrupted external timer.
@collection
class ExternalFocusSessionReceipt {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: false)
  late String sessionId;

  late int habitId;
  late DateTime startedAt;
  late DateTime endedAt;
  late int durationSeconds;
  late String status;
}
