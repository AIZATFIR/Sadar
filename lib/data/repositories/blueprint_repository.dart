import 'dart:async';
import 'dart:convert';
import '../../models/routine_blueprint.dart';
import '../browser_persistence.dart';

class BlueprintRepository {
  final List<RoutineBlueprint> _blueprints = [];
  final _controller = StreamController<List<RoutineBlueprint>>.broadcast();
  final BrowserPersistence? _browserPersistence;

  BlueprintRepository({BrowserPersistence? browserPersistence})
    : _browserPersistence = browserPersistence {
    final saved = _browserPersistence?.loadRaw('blueprints');
    if (saved != null) {
      try {
        _blueprints.addAll(
          (jsonDecode(saved) as List<dynamic>).map(
            (value) => RoutineBlueprint.fromJson(value as Map<String, dynamic>),
          ),
        );
      } catch (_) {
        _seedOfficial();
      }
    } else {
      _seedOfficial();
    }
  }

  void _seedOfficial() {
    _blueprints.addAll([
      RoutineBlueprint.muslimFivePillars(),
      RoutineBlueprint.balancedHighPerformer(),
    ]);
  }

  void _schedulePersist() {
    final storage = _browserPersistence;
    if (storage == null) return;
    unawaited(
      storage
          .saveRaw(
            'blueprints',
            jsonEncode(
              _blueprints.map((blueprint) => blueprint.toJson()).toList(),
            ),
          )
          .catchError((Object _) {}),
    );
  }

  Stream<List<RoutineBlueprint>> watchAll() {
    // Send immediate snapshot
    scheduleMicrotask(() => _controller.add(List.unmodifiable(_blueprints)));
    return _controller.stream;
  }

  List<RoutineBlueprint> getAll() => List.unmodifiable(_blueprints);

  List<RoutineBlueprint> getOfficial() =>
      _blueprints.where((b) => b.author == 'Official Dev').toList();

  List<RoutineBlueprint> getCustom() =>
      _blueprints.where((b) => b.author != 'Official Dev').toList();

  void save(RoutineBlueprint blueprint) {
    final idx = _blueprints.indexWhere((b) => b.id == blueprint.id);
    if (idx >= 0) {
      _blueprints[idx] = blueprint;
    } else {
      if (blueprint.id == 0) {
        blueprint.id = DateTime.now().millisecondsSinceEpoch;
      }
      _blueprints.add(blueprint);
    }
    _controller.add(List.unmodifiable(_blueprints));
    _schedulePersist();
  }

  void delete(int id) {
    _blueprints.removeWhere((b) => b.id == id && b.author != 'Official Dev');
    _controller.add(List.unmodifiable(_blueprints));
    _schedulePersist();
  }

  void dispose() {
    _controller.close();
  }
}
