import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'reflection_sync_codec.dart';

/// Versioned, idempotent description of one local durable-data change.
///
/// Credentials, app settings and the active timer are intentionally outside the
/// supported entity list. The server stores these as immutable operation
/// receipts under the authenticated user's path.
class SyncOperation {
  SyncOperation._({
    required this.operationId,
    required this.sourceStoreId,
    required this.entityType,
    required this.entityKey,
    required this.baseRevision,
    required this.payload,
    required this.payloadHash,
    required this.updatedAtUtc,
    required this.tombstone,
    this.acknowledgedAtUtc,
  });

  static const schemaVersion = 1;
  static const supportedEntityTypes = <String>{
    'goal',
    'activity',
    'task',
    'habit',
    'habitEntry',
    'reflection',
  };

  final String operationId;
  final String sourceStoreId;
  final String entityType;
  final String entityKey;
  final int baseRevision;
  final Map<String, Object?> payload;
  final String payloadHash;
  final DateTime updatedAtUtc;
  final bool tombstone;
  final DateTime? acknowledgedAtUtc;

  factory SyncOperation.create({
    required String operationId,
    required String sourceStoreId,
    required String entityType,
    required String entityKey,
    required int baseRevision,
    required Map<String, Object?> payload,
    required DateTime updatedAtUtc,
    bool tombstone = false,
  }) {
    final normalized = _normalize(payload);
    final normalizedTime = updatedAtUtc.toUtc();
    final cleanOperationId = _requiredText(operationId);
    final cleanSourceStoreId = _requiredText(sourceStoreId);
    final cleanEntityType = _supportedType(entityType);
    final cleanEntityKey = _requiredText(entityKey);
    final cleanBaseRevision = _revision(baseRevision);
    if (cleanEntityType == 'reflection') {
      validateReflectionPayload(
        Map<String, dynamic>.from(normalized),
        entityKey: cleanEntityKey,
        baseRevision: cleanBaseRevision,
        tombstone: tombstone,
      );
    }
    return SyncOperation._(
      operationId: cleanOperationId,
      sourceStoreId: cleanSourceStoreId,
      entityType: cleanEntityType,
      entityKey: cleanEntityKey,
      baseRevision: cleanBaseRevision,
      payload: normalized,
      payloadHash: _contentHash(
        operationId: cleanOperationId,
        sourceStoreId: cleanSourceStoreId,
        entityType: cleanEntityType,
        entityKey: cleanEntityKey,
        baseRevision: cleanBaseRevision,
        payload: normalized,
        updatedAtUtc: normalizedTime,
        tombstone: tombstone,
      ),
      updatedAtUtc: normalizedTime,
      tombstone: tombstone,
    );
  }

  SyncOperation acknowledge(DateTime time) => SyncOperation._(
    operationId: operationId,
    sourceStoreId: sourceStoreId,
    entityType: entityType,
    entityKey: entityKey,
    baseRevision: baseRevision,
    payload: payload,
    payloadHash: payloadHash,
    updatedAtUtc: updatedAtUtc,
    tombstone: tombstone,
    acknowledgedAtUtc: time.toUtc(),
  );

  Map<String, Object?> encode() => {
    'version': schemaVersion,
    'operationId': operationId,
    'sourceStoreId': sourceStoreId,
    'entityType': entityType,
    'entityKey': entityKey,
    'baseRevision': baseRevision,
    'payload': payload,
    'payloadHash': payloadHash,
    'updatedAtUtc': updatedAtUtc.toIso8601String(),
    'tombstone': tombstone,
    'acknowledgedAtUtc': acknowledgedAtUtc?.toIso8601String(),
  };

  factory SyncOperation.decode(Map<String, dynamic> json) {
    const expectedFields = {
      'version',
      'operationId',
      'sourceStoreId',
      'entityType',
      'entityKey',
      'baseRevision',
      'payload',
      'payloadHash',
      'updatedAtUtc',
      'tombstone',
      'acknowledgedAtUtc',
    };
    if (json.keys.toSet().difference(expectedFields).isNotEmpty ||
        expectedFields.difference(json.keys.toSet()).isNotEmpty ||
        json['version'] != schemaVersion ||
        json['payload'] is! Map) {
      throw const FormatException('Unsupported sync operation version');
    }
    final payload = _normalize(
      Map<String, Object?>.from(json['payload'] as Map),
    );
    final operationId = _requiredText(json['operationId']);
    final sourceStoreId = _requiredText(json['sourceStoreId']);
    final entityType = _supportedType(json['entityType']);
    final entityKey = _requiredText(json['entityKey']);
    final baseRevision = _revision(json['baseRevision']);
    final hash = json['payloadHash'];
    final updated = DateTime.tryParse(json['updatedAtUtc'] as String? ?? '');
    final ackText = json['acknowledgedAtUtc'];
    final acknowledged = ackText == null
        ? null
        : DateTime.tryParse(ackText as String);
    if (updated == null || (ackText != null && acknowledged == null)) {
      throw const FormatException('Invalid sync operation timestamp');
    }
    final normalizedTime = updated.toUtc();
    final tombstone = json['tombstone'];
    if (tombstone is! bool) {
      throw const FormatException('Invalid sync operation tombstone');
    }
    if (entityType == 'reflection') {
      validateReflectionPayload(
        Map<String, dynamic>.from(payload),
        entityKey: entityKey,
        baseRevision: baseRevision,
        tombstone: tombstone,
      );
    }
    if (hash is! String ||
        hash !=
            _contentHash(
              operationId: operationId,
              sourceStoreId: sourceStoreId,
              entityType: entityType,
              entityKey: entityKey,
              baseRevision: baseRevision,
              payload: payload,
              updatedAtUtc: normalizedTime,
              tombstone: tombstone,
            )) {
      throw const FormatException('Sync operation content hash mismatch');
    }
    return SyncOperation._(
      operationId: operationId,
      sourceStoreId: sourceStoreId,
      entityType: entityType,
      entityKey: entityKey,
      baseRevision: baseRevision,
      payload: payload,
      payloadHash: hash,
      updatedAtUtc: normalizedTime,
      tombstone: tombstone,
      acknowledgedAtUtc: acknowledged?.toUtc(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SyncOperation &&
      jsonEncode(encode()) == jsonEncode(other.encode());

  @override
  int get hashCode => Object.hash(operationId, payloadHash, acknowledgedAtUtc);

  static String _hash(Object? value) =>
      sha256.convert(utf8.encode(_canonical(value))).toString();

  static String _contentHash({
    required String operationId,
    required String sourceStoreId,
    required String entityType,
    required String entityKey,
    required int baseRevision,
    required Map<String, Object?> payload,
    required DateTime updatedAtUtc,
    required bool tombstone,
  }) => _hash({
    'version': schemaVersion,
    'operationId': operationId,
    'sourceStoreId': sourceStoreId,
    'entityType': entityType,
    'entityKey': entityKey,
    'baseRevision': baseRevision,
    'payload': payload,
    'updatedAtUtc': updatedAtUtc.toIso8601String(),
    'tombstone': tombstone,
  });

  static String _canonical(Object? value) {
    if (value is Map) {
      final keys = value.keys.cast<String>().toList()..sort();
      return '{${keys.map((key) => '${jsonEncode(key)}:${_canonical(value[key])}').join(',')}}';
    }
    if (value is List) return '[${value.map(_canonical).join(',')}]';
    return jsonEncode(value);
  }

  static Map<String, Object?> _normalize(Map<String, Object?> source) {
    final encoded = jsonEncode(source);
    return _freeze(jsonDecode(encoded)) as Map<String, Object?>;
  }

  static Object? _freeze(Object? value) {
    if (value is Map) {
      return Map<String, Object?>.unmodifiable({
        for (final entry in value.entries)
          entry.key as String: _freeze(entry.value),
      });
    }
    if (value is List) return List<Object?>.unmodifiable(value.map(_freeze));
    return value;
  }

  static String _requiredText(Object? value) {
    if (value is! String ||
        value.trim().isEmpty ||
        value.length > 256 ||
        value.contains('/')) {
      throw const FormatException('Invalid sync operation identifier');
    }
    return value;
  }

  static String _supportedType(Object? value) {
    if (value is! String || !supportedEntityTypes.contains(value)) {
      throw const FormatException('Unsupported sync entity type');
    }
    return value;
  }

  static int _revision(Object? value) {
    if (value is! int || value < 0) {
      throw const FormatException('Invalid sync base revision');
    }
    return value;
  }
}
