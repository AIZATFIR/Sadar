import 'package:isar_community/isar.dart';

typedef BrowserCollectionWrite = ({
  CollectionSchema<dynamic> schema,
  Iterable<dynamic> values,
});

/// Native apps keep their existing Isar database and don't open browser storage.
class BrowserPersistence {
  static Future<BrowserPersistence> open({String name = 'sadar_local_v1'}) =>
      throw UnsupportedError('Browser persistence is only available on Web.');

  List<T> load<T>(CollectionSchema<T> schema) => const [];

  String? loadRaw(String key) => null;

  Future<void> save<T>(CollectionSchema<T> schema, Iterable<T> values) async {}

  Future<void> saveRaw(String key, String value) async {}

  Future<void> saveBatch({
    List<BrowserCollectionWrite> collections = const [],
    Map<String, String> rawRecords = const {},
  }) async {}

  Future<T> updateCollections<T>({
    required List<CollectionSchema<dynamic>> schemas,
    required Future<T> Function(Map<String, List<dynamic>> collections) update,
  }) => throw UnsupportedError('Browser persistence is only available on Web.');

  Future<void> flush() async {}

  Future<void> close() async {}
}
