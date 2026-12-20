import 'package:isar_community/isar.dart';

part 'activity_sync_outbox.g.dart';

/// Durable local copy of an activity operation awaiting upload or conflict
/// review. It is committed in the same Isar transaction as the activity.
@collection
@Name('ActivitySyncOutbox43710')
class ActivitySyncOutbox {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: false)
  late String operationId;

  @Index()
  late String entityKey;

  /// Prevents queued changes from one signed-in account reaching another.
  String? ownerUid;

  /// `pending` entries may be uploaded; `conflict` entries are preserved for
  /// review and must never be pushed as if they were the selected version.
  String state = 'pending';
  String operationJson = '';
  String? conflictReason;
  late DateTime createdAt;
}
