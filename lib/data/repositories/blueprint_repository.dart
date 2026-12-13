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
        _ensureOfficialTemplates();
      } catch (_) {
        _blueprints.clear();
        _seedOfficial();
      }
    } else {
      _seedOfficial();
    }
  }

  void _seedOfficial() {
    _blueprints.addAll(RoutineBlueprint.officialTemplates());
  }

  void _ensureOfficialTemplates() {
    final legacyMuslim = _blueprints.any(
      (blueprint) =>
          blueprint.id == 101 &&
          blueprint.author == 'Official Dev' &&
          blueprint.name == '5 Pillars of Muslim Time Management' &&
          blueprint.category == 'Spiritual & Focus' &&
          blueprint.blocks.length == 6 &&
          blueprint.blocks.first.title == 'Subuh & Barakah Deep Work',
    );
    final legacyHighPerformer = _blueprints.any(
      (blueprint) =>
          blueprint.id == 102 &&
          blueprint.author == 'Official Dev' &&
          blueprint.name == 'The Balanced High-Performer' &&
          blueprint.category == 'High Performance' &&
          blueprint.blocks.length == 7 &&
          blueprint.blocks.first.title == 'Morning Ritual & Mindful Movement',
    );

    if (legacyMuslim && legacyHighPerformer) {
      _blueprints.removeWhere(
        (blueprint) =>
            blueprint.author == 'Official Dev' &&
            (blueprint.id == 101 || blueprint.id == 102),
      );
      _blueprints.insertAll(0, RoutineBlueprint.officialTemplates());
      _schedulePersist();
      return;
    }

    final savedIds = _blueprints
        .where((blueprint) => blueprint.author == 'Official Dev')
        .map((blueprint) => blueprint.id)
        .toSet();
    final missing = RoutineBlueprint.officialTemplates()
        .where((blueprint) => !savedIds.contains(blueprint.id))
        .toList();
    if (missing.isNotEmpty) {
      _blueprints.insertAll(0, missing);
      _schedulePersist();
    }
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
