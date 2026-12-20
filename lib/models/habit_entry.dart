import 'package:isar_community/isar.dart';
import 'package:uuid/uuid.dart';

part 'habit_entry.g.dart';

enum HabitStatus { unmarked, yes, no, skip }

@collection
class HabitEntry {
  Id id = Isar.autoIncrement;

  /// Stable identity for one habit/date record across devices.
  @Index()
  String syncId = const Uuid().v4();

  /// Monotonic revision for opt-in cross-device sync.
  int syncRevision = 0;

  @Index()
  late int habitId;

  /// Normalized date string in 'YYYY-MM-DD' format
  @Index()
  late String dateString;

  @enumerated
  HabitStatus status = HabitStatus.unmarked;

  int valueCompleted = 0; // minutes or count accomplished

  /// Target snapshot at the time of entry to ensure historical immutability (PRD 3 §59, §60)
  int targetSnapshot = 0;

  /// Actual duration in minutes spent on this habit
  int actualDurationMinutes = 0;

  /// Exact timer duration for portable completion history.
  int actualDurationSeconds = 0;

  /// Exact timestamp when this entry was marked completed
  DateTime? completedAt;

  /// Source of the completion ('manual', 'timer', 'focus_clock')
  String source = 'manual';

  String? note; // optional short reflection note

  /// Portable progression undo/history snapshot from Focus Clock/Fitrah.
  String? progressionCompletionSnapshotJson;

  DateTime? createdAt;

  late DateTime updatedAt;
}
