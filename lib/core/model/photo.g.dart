// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'photo.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types, experimental_member_use

extension GetPhotoCollection on Isar {
  IsarCollection<Photo> get photos => this.collection();
}

const PhotoSchema = CollectionSchema(
  name: r'Photo',
  id: 7605685642742149252,
  properties: {
    r'bytes': PropertySchema(id: 0, name: r'bytes', type: IsarType.long),
    r'createdAt': PropertySchema(
      id: 1,
      name: r'createdAt',
      type: IsarType.dateTime,
    ),
    r'entryId': PropertySchema(id: 2, name: r'entryId', type: IsarType.long),
    r'fieldNo': PropertySchema(id: 3, name: r'fieldNo', type: IsarType.long),
    r'fileName': PropertySchema(
      id: 4,
      name: r'fileName',
      type: IsarType.string,
    ),
    r'height': PropertySchema(id: 5, name: r'height', type: IsarType.long),
    r'isCompressed': PropertySchema(
      id: 6,
      name: r'isCompressed',
      type: IsarType.bool,
    ),
    r'isSample': PropertySchema(id: 7, name: r'isSample', type: IsarType.bool),
    r'originalBytes': PropertySchema(
      id: 8,
      name: r'originalBytes',
      type: IsarType.long,
    ),
    r'thumbName': PropertySchema(
      id: 9,
      name: r'thumbName',
      type: IsarType.string,
    ),
    r'trackerId': PropertySchema(
      id: 10,
      name: r'trackerId',
      type: IsarType.long,
    ),
    r'width': PropertySchema(id: 11, name: r'width', type: IsarType.long),
  },

  estimateSize: _photoEstimateSize,
  serialize: _photoSerialize,
  deserialize: _photoDeserialize,
  deserializeProp: _photoDeserializeProp,
  idName: r'id',
  indexes: {
    r'entryId': IndexSchema(
      id: 3733379884318738402,
      name: r'entryId',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'entryId',
          type: IndexType.value,
          caseSensitive: false,
        ),
      ],
    ),
    r'trackerId_fieldNo': IndexSchema(
      id: 5325611101773253190,
      name: r'trackerId_fieldNo',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'trackerId',
          type: IndexType.value,
          caseSensitive: false,
        ),
        IndexPropertySchema(
          name: r'fieldNo',
          type: IndexType.value,
          caseSensitive: false,
        ),
      ],
    ),
    r'isSample': IndexSchema(
      id: 9157464445589180340,
      name: r'isSample',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'isSample',
          type: IndexType.value,
          caseSensitive: false,
        ),
      ],
    ),
  },
  links: {},
  embeddedSchemas: {},

  getId: _photoGetId,
  getLinks: _photoGetLinks,
  attach: _photoAttach,
  version: '3.4.1',
);

int _photoEstimateSize(
  Photo object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.fileName.length * 3;
  bytesCount += 3 + object.thumbName.length * 3;
  return bytesCount;
}

void _photoSerialize(
  Photo object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeLong(offsets[0], object.bytes);
  writer.writeDateTime(offsets[1], object.createdAt);
  writer.writeLong(offsets[2], object.entryId);
  writer.writeLong(offsets[3], object.fieldNo);
  writer.writeString(offsets[4], object.fileName);
  writer.writeLong(offsets[5], object.height);
  writer.writeBool(offsets[6], object.isCompressed);
  writer.writeBool(offsets[7], object.isSample);
  writer.writeLong(offsets[8], object.originalBytes);
  writer.writeString(offsets[9], object.thumbName);
  writer.writeLong(offsets[10], object.trackerId);
  writer.writeLong(offsets[11], object.width);
}

Photo _photoDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = Photo();
  object.bytes = reader.readLong(offsets[0]);
  object.createdAt = reader.readDateTime(offsets[1]);
  object.entryId = reader.readLong(offsets[2]);
  object.fieldNo = reader.readLong(offsets[3]);
  object.fileName = reader.readString(offsets[4]);
  object.height = reader.readLong(offsets[5]);
  object.id = id;
  object.isCompressed = reader.readBool(offsets[6]);
  object.isSample = reader.readBool(offsets[7]);
  object.originalBytes = reader.readLong(offsets[8]);
  object.thumbName = reader.readString(offsets[9]);
  object.trackerId = reader.readLong(offsets[10]);
  object.width = reader.readLong(offsets[11]);
  return object;
}

P _photoDeserializeProp<P>(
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
      return (reader.readLong(offset)) as P;
    case 4:
      return (reader.readString(offset)) as P;
    case 5:
      return (reader.readLong(offset)) as P;
    case 6:
      return (reader.readBool(offset)) as P;
    case 7:
      return (reader.readBool(offset)) as P;
    case 8:
      return (reader.readLong(offset)) as P;
    case 9:
      return (reader.readString(offset)) as P;
    case 10:
      return (reader.readLong(offset)) as P;
    case 11:
      return (reader.readLong(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _photoGetId(Photo object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _photoGetLinks(Photo object) {
  return [];
}

void _photoAttach(IsarCollection<dynamic> col, Id id, Photo object) {
  object.id = id;
}

extension PhotoQueryWhereSort on QueryBuilder<Photo, Photo, QWhere> {
  QueryBuilder<Photo, Photo, QAfterWhere> anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhere> anyEntryId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        const IndexWhereClause.any(indexName: r'entryId'),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhere> anyTrackerIdFieldNo() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        const IndexWhereClause.any(indexName: r'trackerId_fieldNo'),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhere> anyIsSample() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        const IndexWhereClause.any(indexName: r'isSample'),
      );
    });
  }
}

extension PhotoQueryWhere on QueryBuilder<Photo, Photo, QWhereClause> {
  QueryBuilder<Photo, Photo, QAfterWhereClause> idEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(lower: id, upper: id));
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> idNotEqualTo(Id id) {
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

  QueryBuilder<Photo, Photo, QAfterWhereClause> idGreaterThan(
    Id id, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> idLessThan(
    Id id, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> idBetween(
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

  QueryBuilder<Photo, Photo, QAfterWhereClause> entryIdEqualTo(int entryId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'entryId', value: [entryId]),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> entryIdNotEqualTo(int entryId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'entryId',
                lower: [],
                upper: [entryId],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'entryId',
                lower: [entryId],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'entryId',
                lower: [entryId],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'entryId',
                lower: [],
                upper: [entryId],
                includeUpper: false,
              ),
            );
      }
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> entryIdGreaterThan(
    int entryId, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'entryId',
          lower: [entryId],
          includeLower: include,
          upper: [],
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> entryIdLessThan(
    int entryId, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'entryId',
          lower: [],
          upper: [entryId],
          includeUpper: include,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> entryIdBetween(
    int lowerEntryId,
    int upperEntryId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'entryId',
          lower: [lowerEntryId],
          includeLower: includeLower,
          upper: [upperEntryId],
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> trackerIdEqualToAnyFieldNo(
    int trackerId,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(
          indexName: r'trackerId_fieldNo',
          value: [trackerId],
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> trackerIdNotEqualToAnyFieldNo(
    int trackerId,
  ) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'trackerId_fieldNo',
                lower: [],
                upper: [trackerId],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'trackerId_fieldNo',
                lower: [trackerId],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'trackerId_fieldNo',
                lower: [trackerId],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'trackerId_fieldNo',
                lower: [],
                upper: [trackerId],
                includeUpper: false,
              ),
            );
      }
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> trackerIdGreaterThanAnyFieldNo(
    int trackerId, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'trackerId_fieldNo',
          lower: [trackerId],
          includeLower: include,
          upper: [],
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> trackerIdLessThanAnyFieldNo(
    int trackerId, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'trackerId_fieldNo',
          lower: [],
          upper: [trackerId],
          includeUpper: include,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> trackerIdBetweenAnyFieldNo(
    int lowerTrackerId,
    int upperTrackerId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'trackerId_fieldNo',
          lower: [lowerTrackerId],
          includeLower: includeLower,
          upper: [upperTrackerId],
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> trackerIdFieldNoEqualTo(
    int trackerId,
    int fieldNo,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(
          indexName: r'trackerId_fieldNo',
          value: [trackerId, fieldNo],
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause>
  trackerIdEqualToFieldNoNotEqualTo(int trackerId, int fieldNo) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'trackerId_fieldNo',
                lower: [trackerId],
                upper: [trackerId, fieldNo],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'trackerId_fieldNo',
                lower: [trackerId, fieldNo],
                includeLower: false,
                upper: [trackerId],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'trackerId_fieldNo',
                lower: [trackerId, fieldNo],
                includeLower: false,
                upper: [trackerId],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'trackerId_fieldNo',
                lower: [trackerId],
                upper: [trackerId, fieldNo],
                includeUpper: false,
              ),
            );
      }
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause>
  trackerIdEqualToFieldNoGreaterThan(
    int trackerId,
    int fieldNo, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'trackerId_fieldNo',
          lower: [trackerId, fieldNo],
          includeLower: include,
          upper: [trackerId],
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> trackerIdEqualToFieldNoLessThan(
    int trackerId,
    int fieldNo, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'trackerId_fieldNo',
          lower: [trackerId],
          upper: [trackerId, fieldNo],
          includeUpper: include,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> trackerIdEqualToFieldNoBetween(
    int trackerId,
    int lowerFieldNo,
    int upperFieldNo, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.between(
          indexName: r'trackerId_fieldNo',
          lower: [trackerId, lowerFieldNo],
          includeLower: includeLower,
          upper: [trackerId, upperFieldNo],
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> isSampleEqualTo(bool isSample) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'isSample', value: [isSample]),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterWhereClause> isSampleNotEqualTo(
    bool isSample,
  ) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'isSample',
                lower: [],
                upper: [isSample],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'isSample',
                lower: [isSample],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'isSample',
                lower: [isSample],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'isSample',
                lower: [],
                upper: [isSample],
                includeUpper: false,
              ),
            );
      }
    });
  }
}

extension PhotoQueryFilter on QueryBuilder<Photo, Photo, QFilterCondition> {
  QueryBuilder<Photo, Photo, QAfterFilterCondition> bytesEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'bytes', value: value),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> bytesGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'bytes',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> bytesLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'bytes',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> bytesBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'bytes',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> createdAtEqualTo(
    DateTime value,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'createdAt', value: value),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> createdAtGreaterThan(
    DateTime value, {
    bool include = false,
  }) {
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

  QueryBuilder<Photo, Photo, QAfterFilterCondition> createdAtLessThan(
    DateTime value, {
    bool include = false,
  }) {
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

  QueryBuilder<Photo, Photo, QAfterFilterCondition> createdAtBetween(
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

  QueryBuilder<Photo, Photo, QAfterFilterCondition> entryIdEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'entryId', value: value),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> entryIdGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'entryId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> entryIdLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'entryId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> entryIdBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'entryId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fieldNoEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'fieldNo', value: value),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fieldNoGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'fieldNo',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fieldNoLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'fieldNo',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fieldNoBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'fieldNo',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fileNameEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'fileName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fileNameGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'fileName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fileNameLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'fileName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fileNameBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'fileName',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fileNameStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'fileName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fileNameEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'fileName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fileNameContains(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'fileName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fileNameMatches(
    String pattern, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'fileName',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fileNameIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'fileName', value: ''),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> fileNameIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'fileName', value: ''),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> heightEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'height', value: value),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> heightGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'height',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> heightLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'height',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> heightBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'height',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> idEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'id', value: value),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> idGreaterThan(
    Id value, {
    bool include = false,
  }) {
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

  QueryBuilder<Photo, Photo, QAfterFilterCondition> idLessThan(
    Id value, {
    bool include = false,
  }) {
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

  QueryBuilder<Photo, Photo, QAfterFilterCondition> idBetween(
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

  QueryBuilder<Photo, Photo, QAfterFilterCondition> isCompressedEqualTo(
    bool value,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'isCompressed', value: value),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> isSampleEqualTo(
    bool value,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'isSample', value: value),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> originalBytesEqualTo(
    int value,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'originalBytes', value: value),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> originalBytesGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'originalBytes',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> originalBytesLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'originalBytes',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> originalBytesBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'originalBytes',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> thumbNameEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'thumbName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> thumbNameGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'thumbName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> thumbNameLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'thumbName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> thumbNameBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'thumbName',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> thumbNameStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'thumbName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> thumbNameEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'thumbName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> thumbNameContains(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'thumbName',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> thumbNameMatches(
    String pattern, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'thumbName',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> thumbNameIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'thumbName', value: ''),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> thumbNameIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'thumbName', value: ''),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> trackerIdEqualTo(
    int value,
  ) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'trackerId', value: value),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> trackerIdGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'trackerId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> trackerIdLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'trackerId',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> trackerIdBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'trackerId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> widthEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'width', value: value),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> widthGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'width',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> widthLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'width',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<Photo, Photo, QAfterFilterCondition> widthBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'width',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }
}

extension PhotoQueryObject on QueryBuilder<Photo, Photo, QFilterCondition> {}

extension PhotoQueryLinks on QueryBuilder<Photo, Photo, QFilterCondition> {}

extension PhotoQuerySortBy on QueryBuilder<Photo, Photo, QSortBy> {
  QueryBuilder<Photo, Photo, QAfterSortBy> sortByBytes() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'bytes', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByBytesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'bytes', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByCreatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByEntryId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'entryId', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByEntryIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'entryId', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByFieldNo() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fieldNo', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByFieldNoDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fieldNo', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByFileName() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fileName', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByFileNameDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fileName', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByHeight() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'height', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByHeightDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'height', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByIsCompressed() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isCompressed', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByIsCompressedDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isCompressed', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByIsSample() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isSample', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByIsSampleDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isSample', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByOriginalBytes() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'originalBytes', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByOriginalBytesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'originalBytes', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByThumbName() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'thumbName', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByThumbNameDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'thumbName', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByTrackerId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'trackerId', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByTrackerIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'trackerId', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByWidth() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'width', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> sortByWidthDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'width', Sort.desc);
    });
  }
}

extension PhotoQuerySortThenBy on QueryBuilder<Photo, Photo, QSortThenBy> {
  QueryBuilder<Photo, Photo, QAfterSortBy> thenByBytes() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'bytes', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByBytesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'bytes', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByCreatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByEntryId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'entryId', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByEntryIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'entryId', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByFieldNo() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fieldNo', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByFieldNoDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fieldNo', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByFileName() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fileName', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByFileNameDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fileName', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByHeight() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'height', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByHeightDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'height', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByIsCompressed() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isCompressed', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByIsCompressedDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isCompressed', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByIsSample() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isSample', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByIsSampleDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isSample', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByOriginalBytes() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'originalBytes', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByOriginalBytesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'originalBytes', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByThumbName() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'thumbName', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByThumbNameDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'thumbName', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByTrackerId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'trackerId', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByTrackerIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'trackerId', Sort.desc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByWidth() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'width', Sort.asc);
    });
  }

  QueryBuilder<Photo, Photo, QAfterSortBy> thenByWidthDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'width', Sort.desc);
    });
  }
}

extension PhotoQueryWhereDistinct on QueryBuilder<Photo, Photo, QDistinct> {
  QueryBuilder<Photo, Photo, QDistinct> distinctByBytes() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'bytes');
    });
  }

  QueryBuilder<Photo, Photo, QDistinct> distinctByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'createdAt');
    });
  }

  QueryBuilder<Photo, Photo, QDistinct> distinctByEntryId() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'entryId');
    });
  }

  QueryBuilder<Photo, Photo, QDistinct> distinctByFieldNo() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'fieldNo');
    });
  }

  QueryBuilder<Photo, Photo, QDistinct> distinctByFileName({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'fileName', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<Photo, Photo, QDistinct> distinctByHeight() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'height');
    });
  }

  QueryBuilder<Photo, Photo, QDistinct> distinctByIsCompressed() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'isCompressed');
    });
  }

  QueryBuilder<Photo, Photo, QDistinct> distinctByIsSample() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'isSample');
    });
  }

  QueryBuilder<Photo, Photo, QDistinct> distinctByOriginalBytes() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'originalBytes');
    });
  }

  QueryBuilder<Photo, Photo, QDistinct> distinctByThumbName({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'thumbName', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<Photo, Photo, QDistinct> distinctByTrackerId() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'trackerId');
    });
  }

  QueryBuilder<Photo, Photo, QDistinct> distinctByWidth() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'width');
    });
  }
}

extension PhotoQueryProperty on QueryBuilder<Photo, Photo, QQueryProperty> {
  QueryBuilder<Photo, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<Photo, int, QQueryOperations> bytesProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'bytes');
    });
  }

  QueryBuilder<Photo, DateTime, QQueryOperations> createdAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'createdAt');
    });
  }

  QueryBuilder<Photo, int, QQueryOperations> entryIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'entryId');
    });
  }

  QueryBuilder<Photo, int, QQueryOperations> fieldNoProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'fieldNo');
    });
  }

  QueryBuilder<Photo, String, QQueryOperations> fileNameProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'fileName');
    });
  }

  QueryBuilder<Photo, int, QQueryOperations> heightProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'height');
    });
  }

  QueryBuilder<Photo, bool, QQueryOperations> isCompressedProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'isCompressed');
    });
  }

  QueryBuilder<Photo, bool, QQueryOperations> isSampleProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'isSample');
    });
  }

  QueryBuilder<Photo, int, QQueryOperations> originalBytesProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'originalBytes');
    });
  }

  QueryBuilder<Photo, String, QQueryOperations> thumbNameProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'thumbName');
    });
  }

  QueryBuilder<Photo, int, QQueryOperations> trackerIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'trackerId');
    });
  }

  QueryBuilder<Photo, int, QQueryOperations> widthProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'width');
    });
  }
}
