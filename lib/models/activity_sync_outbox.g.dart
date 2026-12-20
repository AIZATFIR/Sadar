// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'activity_sync_outbox.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types, experimental_member_use

extension GetActivitySyncOutboxCollection on Isar {
  IsarCollection<ActivitySyncOutbox> get activitySyncOutboxs =>
      this.collection();
}

const ActivitySyncOutboxSchema = CollectionSchema(
  name: r'ActivitySyncOutbox43710',
  id: 9128690330637173477,
  properties: {
    r'conflictReason': PropertySchema(
      id: 0,
      name: r'conflictReason',
      type: IsarType.string,
    ),
    r'createdAt': PropertySchema(
      id: 1,
      name: r'createdAt',
      type: IsarType.dateTime,
    ),
    r'entityKey': PropertySchema(
      id: 2,
      name: r'entityKey',
      type: IsarType.string,
    ),
    r'operationId': PropertySchema(
      id: 3,
      name: r'operationId',
      type: IsarType.string,
    ),
    r'operationJson': PropertySchema(
      id: 4,
      name: r'operationJson',
      type: IsarType.string,
    ),
    r'ownerUid': PropertySchema(
      id: 5,
      name: r'ownerUid',
      type: IsarType.string,
    ),
    r'state': PropertySchema(id: 6, name: r'state', type: IsarType.string),
  },

  estimateSize: _activitySyncOutboxEstimateSize,
  serialize: _activitySyncOutboxSerialize,
  deserialize: _activitySyncOutboxDeserialize,
  deserializeProp: _activitySyncOutboxDeserializeProp,
  idName: r'id',
  indexes: {
    r'operationId': IndexSchema(
      id: 7498062369325286803,
      name: r'operationId',
      unique: true,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'operationId',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
    r'entityKey': IndexSchema(
      id: -9036825346649120373,
      name: r'entityKey',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'entityKey',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
  },
  links: {},
  embeddedSchemas: {},

  getId: _activitySyncOutboxGetId,
  getLinks: _activitySyncOutboxGetLinks,
  attach: _activitySyncOutboxAttach,
  version: '3.4.1',
);

int _activitySyncOutboxEstimateSize(
  ActivitySyncOutbox object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  {
    final value = object.conflictReason;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.entityKey.length * 3;
  bytesCount += 3 + object.operationId.length * 3;
  bytesCount += 3 + object.operationJson.length * 3;
  {
    final value = object.ownerUid;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.state.length * 3;
  return bytesCount;
}

void _activitySyncOutboxSerialize(
  ActivitySyncOutbox object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeString(offsets[0], object.conflictReason);
  writer.writeDateTime(offsets[1], object.createdAt);
  writer.writeString(offsets[2], object.entityKey);
  writer.writeString(offsets[3], object.operationId);
  writer.writeString(offsets[4], object.operationJson);
  writer.writeString(offsets[5], object.ownerUid);
  writer.writeString(offsets[6], object.state);
}

ActivitySyncOutbox _activitySyncOutboxDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = ActivitySyncOutbox();
  object.conflictReason = reader.readStringOrNull(offsets[0]);
  object.createdAt = reader.readDateTime(offsets[1]);
  object.entityKey = reader.readString(offsets[2]);
  object.id = id;
  object.operationId = reader.readString(offsets[3]);
  object.operationJson = reader.readString(offsets[4]);
  object.ownerUid = reader.readStringOrNull(offsets[5]);
  object.state = reader.readString(offsets[6]);
  return object;
}

P _activitySyncOutboxDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readStringOrNull(offset)) as P;
    case 1:
      return (reader.readDateTime(offset)) as P;
    case 2:
      return (reader.readString(offset)) as P;
    case 3:
      return (reader.readString(offset)) as P;
    case 4:
      return (reader.readString(offset)) as P;
    case 5:
      return (reader.readStringOrNull(offset)) as P;
    case 6:
      return (reader.readString(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _activitySyncOutboxGetId(ActivitySyncOutbox object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _activitySyncOutboxGetLinks(
  ActivitySyncOutbox object,
) {
  return [];
}

void _activitySyncOutboxAttach(
  IsarCollection<dynamic> col,
  Id id,
  ActivitySyncOutbox object,
) {
  object.id = id;
}

extension ActivitySyncOutboxByIndex on IsarCollection<ActivitySyncOutbox> {
  Future<ActivitySyncOutbox?> getByOperationId(String operationId) {
    return getByIndex(r'operationId', [operationId]);
  }

  ActivitySyncOutbox? getByOperationIdSync(String operationId) {
    return getByIndexSync(r'operationId', [operationId]);
  }

  Future<bool> deleteByOperationId(String operationId) {
    return deleteByIndex(r'operationId', [operationId]);
  }

  bool deleteByOperationIdSync(String operationId) {
    return deleteByIndexSync(r'operationId', [operationId]);
  }

  Future<List<ActivitySyncOutbox?>> getAllByOperationId(
    List<String> operationIdValues,
  ) {
    final values = operationIdValues.map((e) => [e]).toList();
    return getAllByIndex(r'operationId', values);
  }

  List<ActivitySyncOutbox?> getAllByOperationIdSync(
    List<String> operationIdValues,
  ) {
    final values = operationIdValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'operationId', values);
  }

  Future<int> deleteAllByOperationId(List<String> operationIdValues) {
    final values = operationIdValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'operationId', values);
  }

  int deleteAllByOperationIdSync(List<String> operationIdValues) {
    final values = operationIdValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'operationId', values);
  }

  Future<Id> putByOperationId(ActivitySyncOutbox object) {
    return putByIndex(r'operationId', object);
  }

  Id putByOperationIdSync(ActivitySyncOutbox object, {bool saveLinks = true}) {
    return putByIndexSync(r'operationId', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllByOperationId(List<ActivitySyncOutbox> objects) {
    return putAllByIndex(r'operationId', objects);
  }

  List<Id> putAllByOperationIdSync(
    List<ActivitySyncOutbox> objects, {
    bool saveLinks = true,
  }) {
    return putAllByIndexSync(r'operationId', objects, saveLinks: saveLinks);
  }
}

extension ActivitySyncOutboxQueryWhereSort
    on QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QWhere> {
  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterWhere> anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension ActivitySyncOutboxQueryWhere
    on QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QWhereClause> {
  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterWhereClause>
  idEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(lower: id, upper: id));
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterWhereClause>
  idNotEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterWhereClause>
  idGreaterThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterWhereClause>
  idLessThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterWhereClause>
  idBetween(
    Id lowerId,
    Id upperId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.between(
          lower: lowerId,
          includeLower: includeLower,
          upper: upperId,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterWhereClause>
  operationIdEqualTo(String operationId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(
          indexName: r'operationId',
          value: [operationId],
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterWhereClause>
  operationIdNotEqualTo(String operationId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'operationId',
                lower: [],
                upper: [operationId],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'operationId',
                lower: [operationId],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'operationId',
                lower: [operationId],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'operationId',
                lower: [],
                upper: [operationId],
                includeUpper: false,
              ),
            );
      }
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterWhereClause>
  entityKeyEqualTo(String entityKey) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'entityKey', value: [entityKey]),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterWhereClause>
  entityKeyNotEqualTo(String entityKey) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'entityKey',
                lower: [],
                upper: [entityKey],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'entityKey',
                lower: [entityKey],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'entityKey',
                lower: [entityKey],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'entityKey',
                lower: [],
                upper: [entityKey],
                includeUpper: false,
              ),
            );
      }
    });
  }
}

extension ActivitySyncOutboxQueryFilter
    on QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QFilterCondition> {
  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  conflictReasonIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'conflictReason'),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  conflictReasonIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'conflictReason'),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  conflictReasonEqualTo(String? value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'conflictReason',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  conflictReasonGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'conflictReason',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  conflictReasonLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'conflictReason',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  conflictReasonBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'conflictReason',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  conflictReasonStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'conflictReason',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  conflictReasonEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'conflictReason',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  conflictReasonContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'conflictReason',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  conflictReasonMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'conflictReason',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  conflictReasonIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'conflictReason', value: ''),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  conflictReasonIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'conflictReason', value: ''),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  createdAtEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'createdAt', value: value),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  createdAtGreaterThan(DateTime value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'createdAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  createdAtLessThan(DateTime value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'createdAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  createdAtBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'createdAt',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  entityKeyEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'entityKey',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  entityKeyGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'entityKey',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  entityKeyLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'entityKey',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  entityKeyBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'entityKey',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  entityKeyStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'entityKey',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  entityKeyEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'entityKey',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  entityKeyContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'entityKey',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  entityKeyMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'entityKey',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  entityKeyIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'entityKey', value: ''),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  entityKeyIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'entityKey', value: ''),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  idEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'id', value: value),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  idGreaterThan(Id value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'id',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  idLessThan(Id value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'id',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  idBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'id',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationIdEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'operationId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'operationId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'operationId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'operationId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationIdStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'operationId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationIdEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'operationId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'operationId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'operationId',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'operationId', value: ''),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'operationId', value: ''),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationJsonEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'operationJson',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationJsonGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'operationJson',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationJsonLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'operationJson',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationJsonBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'operationJson',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationJsonStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'operationJson',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationJsonEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'operationJson',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationJsonContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'operationJson',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationJsonMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'operationJson',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationJsonIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'operationJson', value: ''),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  operationJsonIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'operationJson', value: ''),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  ownerUidIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'ownerUid'),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  ownerUidIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'ownerUid'),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  ownerUidEqualTo(String? value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'ownerUid',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  ownerUidGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'ownerUid',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  ownerUidLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'ownerUid',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  ownerUidBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'ownerUid',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  ownerUidStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'ownerUid',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  ownerUidEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'ownerUid',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  ownerUidContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'ownerUid',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  ownerUidMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'ownerUid',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  ownerUidIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'ownerUid', value: ''),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  ownerUidIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'ownerUid', value: ''),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  stateEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'state',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  stateGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'state',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  stateLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'state',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  stateBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'state',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  stateStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'state',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  stateEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'state',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  stateContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'state',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  stateMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'state',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  stateIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'state', value: ''),
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterFilterCondition>
  stateIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'state', value: ''),
      );
    });
  }
}

extension ActivitySyncOutboxQueryObject
    on QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QFilterCondition> {}

extension ActivitySyncOutboxQueryLinks
    on QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QFilterCondition> {}

extension ActivitySyncOutboxQuerySortBy
    on QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QSortBy> {
  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByConflictReason() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'conflictReason', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByConflictReasonDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'conflictReason', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByCreatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByEntityKey() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'entityKey', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByEntityKeyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'entityKey', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByOperationId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'operationId', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByOperationIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'operationId', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByOperationJson() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'operationJson', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByOperationJsonDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'operationJson', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByOwnerUid() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'ownerUid', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByOwnerUidDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'ownerUid', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByState() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'state', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  sortByStateDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'state', Sort.desc);
    });
  }
}

extension ActivitySyncOutboxQuerySortThenBy
    on QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QSortThenBy> {
  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByConflictReason() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'conflictReason', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByConflictReasonDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'conflictReason', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByCreatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByEntityKey() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'entityKey', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByEntityKeyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'entityKey', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByOperationId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'operationId', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByOperationIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'operationId', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByOperationJson() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'operationJson', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByOperationJsonDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'operationJson', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByOwnerUid() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'ownerUid', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByOwnerUidDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'ownerUid', Sort.desc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByState() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'state', Sort.asc);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QAfterSortBy>
  thenByStateDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'state', Sort.desc);
    });
  }
}

extension ActivitySyncOutboxQueryWhereDistinct
    on QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QDistinct> {
  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QDistinct>
  distinctByConflictReason({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(
        r'conflictReason',
        caseSensitive: caseSensitive,
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QDistinct>
  distinctByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'createdAt');
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QDistinct>
  distinctByEntityKey({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'entityKey', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QDistinct>
  distinctByOperationId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'operationId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QDistinct>
  distinctByOperationJson({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(
        r'operationJson',
        caseSensitive: caseSensitive,
      );
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QDistinct>
  distinctByOwnerUid({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'ownerUid', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QDistinct>
  distinctByState({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'state', caseSensitive: caseSensitive);
    });
  }
}

extension ActivitySyncOutboxQueryProperty
    on QueryBuilder<ActivitySyncOutbox, ActivitySyncOutbox, QQueryProperty> {
  QueryBuilder<ActivitySyncOutbox, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<ActivitySyncOutbox, String?, QQueryOperations>
  conflictReasonProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'conflictReason');
    });
  }

  QueryBuilder<ActivitySyncOutbox, DateTime, QQueryOperations>
  createdAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'createdAt');
    });
  }

  QueryBuilder<ActivitySyncOutbox, String, QQueryOperations>
  entityKeyProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'entityKey');
    });
  }

  QueryBuilder<ActivitySyncOutbox, String, QQueryOperations>
  operationIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'operationId');
    });
  }

  QueryBuilder<ActivitySyncOutbox, String, QQueryOperations>
  operationJsonProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'operationJson');
    });
  }

  QueryBuilder<ActivitySyncOutbox, String?, QQueryOperations>
  ownerUidProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'ownerUid');
    });
  }

  QueryBuilder<ActivitySyncOutbox, String, QQueryOperations> stateProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'state');
    });
  }
}
