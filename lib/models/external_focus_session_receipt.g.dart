// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'external_focus_session_receipt.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types, experimental_member_use

extension GetExternalFocusSessionReceiptCollection on Isar {
  IsarCollection<ExternalFocusSessionReceipt>
  get externalFocusSessionReceipts => this.collection();
}

const ExternalFocusSessionReceiptSchema = CollectionSchema(
  name: r'ExternalFocusSessionReceipt',
  id: -5516563548552277378,
  properties: {
    r'durationSeconds': PropertySchema(
      id: 0,
      name: r'durationSeconds',
      type: IsarType.long,
    ),
    r'endedAt': PropertySchema(
      id: 1,
      name: r'endedAt',
      type: IsarType.dateTime,
    ),
    r'habitId': PropertySchema(id: 2, name: r'habitId', type: IsarType.long),
    r'sessionId': PropertySchema(
      id: 3,
      name: r'sessionId',
      type: IsarType.string,
    ),
    r'startedAt': PropertySchema(
      id: 4,
      name: r'startedAt',
      type: IsarType.dateTime,
    ),
    r'status': PropertySchema(id: 5, name: r'status', type: IsarType.string),
  },

  estimateSize: _externalFocusSessionReceiptEstimateSize,
  serialize: _externalFocusSessionReceiptSerialize,
  deserialize: _externalFocusSessionReceiptDeserialize,
  deserializeProp: _externalFocusSessionReceiptDeserializeProp,
  idName: r'id',
  indexes: {
    r'sessionId': IndexSchema(
      id: 6949518585047923839,
      name: r'sessionId',
      unique: true,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'sessionId',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
  },
  links: {},
  embeddedSchemas: {},

  getId: _externalFocusSessionReceiptGetId,
  getLinks: _externalFocusSessionReceiptGetLinks,
  attach: _externalFocusSessionReceiptAttach,
  version: '3.4.1',
);

int _externalFocusSessionReceiptEstimateSize(
  ExternalFocusSessionReceipt object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.sessionId.length * 3;
  bytesCount += 3 + object.status.length * 3;
  return bytesCount;
}

void _externalFocusSessionReceiptSerialize(
  ExternalFocusSessionReceipt object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeLong(offsets[0], object.durationSeconds);
  writer.writeDateTime(offsets[1], object.endedAt);
  writer.writeLong(offsets[2], object.habitId);
  writer.writeString(offsets[3], object.sessionId);
  writer.writeDateTime(offsets[4], object.startedAt);
  writer.writeString(offsets[5], object.status);
}

ExternalFocusSessionReceipt _externalFocusSessionReceiptDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = ExternalFocusSessionReceipt();
  object.durationSeconds = reader.readLong(offsets[0]);
  object.endedAt = reader.readDateTime(offsets[1]);
  object.habitId = reader.readLong(offsets[2]);
  object.id = id;
  object.sessionId = reader.readString(offsets[3]);
  object.startedAt = reader.readDateTime(offsets[4]);
  object.status = reader.readString(offsets[5]);
  return object;
}

P _externalFocusSessionReceiptDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readLong(offset)) as P;
    case 1:
      return (reader.readDateTime(offset)) as P;
    case 2:
      return (reader.readLong(offset)) as P;
    case 3:
      return (reader.readString(offset)) as P;
    case 4:
      return (reader.readDateTime(offset)) as P;
    case 5:
      return (reader.readString(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _externalFocusSessionReceiptGetId(ExternalFocusSessionReceipt object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _externalFocusSessionReceiptGetLinks(
  ExternalFocusSessionReceipt object,
) {
  return [];
}

void _externalFocusSessionReceiptAttach(
  IsarCollection<dynamic> col,
  Id id,
  ExternalFocusSessionReceipt object,
) {
  object.id = id;
}

extension ExternalFocusSessionReceiptByIndex
    on IsarCollection<ExternalFocusSessionReceipt> {
  Future<ExternalFocusSessionReceipt?> getBySessionId(String sessionId) {
    return getByIndex(r'sessionId', [sessionId]);
  }

  ExternalFocusSessionReceipt? getBySessionIdSync(String sessionId) {
    return getByIndexSync(r'sessionId', [sessionId]);
  }

  Future<bool> deleteBySessionId(String sessionId) {
    return deleteByIndex(r'sessionId', [sessionId]);
  }

  bool deleteBySessionIdSync(String sessionId) {
    return deleteByIndexSync(r'sessionId', [sessionId]);
  }

  Future<List<ExternalFocusSessionReceipt?>> getAllBySessionId(
    List<String> sessionIdValues,
  ) {
    final values = sessionIdValues.map((e) => [e]).toList();
    return getAllByIndex(r'sessionId', values);
  }

  List<ExternalFocusSessionReceipt?> getAllBySessionIdSync(
    List<String> sessionIdValues,
  ) {
    final values = sessionIdValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'sessionId', values);
  }

  Future<int> deleteAllBySessionId(List<String> sessionIdValues) {
    final values = sessionIdValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'sessionId', values);
  }

  int deleteAllBySessionIdSync(List<String> sessionIdValues) {
    final values = sessionIdValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'sessionId', values);
  }

  Future<Id> putBySessionId(ExternalFocusSessionReceipt object) {
    return putByIndex(r'sessionId', object);
  }

  Id putBySessionIdSync(
    ExternalFocusSessionReceipt object, {
    bool saveLinks = true,
  }) {
    return putByIndexSync(r'sessionId', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllBySessionId(
    List<ExternalFocusSessionReceipt> objects,
  ) {
    return putAllByIndex(r'sessionId', objects);
  }

  List<Id> putAllBySessionIdSync(
    List<ExternalFocusSessionReceipt> objects, {
    bool saveLinks = true,
  }) {
    return putAllByIndexSync(r'sessionId', objects, saveLinks: saveLinks);
  }
}

extension ExternalFocusSessionReceiptQueryWhereSort
    on
        QueryBuilder<
          ExternalFocusSessionReceipt,
          ExternalFocusSessionReceipt,
          QWhere
        > {
  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterWhere
  >
  anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension ExternalFocusSessionReceiptQueryWhere
    on
        QueryBuilder<
          ExternalFocusSessionReceipt,
          ExternalFocusSessionReceipt,
          QWhereClause
        > {
  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterWhereClause
  >
  idEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(lower: id, upper: id));
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterWhereClause
  >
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

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterWhereClause
  >
  idGreaterThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterWhereClause
  >
  idLessThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterWhereClause
  >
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

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterWhereClause
  >
  sessionIdEqualTo(String sessionId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'sessionId', value: [sessionId]),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterWhereClause
  >
  sessionIdNotEqualTo(String sessionId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'sessionId',
                lower: [],
                upper: [sessionId],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'sessionId',
                lower: [sessionId],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'sessionId',
                lower: [sessionId],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'sessionId',
                lower: [],
                upper: [sessionId],
                includeUpper: false,
              ),
            );
      }
    });
  }
}

extension ExternalFocusSessionReceiptQueryFilter
    on
        QueryBuilder<
          ExternalFocusSessionReceipt,
          ExternalFocusSessionReceipt,
          QFilterCondition
        > {
  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  durationSecondsEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'durationSeconds', value: value),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  durationSecondsGreaterThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'durationSeconds',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  durationSecondsLessThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'durationSeconds',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  durationSecondsBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'durationSeconds',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  endedAtEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'endedAt', value: value),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  endedAtGreaterThan(DateTime value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'endedAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  endedAtLessThan(DateTime value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'endedAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  endedAtBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'endedAt',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  habitIdEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'habitId', value: value),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  habitIdGreaterThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'habitId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  habitIdLessThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'habitId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  habitIdBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'habitId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  idEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'id', value: value),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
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

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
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

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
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

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  sessionIdEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'sessionId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  sessionIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'sessionId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  sessionIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'sessionId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  sessionIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'sessionId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  sessionIdStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'sessionId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  sessionIdEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'sessionId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  sessionIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'sessionId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  sessionIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'sessionId',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  sessionIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'sessionId', value: ''),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  sessionIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'sessionId', value: ''),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  startedAtEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'startedAt', value: value),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  startedAtGreaterThan(DateTime value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'startedAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  startedAtLessThan(DateTime value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'startedAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  startedAtBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'startedAt',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  statusEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'status',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  statusGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'status',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  statusLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'status',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  statusBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'status',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  statusStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'status',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  statusEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'status',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  statusContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'status',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  statusMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'status',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  statusIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'status', value: ''),
      );
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterFilterCondition
  >
  statusIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'status', value: ''),
      );
    });
  }
}

extension ExternalFocusSessionReceiptQueryObject
    on
        QueryBuilder<
          ExternalFocusSessionReceipt,
          ExternalFocusSessionReceipt,
          QFilterCondition
        > {}

extension ExternalFocusSessionReceiptQueryLinks
    on
        QueryBuilder<
          ExternalFocusSessionReceipt,
          ExternalFocusSessionReceipt,
          QFilterCondition
        > {}

extension ExternalFocusSessionReceiptQuerySortBy
    on
        QueryBuilder<
          ExternalFocusSessionReceipt,
          ExternalFocusSessionReceipt,
          QSortBy
        > {
  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  sortByDurationSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'durationSeconds', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  sortByDurationSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'durationSeconds', Sort.desc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  sortByEndedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'endedAt', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  sortByEndedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'endedAt', Sort.desc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  sortByHabitId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'habitId', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  sortByHabitIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'habitId', Sort.desc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  sortBySessionId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sessionId', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  sortBySessionIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sessionId', Sort.desc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  sortByStartedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedAt', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  sortByStartedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedAt', Sort.desc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  sortByStatus() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'status', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  sortByStatusDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'status', Sort.desc);
    });
  }
}

extension ExternalFocusSessionReceiptQuerySortThenBy
    on
        QueryBuilder<
          ExternalFocusSessionReceipt,
          ExternalFocusSessionReceipt,
          QSortThenBy
        > {
  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenByDurationSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'durationSeconds', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenByDurationSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'durationSeconds', Sort.desc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenByEndedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'endedAt', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenByEndedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'endedAt', Sort.desc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenByHabitId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'habitId', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenByHabitIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'habitId', Sort.desc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenBySessionId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sessionId', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenBySessionIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sessionId', Sort.desc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenByStartedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedAt', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenByStartedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedAt', Sort.desc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenByStatus() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'status', Sort.asc);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QAfterSortBy
  >
  thenByStatusDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'status', Sort.desc);
    });
  }
}

extension ExternalFocusSessionReceiptQueryWhereDistinct
    on
        QueryBuilder<
          ExternalFocusSessionReceipt,
          ExternalFocusSessionReceipt,
          QDistinct
        > {
  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QDistinct
  >
  distinctByDurationSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'durationSeconds');
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QDistinct
  >
  distinctByEndedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'endedAt');
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QDistinct
  >
  distinctByHabitId() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'habitId');
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QDistinct
  >
  distinctBySessionId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'sessionId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QDistinct
  >
  distinctByStartedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'startedAt');
    });
  }

  QueryBuilder<
    ExternalFocusSessionReceipt,
    ExternalFocusSessionReceipt,
    QDistinct
  >
  distinctByStatus({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'status', caseSensitive: caseSensitive);
    });
  }
}

extension ExternalFocusSessionReceiptQueryProperty
    on
        QueryBuilder<
          ExternalFocusSessionReceipt,
          ExternalFocusSessionReceipt,
          QQueryProperty
        > {
  QueryBuilder<ExternalFocusSessionReceipt, int, QQueryOperations>
  idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<ExternalFocusSessionReceipt, int, QQueryOperations>
  durationSecondsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'durationSeconds');
    });
  }

  QueryBuilder<ExternalFocusSessionReceipt, DateTime, QQueryOperations>
  endedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'endedAt');
    });
  }

  QueryBuilder<ExternalFocusSessionReceipt, int, QQueryOperations>
  habitIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'habitId');
    });
  }

  QueryBuilder<ExternalFocusSessionReceipt, String, QQueryOperations>
  sessionIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'sessionId');
    });
  }

  QueryBuilder<ExternalFocusSessionReceipt, DateTime, QQueryOperations>
  startedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'startedAt');
    });
  }

  QueryBuilder<ExternalFocusSessionReceipt, String, QQueryOperations>
  statusProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'status');
    });
  }
}
