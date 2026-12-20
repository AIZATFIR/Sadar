import 'dart:async';
import 'package:isar_community/isar.dart';

import '../../models/preset.dart';
import '../../core/theme.dart';
import '../browser_persistence.dart';

class PresetRepository {
  PresetRepository(this._isar, {BrowserPersistence? browserPersistence})
    : _browserPersistence = browserPersistence {
    if (_isar == null) {
      final saved = _browserPersistence?.load(PresetSchema) ?? const <Preset>[];
      for (final p in saved.isEmpty ? _defaultPresets() : saved) {
        _memPresets[p.id] = p;
      }
      if (_memPresets.isNotEmpty) {
        _memIdCounter = _memPresets.keys.reduce((a, b) => a > b ? a : b) + 1;
      }
    }
  }
  final Isar? _isar;
  final BrowserPersistence? _browserPersistence;

  final Map<int, Preset> _memPresets = {};
  int _memIdCounter = 100;
  final StreamController<void> _memController =
      StreamController<void>.broadcast();

  Stream<List<Preset>> watchAll() {
    if (_isar == null) {
      return _watchMemory();
    }
    return _isar.presets.where().sortByCreatedAt().watch(fireImmediately: true);
  }

  Stream<List<Preset>> _watchMemory() async* {
    List<Preset> query() {
      final list = _memPresets.values.toList();
      list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return list;
    }

    yield query();
    await for (final _ in _memController.stream) {
      yield query();
    }
  }

  Future<int> upsert(Preset p) async {
    if (_isar == null) {
      if (p.id == Isar.autoIncrement || p.id <= 0) {
        p.id = _memIdCounter++;
      }
      _memPresets[p.id] = p;
      _memController.add(null);
      await _persistMemory();
      return p.id;
    }
    return _isar.writeTxn(() => _isar.presets.put(p));
  }

  Future<bool> delete(int id) async {
    if (_isar == null) {
      _memPresets.remove(id);
      _memController.add(null);
      await _persistMemory();
      return true;
    }
    return _isar.writeTxn(() => _isar.presets.delete(id));
  }

  Future<List<Preset>> getAll() async {
    if (_isar == null) {
      final list = _memPresets.values.toList();
      list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return list;
    }
    return _isar.presets.where().sortByCreatedAt().findAll();
  }

  List<Preset> _defaultPresets() => [
    Preset()
      ..id = 1
      ..name = 'Fokus mendalam'
      ..colorValue = presetColors[11]
      ..iconKey = 'computer'
      ..createdAt = DateTime.now(),
    Preset()
      ..id = 2
      ..name = 'Istirahat'
      ..colorValue = presetColors[15]
      ..iconKey = 'spa'
      ..createdAt = DateTime.now(),
    Preset()
      ..id = 3
      ..name = 'Sosial'
      ..colorValue = presetColors[2]
      ..iconKey = 'groups'
      ..createdAt = DateTime.now(),
    Preset()
      ..id = 4
      ..name = 'Hobi'
      ..colorValue = presetColors[14]
      ..iconKey = 'palette'
      ..createdAt = DateTime.now(),
    Preset()
      ..id = 5
      ..name = 'Olahraga'
      ..colorValue = presetColors[7]
      ..iconKey = 'directions_run'
      ..createdAt = DateTime.now(),
    Preset()
      ..id = 6
      ..name = 'Menutup hari'
      ..colorValue = presetColors[13]
      ..iconKey = 'spa'
      ..createdAt = DateTime.now(),
    Preset()
      ..id = 7
      ..name = 'Tidur'
      ..colorValue = presetColors[16]
      ..iconKey = 'bedtime'
      ..createdAt = DateTime.now(),
  ];

  Future<void> _persistMemory() async {
    if (_isar == null && _browserPersistence != null) {
      await _browserPersistence.save(PresetSchema, _memPresets.values);
    }
  }
}
