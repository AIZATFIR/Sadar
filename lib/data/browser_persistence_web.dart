import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:isar_community/isar.dart';

import 'browser_database_lock.dart';

typedef BrowserCollectionWrite = ({
  CollectionSchema<dynamic> schema,
  Iterable<dynamic> values,
});

class _RecordsDatabase extends GeneratedDatabase {
  _RecordsDatabase(super.connection) : super.connect();

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async => customStatement(
      'CREATE TABLE records (collection TEXT PRIMARY KEY NOT NULL, payload TEXT NOT NULL)',
    ),
    onUpgrade: (_, from, to) =>
        throw StateError('Unsupported browser storage version $from'),
    beforeOpen: (details) async {
      if (details.versionBefore != null &&
          details.versionBefore! > schemaVersion) {
        throw StateError('This browser data needs a newer app version');
      }
    },
  );
}

/// Durable local browser storage. Isar Community 3.x does not support Web;
/// Android continues to use its existing Isar database unchanged.
class BrowserPersistence {
  BrowserPersistence._(this._db, this._tabLock);

  final _RecordsDatabase _db;
  final BrowserDatabaseLock? _tabLock;
  final Map<String, List<Map<String, dynamic>>> _records = {};
  final Map<String, String> _raw = {};
  Future<void> _writes = Future<void>.value();

  static Future<BrowserPersistence> open({
    String name = 'sadar_local_v1',
  }) async {
    final probe = await WasmDatabase.probe(
      databaseName: name,
      sqlite3Uri: Uri.base.resolve('sqlite3.wasm'),
      driftWorkerUri: Uri.base.resolve('drift_worker.js'),
    );
    final existing = probe.existingDatabases
        .where((entry) => entry.$2 == name)
        .toList();
    final modes =
        probe.availableStorages
            .where(
              (mode) =>
                  mode != WasmStorageImplementation.inMemory &&
                  mode != WasmStorageImplementation.unsafeIndexedDb,
            )
            .toList()
          ..sort((a, b) => a.index.compareTo(b.index));
    BrowserDatabaseLock? tabLock;
    final mode = modes.firstOrNull;
    final canUseIndexedDb =
        existing.isEmpty ||
        existing.any((entry) => entry.$1 == WebStorageApi.indexedDb);
    final selectedMode =
        mode ??
        (canUseIndexedDb &&
                probe.availableStorages.contains(
                  WasmStorageImplementation.unsafeIndexedDb,
                )
            ? WasmStorageImplementation.unsafeIndexedDb
            : null);
    if (selectedMode == null) {
      throw UnsupportedError(
        'Durable browser storage is unavailable in this browser.',
      );
    }

    if (selectedMode == WasmStorageImplementation.unsafeIndexedDb) {
      tabLock = await BrowserDatabaseLock.acquire('sadar-db-$name');
    }

    _RecordsDatabase? db;
    try {
      final openedDb = _RecordsDatabase(await probe.open(selectedMode, name));
      db = openedDb;
      final storage = BrowserPersistence._(openedDb, tabLock);
      for (final row
          in await openedDb
              .customSelect('SELECT collection,payload FROM records')
              .get()) {
        final collection = row.read<String>('collection');
        final payload = row.read<String>('payload');
        if (collection.startsWith('raw:')) {
          storage._raw[collection.substring(4)] = payload;
        } else {
          final decoded = jsonDecode(payload) as List<dynamic>;
          storage._records[collection] = decoded
              .map((value) => Map<String, dynamic>.from(value as Map))
              .toList();
        }
      }
      return storage;
    } catch (_) {
      try {
        await db?.close();
      } finally {
        await tabLock?.close();
      }
      rethrow;
    }
  }

  List<T> load<T>(CollectionSchema<T> schema) =>
      (_records[schema.name] ?? const <Map<String, dynamic>>[])
          .map((record) => IsarJsonCodec.decode(schema, record))
          .toList();

  String? loadRaw(String key) => _raw[key];

  Future<void> save<T>(CollectionSchema<T> schema, Iterable<T> values) =>
      saveBatch(collections: [(schema: schema, values: values)]);

  Future<void> saveRaw(String key, String value) =>
      saveBatch(rawRecords: {key: value});

  Future<void> saveBatch({
    List<BrowserCollectionWrite> collections = const [],
    Map<String, String> rawRecords = const {},
  }) {
    final encoded = <String, List<Map<String, dynamic>>>{
      for (final collection in collections)
        collection.schema.name: collection.values
            .map((value) => IsarJsonCodec.encode(collection.schema, value))
            .toList(),
    };
    final raw = Map<String, String>.of(rawRecords);
    return _queueWrite(() async {
      await _db.transaction(() async {
        for (final entry in encoded.entries) {
          await _write(entry.key, jsonEncode(entry.value));
        }
        for (final entry in raw.entries) {
          await _write('raw:${entry.key}', entry.value);
        }
      });
      _records.addAll(encoded);
      _raw.addAll(raw);
    });
  }

  /// Serializes a read-modify-write over selected collections. Used by sync so
  /// an acknowledgement cannot overwrite local changes queued by another
  /// browser action in the same tab.
  Future<T> updateCollections<T>({
    required List<CollectionSchema<dynamic>> schemas,
    required Future<T> Function(Map<String, List<dynamic>> collections) update,
  }) => _queueWriteResult(() async {
    final collections = <String, List<dynamic>>{
      for (final schema in schemas) schema.name: load(schema),
    };
    final result = await update(collections);
    final encoded = <String, List<Map<String, dynamic>>>{
      for (final schema in schemas)
        schema.name: (collections[schema.name] ?? const <dynamic>[])
            .map((value) => IsarJsonCodec.encode(schema, value))
            .toList(),
    };
    await _db.transaction(() async {
      for (final entry in encoded.entries) {
        await _write(entry.key, jsonEncode(entry.value));
      }
    });
    _records.addAll(encoded);
    return result;
  });

  Future<void> _write(String collection, String payload) => _db.customStatement(
    'INSERT INTO records(collection,payload) VALUES(?,?) ON CONFLICT(collection) DO UPDATE SET payload=excluded.payload',
    [collection, payload],
  );

  Future<void> _queueWrite(Future<void> Function() write) {
    return _queueWriteResult(write);
  }

  Future<T> _queueWriteResult<T>(Future<T> Function() write) {
    final next = _writes.then((_) => write());
    _writes = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<void> flush() => _writes;

  Future<void> close() async {
    try {
      await flush();
      await _db.close();
    } finally {
      await _tabLock?.close();
    }
  }
}

/// Uses the same generated Isar serializer as Android so browser records keep
/// every model field without maintaining a second hand-written schema.
class IsarJsonCodec {
  static Map<String, dynamic> encode<T>(CollectionSchema<T> schema, T value) {
    final writer = _JsonIsarWriter();
    final offsets = _offsets(schema);
    // Generated Isar collection codecs are the source of truth for field maps.
    // ignore: invalid_use_of_protected_member
    schema.serialize(value, writer, offsets, const {});
    return {'id': schema.getId(value), 'values': writer.values};
  }

  static T decode<T>(CollectionSchema<T> schema, Map<String, dynamic> record) {
    final id = record['id'];
    final values = record['values'];
    if (id is! int || values is! Map) {
      throw const FormatException('Invalid local browser record');
    }
    // ignore: invalid_use_of_protected_member
    return schema.deserialize(
      id,
      _JsonIsarReader(Map<String, dynamic>.from(values)),
      _offsets(schema),
      const {},
    );
  }

  static List<int> _offsets(CollectionSchema<dynamic> schema) =>
      List<int>.generate(schema.properties.length, (index) => index);
}

class _JsonIsarWriter implements IsarWriter {
  final Map<String, Object?> values = {};
  void _put(int offset, Object? value) => values['$offset'] = value;

  @override
  void writeBool(int offset, bool? value) => _put(offset, value);
  @override
  void writeByte(int offset, int value) => _put(offset, value);
  @override
  void writeInt(int offset, int? value) => _put(offset, value);
  @override
  void writeLong(int offset, int? value) => _put(offset, value);
  @override
  void writeFloat(int offset, double? value) => _put(offset, value);
  @override
  void writeDouble(int offset, double? value) => _put(offset, value);
  @override
  void writeDateTime(int offset, DateTime? value) =>
      _put(offset, value?.toIso8601String());
  @override
  void writeString(int offset, String? value) => _put(offset, value);
  @override
  void writeBoolList(int offset, List<bool?>? value) => _put(offset, value);
  @override
  void writeByteList(int offset, List<int>? value) => _put(offset, value);
  @override
  void writeIntList(int offset, List<int?>? value) => _put(offset, value);
  @override
  void writeLongList(int offset, List<int?>? value) => _put(offset, value);
  @override
  void writeFloatList(int offset, List<double?>? value) => _put(offset, value);
  @override
  void writeDoubleList(int offset, List<double?>? value) => _put(offset, value);
  @override
  void writeDateTimeList(int offset, List<DateTime?>? value) =>
      _put(offset, value?.map((date) => date?.toIso8601String()).toList());
  @override
  void writeStringList(int offset, List<String?>? value) => _put(offset, value);
  @override
  void writeObject<T>(
    int offset,
    Map<Type, List<int>> allOffsets,
    Serialize<T> serialize,
    T? value,
  ) => throw UnsupportedError('Embedded browser records are not configured');
  @override
  void writeObjectList<T>(
    int offset,
    Map<Type, List<int>> allOffsets,
    Serialize<T> serialize,
    List<T?>? values,
  ) => throw UnsupportedError('Embedded browser records are not configured');
}

class _JsonIsarReader implements IsarReader {
  _JsonIsarReader(this.values);
  final Map<String, dynamic> values;
  dynamic _get(int offset) => values['$offset'];
  int _int(int offset) => (_get(offset) as num).toInt();
  double _double(int offset) => (_get(offset) as num).toDouble();
  DateTime _date(int offset) => DateTime.parse(_get(offset) as String);
  DateTime? _dateOrNull(int offset) =>
      _get(offset) == null ? null : _date(offset);

  @override
  bool readBool(int offset) => _get(offset) as bool;
  @override
  bool? readBoolOrNull(int offset) => _get(offset) as bool?;
  @override
  int readByte(int offset) => _int(offset);
  @override
  int? readByteOrNull(int offset) => (_get(offset) as num?)?.toInt();
  @override
  int readInt(int offset) => _int(offset);
  @override
  int? readIntOrNull(int offset) => (_get(offset) as num?)?.toInt();
  @override
  int readLong(int offset) => _int(offset);
  @override
  int? readLongOrNull(int offset) => (_get(offset) as num?)?.toInt();
  @override
  double readFloat(int offset) => _double(offset);
  @override
  double? readFloatOrNull(int offset) => (_get(offset) as num?)?.toDouble();
  @override
  double readDouble(int offset) => _double(offset);
  @override
  double? readDoubleOrNull(int offset) => (_get(offset) as num?)?.toDouble();
  @override
  DateTime readDateTime(int offset) => _date(offset);
  @override
  DateTime? readDateTimeOrNull(int offset) => _dateOrNull(offset);
  @override
  String readString(int offset) => _get(offset) as String;
  @override
  String? readStringOrNull(int offset) => _get(offset) as String?;
  @override
  List<bool>? readBoolList(int offset) => (_get(offset) as List?)?.cast<bool>();
  @override
  List<bool?>? readBoolOrNullList(int offset) =>
      (_get(offset) as List?)?.cast<bool?>();
  @override
  List<int>? readByteList(int offset) => (_get(offset) as List?)?.cast<int>();
  @override
  List<int>? readIntList(int offset) => (_get(offset) as List?)?.cast<int>();
  @override
  List<int?>? readIntOrNullList(int offset) =>
      (_get(offset) as List?)?.cast<int?>();
  @override
  List<int>? readLongList(int offset) => (_get(offset) as List?)?.cast<int>();
  @override
  List<int?>? readLongOrNullList(int offset) =>
      (_get(offset) as List?)?.cast<int?>();
  @override
  List<double>? readFloatList(int offset) =>
      (_get(offset) as List?)?.cast<double>();
  @override
  List<double?>? readFloatOrNullList(int offset) =>
      (_get(offset) as List?)?.cast<double?>();
  @override
  List<double>? readDoubleList(int offset) =>
      (_get(offset) as List?)?.cast<double>();
  @override
  List<double?>? readDoubleOrNullList(int offset) =>
      (_get(offset) as List?)?.cast<double?>();
  @override
  List<DateTime>? readDateTimeList(int offset) => (_get(offset) as List?)
      ?.map((value) => DateTime.parse(value as String))
      .toList();
  @override
  List<DateTime?>? readDateTimeOrNullList(int offset) => (_get(offset) as List?)
      ?.map((value) => value == null ? null : DateTime.parse(value as String))
      .toList();
  @override
  List<String>? readStringList(int offset) =>
      (_get(offset) as List?)?.cast<String>();
  @override
  List<String?>? readStringOrNullList(int offset) =>
      (_get(offset) as List?)?.cast<String?>();
  @override
  T? readObjectOrNull<T>(
    int offset,
    Deserialize<T> deserialize,
    Map<Type, List<int>> allOffsets,
  ) => throw UnsupportedError('Embedded browser records are not configured');
  @override
  List<T>? readObjectList<T>(
    int offset,
    Deserialize<T> deserialize,
    Map<Type, List<int>> allOffsets,
    T defaultValue,
  ) => throw UnsupportedError('Embedded browser records are not configured');
  @override
  List<T?>? readObjectOrNullList<T>(
    int offset,
    Deserialize<T> deserialize,
    Map<Type, List<int>> allOffsets,
  ) => throw UnsupportedError('Embedded browser records are not configured');
}
