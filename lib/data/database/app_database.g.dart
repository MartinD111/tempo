// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $SectionRecordsTable extends SectionRecords
    with TableInfo<$SectionRecordsTable, SectionRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SectionRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _sectionIdMeta = const VerificationMeta(
    'sectionId',
  );
  @override
  late final GeneratedColumn<String> sectionId = GeneratedColumn<String>(
    'section_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _highwayMeta = const VerificationMeta(
    'highway',
  );
  @override
  late final GeneratedColumn<String> highway = GeneratedColumn<String>(
    'highway',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sectionNameMeta = const VerificationMeta(
    'sectionName',
  );
  @override
  late final GeneratedColumn<String> sectionName = GeneratedColumn<String>(
    'section_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _directionMeta = const VerificationMeta(
    'direction',
  );
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
    'direction',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _averageSpeedKmhMeta = const VerificationMeta(
    'averageSpeedKmh',
  );
  @override
  late final GeneratedColumn<double> averageSpeedKmh = GeneratedColumn<double>(
    'average_speed_kmh',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _speedLimitKmhMeta = const VerificationMeta(
    'speedLimitKmh',
  );
  @override
  late final GeneratedColumn<int> speedLimitKmh = GeneratedColumn<int>(
    'speed_limit_kmh',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lengthMetersMeta = const VerificationMeta(
    'lengthMeters',
  );
  @override
  late final GeneratedColumn<int> lengthMeters = GeneratedColumn<int>(
    'length_meters',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationSecondsMeta = const VerificationMeta(
    'durationSeconds',
  );
  @override
  late final GeneratedColumn<int> durationSeconds = GeneratedColumn<int>(
    'duration_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sectionId,
    highway,
    sectionName,
    direction,
    averageSpeedKmh,
    speedLimitKmh,
    lengthMeters,
    durationSeconds,
    completedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'section_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<SectionRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('section_id')) {
      context.handle(
        _sectionIdMeta,
        sectionId.isAcceptableOrUnknown(data['section_id']!, _sectionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sectionIdMeta);
    }
    if (data.containsKey('highway')) {
      context.handle(
        _highwayMeta,
        highway.isAcceptableOrUnknown(data['highway']!, _highwayMeta),
      );
    } else if (isInserting) {
      context.missing(_highwayMeta);
    }
    if (data.containsKey('section_name')) {
      context.handle(
        _sectionNameMeta,
        sectionName.isAcceptableOrUnknown(
          data['section_name']!,
          _sectionNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sectionNameMeta);
    }
    if (data.containsKey('direction')) {
      context.handle(
        _directionMeta,
        direction.isAcceptableOrUnknown(data['direction']!, _directionMeta),
      );
    } else if (isInserting) {
      context.missing(_directionMeta);
    }
    if (data.containsKey('average_speed_kmh')) {
      context.handle(
        _averageSpeedKmhMeta,
        averageSpeedKmh.isAcceptableOrUnknown(
          data['average_speed_kmh']!,
          _averageSpeedKmhMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_averageSpeedKmhMeta);
    }
    if (data.containsKey('speed_limit_kmh')) {
      context.handle(
        _speedLimitKmhMeta,
        speedLimitKmh.isAcceptableOrUnknown(
          data['speed_limit_kmh']!,
          _speedLimitKmhMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_speedLimitKmhMeta);
    }
    if (data.containsKey('length_meters')) {
      context.handle(
        _lengthMetersMeta,
        lengthMeters.isAcceptableOrUnknown(
          data['length_meters']!,
          _lengthMetersMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lengthMetersMeta);
    }
    if (data.containsKey('duration_seconds')) {
      context.handle(
        _durationSecondsMeta,
        durationSeconds.isAcceptableOrUnknown(
          data['duration_seconds']!,
          _durationSecondsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_durationSecondsMeta);
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_completedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SectionRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SectionRecord(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}section_id'],
      )!,
      highway: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}highway'],
      )!,
      sectionName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}section_name'],
      )!,
      direction: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}direction'],
      )!,
      averageSpeedKmh: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}average_speed_kmh'],
      )!,
      speedLimitKmh: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}speed_limit_kmh'],
      )!,
      lengthMeters: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}length_meters'],
      )!,
      durationSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_seconds'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      )!,
    );
  }

  @override
  $SectionRecordsTable createAlias(String alias) {
    return $SectionRecordsTable(attachedDatabase, alias);
  }
}

class SectionRecord extends DataClass implements Insertable<SectionRecord> {
  final int id;
  final String sectionId;
  final String highway;
  final String sectionName;
  final String direction;
  final double averageSpeedKmh;
  final int speedLimitKmh;
  final int lengthMeters;
  final int durationSeconds;
  final DateTime completedAt;
  const SectionRecord({
    required this.id,
    required this.sectionId,
    required this.highway,
    required this.sectionName,
    required this.direction,
    required this.averageSpeedKmh,
    required this.speedLimitKmh,
    required this.lengthMeters,
    required this.durationSeconds,
    required this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['section_id'] = Variable<String>(sectionId);
    map['highway'] = Variable<String>(highway);
    map['section_name'] = Variable<String>(sectionName);
    map['direction'] = Variable<String>(direction);
    map['average_speed_kmh'] = Variable<double>(averageSpeedKmh);
    map['speed_limit_kmh'] = Variable<int>(speedLimitKmh);
    map['length_meters'] = Variable<int>(lengthMeters);
    map['duration_seconds'] = Variable<int>(durationSeconds);
    map['completed_at'] = Variable<DateTime>(completedAt);
    return map;
  }

  SectionRecordsCompanion toCompanion(bool nullToAbsent) {
    return SectionRecordsCompanion(
      id: Value(id),
      sectionId: Value(sectionId),
      highway: Value(highway),
      sectionName: Value(sectionName),
      direction: Value(direction),
      averageSpeedKmh: Value(averageSpeedKmh),
      speedLimitKmh: Value(speedLimitKmh),
      lengthMeters: Value(lengthMeters),
      durationSeconds: Value(durationSeconds),
      completedAt: Value(completedAt),
    );
  }

  factory SectionRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SectionRecord(
      id: serializer.fromJson<int>(json['id']),
      sectionId: serializer.fromJson<String>(json['sectionId']),
      highway: serializer.fromJson<String>(json['highway']),
      sectionName: serializer.fromJson<String>(json['sectionName']),
      direction: serializer.fromJson<String>(json['direction']),
      averageSpeedKmh: serializer.fromJson<double>(json['averageSpeedKmh']),
      speedLimitKmh: serializer.fromJson<int>(json['speedLimitKmh']),
      lengthMeters: serializer.fromJson<int>(json['lengthMeters']),
      durationSeconds: serializer.fromJson<int>(json['durationSeconds']),
      completedAt: serializer.fromJson<DateTime>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sectionId': serializer.toJson<String>(sectionId),
      'highway': serializer.toJson<String>(highway),
      'sectionName': serializer.toJson<String>(sectionName),
      'direction': serializer.toJson<String>(direction),
      'averageSpeedKmh': serializer.toJson<double>(averageSpeedKmh),
      'speedLimitKmh': serializer.toJson<int>(speedLimitKmh),
      'lengthMeters': serializer.toJson<int>(lengthMeters),
      'durationSeconds': serializer.toJson<int>(durationSeconds),
      'completedAt': serializer.toJson<DateTime>(completedAt),
    };
  }

  SectionRecord copyWith({
    int? id,
    String? sectionId,
    String? highway,
    String? sectionName,
    String? direction,
    double? averageSpeedKmh,
    int? speedLimitKmh,
    int? lengthMeters,
    int? durationSeconds,
    DateTime? completedAt,
  }) => SectionRecord(
    id: id ?? this.id,
    sectionId: sectionId ?? this.sectionId,
    highway: highway ?? this.highway,
    sectionName: sectionName ?? this.sectionName,
    direction: direction ?? this.direction,
    averageSpeedKmh: averageSpeedKmh ?? this.averageSpeedKmh,
    speedLimitKmh: speedLimitKmh ?? this.speedLimitKmh,
    lengthMeters: lengthMeters ?? this.lengthMeters,
    durationSeconds: durationSeconds ?? this.durationSeconds,
    completedAt: completedAt ?? this.completedAt,
  );
  SectionRecord copyWithCompanion(SectionRecordsCompanion data) {
    return SectionRecord(
      id: data.id.present ? data.id.value : this.id,
      sectionId: data.sectionId.present ? data.sectionId.value : this.sectionId,
      highway: data.highway.present ? data.highway.value : this.highway,
      sectionName: data.sectionName.present
          ? data.sectionName.value
          : this.sectionName,
      direction: data.direction.present ? data.direction.value : this.direction,
      averageSpeedKmh: data.averageSpeedKmh.present
          ? data.averageSpeedKmh.value
          : this.averageSpeedKmh,
      speedLimitKmh: data.speedLimitKmh.present
          ? data.speedLimitKmh.value
          : this.speedLimitKmh,
      lengthMeters: data.lengthMeters.present
          ? data.lengthMeters.value
          : this.lengthMeters,
      durationSeconds: data.durationSeconds.present
          ? data.durationSeconds.value
          : this.durationSeconds,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SectionRecord(')
          ..write('id: $id, ')
          ..write('sectionId: $sectionId, ')
          ..write('highway: $highway, ')
          ..write('sectionName: $sectionName, ')
          ..write('direction: $direction, ')
          ..write('averageSpeedKmh: $averageSpeedKmh, ')
          ..write('speedLimitKmh: $speedLimitKmh, ')
          ..write('lengthMeters: $lengthMeters, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sectionId,
    highway,
    sectionName,
    direction,
    averageSpeedKmh,
    speedLimitKmh,
    lengthMeters,
    durationSeconds,
    completedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SectionRecord &&
          other.id == this.id &&
          other.sectionId == this.sectionId &&
          other.highway == this.highway &&
          other.sectionName == this.sectionName &&
          other.direction == this.direction &&
          other.averageSpeedKmh == this.averageSpeedKmh &&
          other.speedLimitKmh == this.speedLimitKmh &&
          other.lengthMeters == this.lengthMeters &&
          other.durationSeconds == this.durationSeconds &&
          other.completedAt == this.completedAt);
}

class SectionRecordsCompanion extends UpdateCompanion<SectionRecord> {
  final Value<int> id;
  final Value<String> sectionId;
  final Value<String> highway;
  final Value<String> sectionName;
  final Value<String> direction;
  final Value<double> averageSpeedKmh;
  final Value<int> speedLimitKmh;
  final Value<int> lengthMeters;
  final Value<int> durationSeconds;
  final Value<DateTime> completedAt;
  const SectionRecordsCompanion({
    this.id = const Value.absent(),
    this.sectionId = const Value.absent(),
    this.highway = const Value.absent(),
    this.sectionName = const Value.absent(),
    this.direction = const Value.absent(),
    this.averageSpeedKmh = const Value.absent(),
    this.speedLimitKmh = const Value.absent(),
    this.lengthMeters = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.completedAt = const Value.absent(),
  });
  SectionRecordsCompanion.insert({
    this.id = const Value.absent(),
    required String sectionId,
    required String highway,
    required String sectionName,
    required String direction,
    required double averageSpeedKmh,
    required int speedLimitKmh,
    required int lengthMeters,
    required int durationSeconds,
    required DateTime completedAt,
  }) : sectionId = Value(sectionId),
       highway = Value(highway),
       sectionName = Value(sectionName),
       direction = Value(direction),
       averageSpeedKmh = Value(averageSpeedKmh),
       speedLimitKmh = Value(speedLimitKmh),
       lengthMeters = Value(lengthMeters),
       durationSeconds = Value(durationSeconds),
       completedAt = Value(completedAt);
  static Insertable<SectionRecord> custom({
    Expression<int>? id,
    Expression<String>? sectionId,
    Expression<String>? highway,
    Expression<String>? sectionName,
    Expression<String>? direction,
    Expression<double>? averageSpeedKmh,
    Expression<int>? speedLimitKmh,
    Expression<int>? lengthMeters,
    Expression<int>? durationSeconds,
    Expression<DateTime>? completedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sectionId != null) 'section_id': sectionId,
      if (highway != null) 'highway': highway,
      if (sectionName != null) 'section_name': sectionName,
      if (direction != null) 'direction': direction,
      if (averageSpeedKmh != null) 'average_speed_kmh': averageSpeedKmh,
      if (speedLimitKmh != null) 'speed_limit_kmh': speedLimitKmh,
      if (lengthMeters != null) 'length_meters': lengthMeters,
      if (durationSeconds != null) 'duration_seconds': durationSeconds,
      if (completedAt != null) 'completed_at': completedAt,
    });
  }

  SectionRecordsCompanion copyWith({
    Value<int>? id,
    Value<String>? sectionId,
    Value<String>? highway,
    Value<String>? sectionName,
    Value<String>? direction,
    Value<double>? averageSpeedKmh,
    Value<int>? speedLimitKmh,
    Value<int>? lengthMeters,
    Value<int>? durationSeconds,
    Value<DateTime>? completedAt,
  }) {
    return SectionRecordsCompanion(
      id: id ?? this.id,
      sectionId: sectionId ?? this.sectionId,
      highway: highway ?? this.highway,
      sectionName: sectionName ?? this.sectionName,
      direction: direction ?? this.direction,
      averageSpeedKmh: averageSpeedKmh ?? this.averageSpeedKmh,
      speedLimitKmh: speedLimitKmh ?? this.speedLimitKmh,
      lengthMeters: lengthMeters ?? this.lengthMeters,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sectionId.present) {
      map['section_id'] = Variable<String>(sectionId.value);
    }
    if (highway.present) {
      map['highway'] = Variable<String>(highway.value);
    }
    if (sectionName.present) {
      map['section_name'] = Variable<String>(sectionName.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (averageSpeedKmh.present) {
      map['average_speed_kmh'] = Variable<double>(averageSpeedKmh.value);
    }
    if (speedLimitKmh.present) {
      map['speed_limit_kmh'] = Variable<int>(speedLimitKmh.value);
    }
    if (lengthMeters.present) {
      map['length_meters'] = Variable<int>(lengthMeters.value);
    }
    if (durationSeconds.present) {
      map['duration_seconds'] = Variable<int>(durationSeconds.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SectionRecordsCompanion(')
          ..write('id: $id, ')
          ..write('sectionId: $sectionId, ')
          ..write('highway: $highway, ')
          ..write('sectionName: $sectionName, ')
          ..write('direction: $direction, ')
          ..write('averageSpeedKmh: $averageSpeedKmh, ')
          ..write('speedLimitKmh: $speedLimitKmh, ')
          ..write('lengthMeters: $lengthMeters, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $SectionRecordsTable sectionRecords = $SectionRecordsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [sectionRecords];
}

typedef $$SectionRecordsTableCreateCompanionBuilder =
    SectionRecordsCompanion Function({
      Value<int> id,
      required String sectionId,
      required String highway,
      required String sectionName,
      required String direction,
      required double averageSpeedKmh,
      required int speedLimitKmh,
      required int lengthMeters,
      required int durationSeconds,
      required DateTime completedAt,
    });
typedef $$SectionRecordsTableUpdateCompanionBuilder =
    SectionRecordsCompanion Function({
      Value<int> id,
      Value<String> sectionId,
      Value<String> highway,
      Value<String> sectionName,
      Value<String> direction,
      Value<double> averageSpeedKmh,
      Value<int> speedLimitKmh,
      Value<int> lengthMeters,
      Value<int> durationSeconds,
      Value<DateTime> completedAt,
    });

class $$SectionRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $SectionRecordsTable> {
  $$SectionRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sectionId => $composableBuilder(
    column: $table.sectionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get highway => $composableBuilder(
    column: $table.highway,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sectionName => $composableBuilder(
    column: $table.sectionName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get averageSpeedKmh => $composableBuilder(
    column: $table.averageSpeedKmh,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get speedLimitKmh => $composableBuilder(
    column: $table.speedLimitKmh,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lengthMeters => $composableBuilder(
    column: $table.lengthMeters,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SectionRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $SectionRecordsTable> {
  $$SectionRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sectionId => $composableBuilder(
    column: $table.sectionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get highway => $composableBuilder(
    column: $table.highway,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sectionName => $composableBuilder(
    column: $table.sectionName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get averageSpeedKmh => $composableBuilder(
    column: $table.averageSpeedKmh,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get speedLimitKmh => $composableBuilder(
    column: $table.speedLimitKmh,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lengthMeters => $composableBuilder(
    column: $table.lengthMeters,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SectionRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SectionRecordsTable> {
  $$SectionRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sectionId =>
      $composableBuilder(column: $table.sectionId, builder: (column) => column);

  GeneratedColumn<String> get highway =>
      $composableBuilder(column: $table.highway, builder: (column) => column);

  GeneratedColumn<String> get sectionName => $composableBuilder(
    column: $table.sectionName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<double> get averageSpeedKmh => $composableBuilder(
    column: $table.averageSpeedKmh,
    builder: (column) => column,
  );

  GeneratedColumn<int> get speedLimitKmh => $composableBuilder(
    column: $table.speedLimitKmh,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lengthMeters => $composableBuilder(
    column: $table.lengthMeters,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );
}

class $$SectionRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SectionRecordsTable,
          SectionRecord,
          $$SectionRecordsTableFilterComposer,
          $$SectionRecordsTableOrderingComposer,
          $$SectionRecordsTableAnnotationComposer,
          $$SectionRecordsTableCreateCompanionBuilder,
          $$SectionRecordsTableUpdateCompanionBuilder,
          (
            SectionRecord,
            BaseReferences<_$AppDatabase, $SectionRecordsTable, SectionRecord>,
          ),
          SectionRecord,
          PrefetchHooks Function()
        > {
  $$SectionRecordsTableTableManager(
    _$AppDatabase db,
    $SectionRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SectionRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SectionRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SectionRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> sectionId = const Value.absent(),
                Value<String> highway = const Value.absent(),
                Value<String> sectionName = const Value.absent(),
                Value<String> direction = const Value.absent(),
                Value<double> averageSpeedKmh = const Value.absent(),
                Value<int> speedLimitKmh = const Value.absent(),
                Value<int> lengthMeters = const Value.absent(),
                Value<int> durationSeconds = const Value.absent(),
                Value<DateTime> completedAt = const Value.absent(),
              }) => SectionRecordsCompanion(
                id: id,
                sectionId: sectionId,
                highway: highway,
                sectionName: sectionName,
                direction: direction,
                averageSpeedKmh: averageSpeedKmh,
                speedLimitKmh: speedLimitKmh,
                lengthMeters: lengthMeters,
                durationSeconds: durationSeconds,
                completedAt: completedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String sectionId,
                required String highway,
                required String sectionName,
                required String direction,
                required double averageSpeedKmh,
                required int speedLimitKmh,
                required int lengthMeters,
                required int durationSeconds,
                required DateTime completedAt,
              }) => SectionRecordsCompanion.insert(
                id: id,
                sectionId: sectionId,
                highway: highway,
                sectionName: sectionName,
                direction: direction,
                averageSpeedKmh: averageSpeedKmh,
                speedLimitKmh: speedLimitKmh,
                lengthMeters: lengthMeters,
                durationSeconds: durationSeconds,
                completedAt: completedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SectionRecordsTable, SectionRecord>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SectionRecordsTable,
                    SectionRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SectionRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SectionRecordsTable,
      SectionRecord,
      $$SectionRecordsTableFilterComposer,
      $$SectionRecordsTableOrderingComposer,
      $$SectionRecordsTableAnnotationComposer,
      $$SectionRecordsTableCreateCompanionBuilder,
      $$SectionRecordsTableUpdateCompanionBuilder,
      (
        SectionRecord,
        BaseReferences<_$AppDatabase, $SectionRecordsTable, SectionRecord>,
      ),
      SectionRecord,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$SectionRecordsTableTableManager get sectionRecords =>
      $$SectionRecordsTableTableManager(_db, _db.sectionRecords);
}
