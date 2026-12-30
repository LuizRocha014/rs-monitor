// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $VehiclesTable extends Vehicles with TableInfo<$VehiclesTable, Vehicle> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VehiclesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _redlineRpmMeta = const VerificationMeta(
    'redlineRpm',
  );
  @override
  late final GeneratedColumn<int> redlineRpm = GeneratedColumn<int>(
    'redline_rpm',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(6500),
  );
  static const VerificationMeta _shiftStartRpmMeta = const VerificationMeta(
    'shiftStartRpm',
  );
  @override
  late final GeneratedColumn<int> shiftStartRpm = GeneratedColumn<int>(
    'shift_start_rpm',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(4000),
  );
  static const VerificationMeta _protocolMeta = const VerificationMeta(
    'protocol',
  );
  @override
  late final GeneratedColumn<String> protocol = GeneratedColumn<String>(
    'protocol',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _supportedPidsMeta = const VerificationMeta(
    'supportedPids',
  );
  @override
  late final GeneratedColumn<String> supportedPids = GeneratedColumn<String>(
    'supported_pids',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    redlineRpm,
    shiftStartRpm,
    protocol,
    supportedPids,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'vehicles';
  @override
  VerificationContext validateIntegrity(
    Insertable<Vehicle> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('redline_rpm')) {
      context.handle(
        _redlineRpmMeta,
        redlineRpm.isAcceptableOrUnknown(data['redline_rpm']!, _redlineRpmMeta),
      );
    }
    if (data.containsKey('shift_start_rpm')) {
      context.handle(
        _shiftStartRpmMeta,
        shiftStartRpm.isAcceptableOrUnknown(
          data['shift_start_rpm']!,
          _shiftStartRpmMeta,
        ),
      );
    }
    if (data.containsKey('protocol')) {
      context.handle(
        _protocolMeta,
        protocol.isAcceptableOrUnknown(data['protocol']!, _protocolMeta),
      );
    }
    if (data.containsKey('supported_pids')) {
      context.handle(
        _supportedPidsMeta,
        supportedPids.isAcceptableOrUnknown(
          data['supported_pids']!,
          _supportedPidsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Vehicle map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Vehicle(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      redlineRpm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}redline_rpm'],
      )!,
      shiftStartRpm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}shift_start_rpm'],
      )!,
      protocol: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}protocol'],
      ),
      supportedPids: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}supported_pids'],
      ),
    );
  }

  @override
  $VehiclesTable createAlias(String alias) {
    return $VehiclesTable(attachedDatabase, alias);
  }
}

class Vehicle extends DataClass implements Insertable<Vehicle> {
  final int id;
  final String name;
  final int redlineRpm;
  final int shiftStartRpm;
  final String? protocol;
  final String? supportedPids;
  const Vehicle({
    required this.id,
    required this.name,
    required this.redlineRpm,
    required this.shiftStartRpm,
    this.protocol,
    this.supportedPids,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['redline_rpm'] = Variable<int>(redlineRpm);
    map['shift_start_rpm'] = Variable<int>(shiftStartRpm);
    if (!nullToAbsent || protocol != null) {
      map['protocol'] = Variable<String>(protocol);
    }
    if (!nullToAbsent || supportedPids != null) {
      map['supported_pids'] = Variable<String>(supportedPids);
    }
    return map;
  }

  VehiclesCompanion toCompanion(bool nullToAbsent) {
    return VehiclesCompanion(
      id: Value(id),
      name: Value(name),
      redlineRpm: Value(redlineRpm),
      shiftStartRpm: Value(shiftStartRpm),
      protocol: protocol == null && nullToAbsent
          ? const Value.absent()
          : Value(protocol),
      supportedPids: supportedPids == null && nullToAbsent
          ? const Value.absent()
          : Value(supportedPids),
    );
  }

  factory Vehicle.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Vehicle(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      redlineRpm: serializer.fromJson<int>(json['redlineRpm']),
      shiftStartRpm: serializer.fromJson<int>(json['shiftStartRpm']),
      protocol: serializer.fromJson<String?>(json['protocol']),
      supportedPids: serializer.fromJson<String?>(json['supportedPids']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'redlineRpm': serializer.toJson<int>(redlineRpm),
      'shiftStartRpm': serializer.toJson<int>(shiftStartRpm),
      'protocol': serializer.toJson<String?>(protocol),
      'supportedPids': serializer.toJson<String?>(supportedPids),
    };
  }

  Vehicle copyWith({
    int? id,
    String? name,
    int? redlineRpm,
    int? shiftStartRpm,
    Value<String?> protocol = const Value.absent(),
    Value<String?> supportedPids = const Value.absent(),
  }) => Vehicle(
    id: id ?? this.id,
    name: name ?? this.name,
    redlineRpm: redlineRpm ?? this.redlineRpm,
    shiftStartRpm: shiftStartRpm ?? this.shiftStartRpm,
    protocol: protocol.present ? protocol.value : this.protocol,
    supportedPids: supportedPids.present
        ? supportedPids.value
        : this.supportedPids,
  );
  Vehicle copyWithCompanion(VehiclesCompanion data) {
    return Vehicle(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      redlineRpm: data.redlineRpm.present
          ? data.redlineRpm.value
          : this.redlineRpm,
      shiftStartRpm: data.shiftStartRpm.present
          ? data.shiftStartRpm.value
          : this.shiftStartRpm,
      protocol: data.protocol.present ? data.protocol.value : this.protocol,
      supportedPids: data.supportedPids.present
          ? data.supportedPids.value
          : this.supportedPids,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Vehicle(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('redlineRpm: $redlineRpm, ')
          ..write('shiftStartRpm: $shiftStartRpm, ')
          ..write('protocol: $protocol, ')
          ..write('supportedPids: $supportedPids')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, redlineRpm, shiftStartRpm, protocol, supportedPids);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Vehicle &&
          other.id == this.id &&
          other.name == this.name &&
          other.redlineRpm == this.redlineRpm &&
          other.shiftStartRpm == this.shiftStartRpm &&
          other.protocol == this.protocol &&
          other.supportedPids == this.supportedPids);
}

class VehiclesCompanion extends UpdateCompanion<Vehicle> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> redlineRpm;
  final Value<int> shiftStartRpm;
  final Value<String?> protocol;
  final Value<String?> supportedPids;
  const VehiclesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.redlineRpm = const Value.absent(),
    this.shiftStartRpm = const Value.absent(),
    this.protocol = const Value.absent(),
    this.supportedPids = const Value.absent(),
  });
  VehiclesCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.redlineRpm = const Value.absent(),
    this.shiftStartRpm = const Value.absent(),
    this.protocol = const Value.absent(),
    this.supportedPids = const Value.absent(),
  }) : name = Value(name);
  static Insertable<Vehicle> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? redlineRpm,
    Expression<int>? shiftStartRpm,
    Expression<String>? protocol,
    Expression<String>? supportedPids,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (redlineRpm != null) 'redline_rpm': redlineRpm,
      if (shiftStartRpm != null) 'shift_start_rpm': shiftStartRpm,
      if (protocol != null) 'protocol': protocol,
      if (supportedPids != null) 'supported_pids': supportedPids,
    });
  }

  VehiclesCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int>? redlineRpm,
    Value<int>? shiftStartRpm,
    Value<String?>? protocol,
    Value<String?>? supportedPids,
  }) {
    return VehiclesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      redlineRpm: redlineRpm ?? this.redlineRpm,
      shiftStartRpm: shiftStartRpm ?? this.shiftStartRpm,
      protocol: protocol ?? this.protocol,
      supportedPids: supportedPids ?? this.supportedPids,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (redlineRpm.present) {
      map['redline_rpm'] = Variable<int>(redlineRpm.value);
    }
    if (shiftStartRpm.present) {
      map['shift_start_rpm'] = Variable<int>(shiftStartRpm.value);
    }
    if (protocol.present) {
      map['protocol'] = Variable<String>(protocol.value);
    }
    if (supportedPids.present) {
      map['supported_pids'] = Variable<String>(supportedPids.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VehiclesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('redlineRpm: $redlineRpm, ')
          ..write('shiftStartRpm: $shiftStartRpm, ')
          ..write('protocol: $protocol, ')
          ..write('supportedPids: $supportedPids')
          ..write(')'))
        .toString();
  }
}

class $DriveSessionsTable extends DriveSessions
    with TableInfo<$DriveSessionsTable, DriveSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DriveSessionsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _vehicleIdMeta = const VerificationMeta(
    'vehicleId',
  );
  @override
  late final GeneratedColumn<int> vehicleId = GeneratedColumn<int>(
    'vehicle_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES vehicles (id)',
    ),
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta(
    'endedAt',
  );
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
    'ended_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('DRIVE'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    vehicleId,
    startedAt,
    endedAt,
    kind,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'drive_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<DriveSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('vehicle_id')) {
      context.handle(
        _vehicleIdMeta,
        vehicleId.isAcceptableOrUnknown(data['vehicle_id']!, _vehicleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_vehicleIdMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(
        _endedAtMeta,
        endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DriveSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DriveSession(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      vehicleId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}vehicle_id'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      endedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ended_at'],
      ),
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
    );
  }

  @override
  $DriveSessionsTable createAlias(String alias) {
    return $DriveSessionsTable(attachedDatabase, alias);
  }
}

class DriveSession extends DataClass implements Insertable<DriveSession> {
  final int id;
  final int vehicleId;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String kind;
  const DriveSession({
    required this.id,
    required this.vehicleId,
    required this.startedAt,
    this.endedAt,
    required this.kind,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['vehicle_id'] = Variable<int>(vehicleId);
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    map['kind'] = Variable<String>(kind);
    return map;
  }

  DriveSessionsCompanion toCompanion(bool nullToAbsent) {
    return DriveSessionsCompanion(
      id: Value(id),
      vehicleId: Value(vehicleId),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      kind: Value(kind),
    );
  }

  factory DriveSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DriveSession(
      id: serializer.fromJson<int>(json['id']),
      vehicleId: serializer.fromJson<int>(json['vehicleId']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      kind: serializer.fromJson<String>(json['kind']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'vehicleId': serializer.toJson<int>(vehicleId),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'kind': serializer.toJson<String>(kind),
    };
  }

  DriveSession copyWith({
    int? id,
    int? vehicleId,
    DateTime? startedAt,
    Value<DateTime?> endedAt = const Value.absent(),
    String? kind,
  }) => DriveSession(
    id: id ?? this.id,
    vehicleId: vehicleId ?? this.vehicleId,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    kind: kind ?? this.kind,
  );
  DriveSession copyWithCompanion(DriveSessionsCompanion data) {
    return DriveSession(
      id: data.id.present ? data.id.value : this.id,
      vehicleId: data.vehicleId.present ? data.vehicleId.value : this.vehicleId,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      kind: data.kind.present ? data.kind.value : this.kind,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DriveSession(')
          ..write('id: $id, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('kind: $kind')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, vehicleId, startedAt, endedAt, kind);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DriveSession &&
          other.id == this.id &&
          other.vehicleId == this.vehicleId &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.kind == this.kind);
}

class DriveSessionsCompanion extends UpdateCompanion<DriveSession> {
  final Value<int> id;
  final Value<int> vehicleId;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<String> kind;
  const DriveSessionsCompanion({
    this.id = const Value.absent(),
    this.vehicleId = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.kind = const Value.absent(),
  });
  DriveSessionsCompanion.insert({
    this.id = const Value.absent(),
    required int vehicleId,
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    this.kind = const Value.absent(),
  }) : vehicleId = Value(vehicleId),
       startedAt = Value(startedAt);
  static Insertable<DriveSession> custom({
    Expression<int>? id,
    Expression<int>? vehicleId,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<String>? kind,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (kind != null) 'kind': kind,
    });
  }

  DriveSessionsCompanion copyWith({
    Value<int>? id,
    Value<int>? vehicleId,
    Value<DateTime>? startedAt,
    Value<DateTime?>? endedAt,
    Value<String>? kind,
  }) {
    return DriveSessionsCompanion(
      id: id ?? this.id,
      vehicleId: vehicleId ?? this.vehicleId,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      kind: kind ?? this.kind,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (vehicleId.present) {
      map['vehicle_id'] = Variable<int>(vehicleId.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DriveSessionsCompanion(')
          ..write('id: $id, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('kind: $kind')
          ..write(')'))
        .toString();
  }
}

class $SamplesTable extends Samples with TableInfo<$SamplesTable, Sample> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SamplesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES drive_sessions (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _pidMeta = const VerificationMeta('pid');
  @override
  late final GeneratedColumn<String> pid = GeneratedColumn<String>(
    'pid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tMsMeta = const VerificationMeta('tMs');
  @override
  late final GeneratedColumn<int> tMs = GeneratedColumn<int>(
    't_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<double> value = GeneratedColumn<double>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [sessionId, pid, tMs, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'samples';
  @override
  VerificationContext validateIntegrity(
    Insertable<Sample> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('pid')) {
      context.handle(
        _pidMeta,
        pid.isAcceptableOrUnknown(data['pid']!, _pidMeta),
      );
    } else if (isInserting) {
      context.missing(_pidMeta);
    }
    if (data.containsKey('t_ms')) {
      context.handle(
        _tMsMeta,
        tMs.isAcceptableOrUnknown(data['t_ms']!, _tMsMeta),
      );
    } else if (isInserting) {
      context.missing(_tMsMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => const {};
  @override
  Sample map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Sample(
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_id'],
      )!,
      pid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pid'],
      )!,
      tMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}t_ms'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $SamplesTable createAlias(String alias) {
    return $SamplesTable(attachedDatabase, alias);
  }
}

class Sample extends DataClass implements Insertable<Sample> {
  final int sessionId;
  final String pid;

  /// Relativo ao início da sessão.
  final int tMs;
  final double value;
  const Sample({
    required this.sessionId,
    required this.pid,
    required this.tMs,
    required this.value,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['session_id'] = Variable<int>(sessionId);
    map['pid'] = Variable<String>(pid);
    map['t_ms'] = Variable<int>(tMs);
    map['value'] = Variable<double>(value);
    return map;
  }

  SamplesCompanion toCompanion(bool nullToAbsent) {
    return SamplesCompanion(
      sessionId: Value(sessionId),
      pid: Value(pid),
      tMs: Value(tMs),
      value: Value(value),
    );
  }

  factory Sample.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Sample(
      sessionId: serializer.fromJson<int>(json['sessionId']),
      pid: serializer.fromJson<String>(json['pid']),
      tMs: serializer.fromJson<int>(json['tMs']),
      value: serializer.fromJson<double>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sessionId': serializer.toJson<int>(sessionId),
      'pid': serializer.toJson<String>(pid),
      'tMs': serializer.toJson<int>(tMs),
      'value': serializer.toJson<double>(value),
    };
  }

  Sample copyWith({int? sessionId, String? pid, int? tMs, double? value}) =>
      Sample(
        sessionId: sessionId ?? this.sessionId,
        pid: pid ?? this.pid,
        tMs: tMs ?? this.tMs,
        value: value ?? this.value,
      );
  Sample copyWithCompanion(SamplesCompanion data) {
    return Sample(
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      pid: data.pid.present ? data.pid.value : this.pid,
      tMs: data.tMs.present ? data.tMs.value : this.tMs,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Sample(')
          ..write('sessionId: $sessionId, ')
          ..write('pid: $pid, ')
          ..write('tMs: $tMs, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(sessionId, pid, tMs, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Sample &&
          other.sessionId == this.sessionId &&
          other.pid == this.pid &&
          other.tMs == this.tMs &&
          other.value == this.value);
}

class SamplesCompanion extends UpdateCompanion<Sample> {
  final Value<int> sessionId;
  final Value<String> pid;
  final Value<int> tMs;
  final Value<double> value;
  final Value<int> rowid;
  const SamplesCompanion({
    this.sessionId = const Value.absent(),
    this.pid = const Value.absent(),
    this.tMs = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SamplesCompanion.insert({
    required int sessionId,
    required String pid,
    required int tMs,
    required double value,
    this.rowid = const Value.absent(),
  }) : sessionId = Value(sessionId),
       pid = Value(pid),
       tMs = Value(tMs),
       value = Value(value);
  static Insertable<Sample> custom({
    Expression<int>? sessionId,
    Expression<String>? pid,
    Expression<int>? tMs,
    Expression<double>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sessionId != null) 'session_id': sessionId,
      if (pid != null) 'pid': pid,
      if (tMs != null) 't_ms': tMs,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SamplesCompanion copyWith({
    Value<int>? sessionId,
    Value<String>? pid,
    Value<int>? tMs,
    Value<double>? value,
    Value<int>? rowid,
  }) {
    return SamplesCompanion(
      sessionId: sessionId ?? this.sessionId,
      pid: pid ?? this.pid,
      tMs: tMs ?? this.tMs,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (pid.present) {
      map['pid'] = Variable<String>(pid.value);
    }
    if (tMs.present) {
      map['t_ms'] = Variable<int>(tMs.value);
    }
    if (value.present) {
      map['value'] = Variable<double>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SamplesCompanion(')
          ..write('sessionId: $sessionId, ')
          ..write('pid: $pid, ')
          ..write('tMs: $tMs, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PerfRunsTable extends PerfRuns with TableInfo<$PerfRunsTable, PerfRun> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PerfRunsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _vehicleIdMeta = const VerificationMeta(
    'vehicleId',
  );
  @override
  late final GeneratedColumn<int> vehicleId = GeneratedColumn<int>(
    'vehicle_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES vehicles (id)',
    ),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<DateTime> at = GeneratedColumn<DateTime>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _distanceMMeta = const VerificationMeta(
    'distanceM',
  );
  @override
  late final GeneratedColumn<double> distanceM = GeneratedColumn<double>(
    'distance_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _precisionMsMeta = const VerificationMeta(
    'precisionMs',
  );
  @override
  late final GeneratedColumn<int> precisionMs = GeneratedColumn<int>(
    'precision_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('OBD'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    vehicleId,
    kind,
    at,
    durationMs,
    distanceM,
    precisionMs,
    source,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'perf_runs';
  @override
  VerificationContext validateIntegrity(
    Insertable<PerfRun> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('vehicle_id')) {
      context.handle(
        _vehicleIdMeta,
        vehicleId.isAcceptableOrUnknown(data['vehicle_id']!, _vehicleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_vehicleIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('distance_m')) {
      context.handle(
        _distanceMMeta,
        distanceM.isAcceptableOrUnknown(data['distance_m']!, _distanceMMeta),
      );
    } else if (isInserting) {
      context.missing(_distanceMMeta);
    }
    if (data.containsKey('precision_ms')) {
      context.handle(
        _precisionMsMeta,
        precisionMs.isAcceptableOrUnknown(
          data['precision_ms']!,
          _precisionMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_precisionMsMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PerfRun map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PerfRun(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      vehicleId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}vehicle_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}at'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      distanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_m'],
      )!,
      precisionMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}precision_ms'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
    );
  }

  @override
  $PerfRunsTable createAlias(String alias) {
    return $PerfRunsTable(attachedDatabase, alias);
  }
}

class PerfRun extends DataClass implements Insertable<PerfRun> {
  final int id;
  final int vehicleId;
  final String kind;
  final DateTime at;
  final int durationMs;
  final double distanceM;
  final int precisionMs;
  final String source;
  const PerfRun({
    required this.id,
    required this.vehicleId,
    required this.kind,
    required this.at,
    required this.durationMs,
    required this.distanceM,
    required this.precisionMs,
    required this.source,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['vehicle_id'] = Variable<int>(vehicleId);
    map['kind'] = Variable<String>(kind);
    map['at'] = Variable<DateTime>(at);
    map['duration_ms'] = Variable<int>(durationMs);
    map['distance_m'] = Variable<double>(distanceM);
    map['precision_ms'] = Variable<int>(precisionMs);
    map['source'] = Variable<String>(source);
    return map;
  }

  PerfRunsCompanion toCompanion(bool nullToAbsent) {
    return PerfRunsCompanion(
      id: Value(id),
      vehicleId: Value(vehicleId),
      kind: Value(kind),
      at: Value(at),
      durationMs: Value(durationMs),
      distanceM: Value(distanceM),
      precisionMs: Value(precisionMs),
      source: Value(source),
    );
  }

  factory PerfRun.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PerfRun(
      id: serializer.fromJson<int>(json['id']),
      vehicleId: serializer.fromJson<int>(json['vehicleId']),
      kind: serializer.fromJson<String>(json['kind']),
      at: serializer.fromJson<DateTime>(json['at']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      distanceM: serializer.fromJson<double>(json['distanceM']),
      precisionMs: serializer.fromJson<int>(json['precisionMs']),
      source: serializer.fromJson<String>(json['source']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'vehicleId': serializer.toJson<int>(vehicleId),
      'kind': serializer.toJson<String>(kind),
      'at': serializer.toJson<DateTime>(at),
      'durationMs': serializer.toJson<int>(durationMs),
      'distanceM': serializer.toJson<double>(distanceM),
      'precisionMs': serializer.toJson<int>(precisionMs),
      'source': serializer.toJson<String>(source),
    };
  }

  PerfRun copyWith({
    int? id,
    int? vehicleId,
    String? kind,
    DateTime? at,
    int? durationMs,
    double? distanceM,
    int? precisionMs,
    String? source,
  }) => PerfRun(
    id: id ?? this.id,
    vehicleId: vehicleId ?? this.vehicleId,
    kind: kind ?? this.kind,
    at: at ?? this.at,
    durationMs: durationMs ?? this.durationMs,
    distanceM: distanceM ?? this.distanceM,
    precisionMs: precisionMs ?? this.precisionMs,
    source: source ?? this.source,
  );
  PerfRun copyWithCompanion(PerfRunsCompanion data) {
    return PerfRun(
      id: data.id.present ? data.id.value : this.id,
      vehicleId: data.vehicleId.present ? data.vehicleId.value : this.vehicleId,
      kind: data.kind.present ? data.kind.value : this.kind,
      at: data.at.present ? data.at.value : this.at,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      distanceM: data.distanceM.present ? data.distanceM.value : this.distanceM,
      precisionMs: data.precisionMs.present
          ? data.precisionMs.value
          : this.precisionMs,
      source: data.source.present ? data.source.value : this.source,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PerfRun(')
          ..write('id: $id, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('kind: $kind, ')
          ..write('at: $at, ')
          ..write('durationMs: $durationMs, ')
          ..write('distanceM: $distanceM, ')
          ..write('precisionMs: $precisionMs, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    vehicleId,
    kind,
    at,
    durationMs,
    distanceM,
    precisionMs,
    source,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PerfRun &&
          other.id == this.id &&
          other.vehicleId == this.vehicleId &&
          other.kind == this.kind &&
          other.at == this.at &&
          other.durationMs == this.durationMs &&
          other.distanceM == this.distanceM &&
          other.precisionMs == this.precisionMs &&
          other.source == this.source);
}

class PerfRunsCompanion extends UpdateCompanion<PerfRun> {
  final Value<int> id;
  final Value<int> vehicleId;
  final Value<String> kind;
  final Value<DateTime> at;
  final Value<int> durationMs;
  final Value<double> distanceM;
  final Value<int> precisionMs;
  final Value<String> source;
  const PerfRunsCompanion({
    this.id = const Value.absent(),
    this.vehicleId = const Value.absent(),
    this.kind = const Value.absent(),
    this.at = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.precisionMs = const Value.absent(),
    this.source = const Value.absent(),
  });
  PerfRunsCompanion.insert({
    this.id = const Value.absent(),
    required int vehicleId,
    required String kind,
    required DateTime at,
    required int durationMs,
    required double distanceM,
    required int precisionMs,
    this.source = const Value.absent(),
  }) : vehicleId = Value(vehicleId),
       kind = Value(kind),
       at = Value(at),
       durationMs = Value(durationMs),
       distanceM = Value(distanceM),
       precisionMs = Value(precisionMs);
  static Insertable<PerfRun> custom({
    Expression<int>? id,
    Expression<int>? vehicleId,
    Expression<String>? kind,
    Expression<DateTime>? at,
    Expression<int>? durationMs,
    Expression<double>? distanceM,
    Expression<int>? precisionMs,
    Expression<String>? source,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (kind != null) 'kind': kind,
      if (at != null) 'at': at,
      if (durationMs != null) 'duration_ms': durationMs,
      if (distanceM != null) 'distance_m': distanceM,
      if (precisionMs != null) 'precision_ms': precisionMs,
      if (source != null) 'source': source,
    });
  }

  PerfRunsCompanion copyWith({
    Value<int>? id,
    Value<int>? vehicleId,
    Value<String>? kind,
    Value<DateTime>? at,
    Value<int>? durationMs,
    Value<double>? distanceM,
    Value<int>? precisionMs,
    Value<String>? source,
  }) {
    return PerfRunsCompanion(
      id: id ?? this.id,
      vehicleId: vehicleId ?? this.vehicleId,
      kind: kind ?? this.kind,
      at: at ?? this.at,
      durationMs: durationMs ?? this.durationMs,
      distanceM: distanceM ?? this.distanceM,
      precisionMs: precisionMs ?? this.precisionMs,
      source: source ?? this.source,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (vehicleId.present) {
      map['vehicle_id'] = Variable<int>(vehicleId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (at.present) {
      map['at'] = Variable<DateTime>(at.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (distanceM.present) {
      map['distance_m'] = Variable<double>(distanceM.value);
    }
    if (precisionMs.present) {
      map['precision_ms'] = Variable<int>(precisionMs.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PerfRunsCompanion(')
          ..write('id: $id, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('kind: $kind, ')
          ..write('at: $at, ')
          ..write('durationMs: $durationMs, ')
          ..write('distanceM: $distanceM, ')
          ..write('precisionMs: $precisionMs, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }
}

class $DtcScansTable extends DtcScans with TableInfo<$DtcScansTable, DtcScan> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DtcScansTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _vehicleIdMeta = const VerificationMeta(
    'vehicleId',
  );
  @override
  late final GeneratedColumn<int> vehicleId = GeneratedColumn<int>(
    'vehicle_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES vehicles (id)',
    ),
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<DateTime> at = GeneratedColumn<DateTime>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _milOnMeta = const VerificationMeta('milOn');
  @override
  late final GeneratedColumn<bool> milOn = GeneratedColumn<bool>(
    'mil_on',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("mil_on" IN (0, 1))',
    ),
  );
  static const VerificationMeta _countMeta = const VerificationMeta('count');
  @override
  late final GeneratedColumn<int> count = GeneratedColumn<int>(
    'count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, vehicleId, at, milOn, count];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dtc_scans';
  @override
  VerificationContext validateIntegrity(
    Insertable<DtcScan> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('vehicle_id')) {
      context.handle(
        _vehicleIdMeta,
        vehicleId.isAcceptableOrUnknown(data['vehicle_id']!, _vehicleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_vehicleIdMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('mil_on')) {
      context.handle(
        _milOnMeta,
        milOn.isAcceptableOrUnknown(data['mil_on']!, _milOnMeta),
      );
    }
    if (data.containsKey('count')) {
      context.handle(
        _countMeta,
        count.isAcceptableOrUnknown(data['count']!, _countMeta),
      );
    } else if (isInserting) {
      context.missing(_countMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DtcScan map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DtcScan(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      vehicleId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}vehicle_id'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}at'],
      )!,
      milOn: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}mil_on'],
      ),
      count: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}count'],
      )!,
    );
  }

  @override
  $DtcScansTable createAlias(String alias) {
    return $DtcScansTable(attachedDatabase, alias);
  }
}

class DtcScan extends DataClass implements Insertable<DtcScan> {
  final int id;
  final int vehicleId;
  final DateTime at;
  final bool? milOn;
  final int count;
  const DtcScan({
    required this.id,
    required this.vehicleId,
    required this.at,
    this.milOn,
    required this.count,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['vehicle_id'] = Variable<int>(vehicleId);
    map['at'] = Variable<DateTime>(at);
    if (!nullToAbsent || milOn != null) {
      map['mil_on'] = Variable<bool>(milOn);
    }
    map['count'] = Variable<int>(count);
    return map;
  }

  DtcScansCompanion toCompanion(bool nullToAbsent) {
    return DtcScansCompanion(
      id: Value(id),
      vehicleId: Value(vehicleId),
      at: Value(at),
      milOn: milOn == null && nullToAbsent
          ? const Value.absent()
          : Value(milOn),
      count: Value(count),
    );
  }

  factory DtcScan.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DtcScan(
      id: serializer.fromJson<int>(json['id']),
      vehicleId: serializer.fromJson<int>(json['vehicleId']),
      at: serializer.fromJson<DateTime>(json['at']),
      milOn: serializer.fromJson<bool?>(json['milOn']),
      count: serializer.fromJson<int>(json['count']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'vehicleId': serializer.toJson<int>(vehicleId),
      'at': serializer.toJson<DateTime>(at),
      'milOn': serializer.toJson<bool?>(milOn),
      'count': serializer.toJson<int>(count),
    };
  }

  DtcScan copyWith({
    int? id,
    int? vehicleId,
    DateTime? at,
    Value<bool?> milOn = const Value.absent(),
    int? count,
  }) => DtcScan(
    id: id ?? this.id,
    vehicleId: vehicleId ?? this.vehicleId,
    at: at ?? this.at,
    milOn: milOn.present ? milOn.value : this.milOn,
    count: count ?? this.count,
  );
  DtcScan copyWithCompanion(DtcScansCompanion data) {
    return DtcScan(
      id: data.id.present ? data.id.value : this.id,
      vehicleId: data.vehicleId.present ? data.vehicleId.value : this.vehicleId,
      at: data.at.present ? data.at.value : this.at,
      milOn: data.milOn.present ? data.milOn.value : this.milOn,
      count: data.count.present ? data.count.value : this.count,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DtcScan(')
          ..write('id: $id, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('at: $at, ')
          ..write('milOn: $milOn, ')
          ..write('count: $count')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, vehicleId, at, milOn, count);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DtcScan &&
          other.id == this.id &&
          other.vehicleId == this.vehicleId &&
          other.at == this.at &&
          other.milOn == this.milOn &&
          other.count == this.count);
}

class DtcScansCompanion extends UpdateCompanion<DtcScan> {
  final Value<int> id;
  final Value<int> vehicleId;
  final Value<DateTime> at;
  final Value<bool?> milOn;
  final Value<int> count;
  const DtcScansCompanion({
    this.id = const Value.absent(),
    this.vehicleId = const Value.absent(),
    this.at = const Value.absent(),
    this.milOn = const Value.absent(),
    this.count = const Value.absent(),
  });
  DtcScansCompanion.insert({
    this.id = const Value.absent(),
    required int vehicleId,
    required DateTime at,
    this.milOn = const Value.absent(),
    required int count,
  }) : vehicleId = Value(vehicleId),
       at = Value(at),
       count = Value(count);
  static Insertable<DtcScan> custom({
    Expression<int>? id,
    Expression<int>? vehicleId,
    Expression<DateTime>? at,
    Expression<bool>? milOn,
    Expression<int>? count,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (at != null) 'at': at,
      if (milOn != null) 'mil_on': milOn,
      if (count != null) 'count': count,
    });
  }

  DtcScansCompanion copyWith({
    Value<int>? id,
    Value<int>? vehicleId,
    Value<DateTime>? at,
    Value<bool?>? milOn,
    Value<int>? count,
  }) {
    return DtcScansCompanion(
      id: id ?? this.id,
      vehicleId: vehicleId ?? this.vehicleId,
      at: at ?? this.at,
      milOn: milOn ?? this.milOn,
      count: count ?? this.count,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (vehicleId.present) {
      map['vehicle_id'] = Variable<int>(vehicleId.value);
    }
    if (at.present) {
      map['at'] = Variable<DateTime>(at.value);
    }
    if (milOn.present) {
      map['mil_on'] = Variable<bool>(milOn.value);
    }
    if (count.present) {
      map['count'] = Variable<int>(count.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DtcScansCompanion(')
          ..write('id: $id, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('at: $at, ')
          ..write('milOn: $milOn, ')
          ..write('count: $count')
          ..write(')'))
        .toString();
  }
}

class $DtcEntriesTable extends DtcEntries
    with TableInfo<$DtcEntriesTable, DtcEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DtcEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _scanIdMeta = const VerificationMeta('scanId');
  @override
  late final GeneratedColumn<int> scanId = GeneratedColumn<int>(
    'scan_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES dtc_scans (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [scanId, code, status];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dtc_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<DtcEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('scan_id')) {
      context.handle(
        _scanIdMeta,
        scanId.isAcceptableOrUnknown(data['scan_id']!, _scanIdMeta),
      );
    } else if (isInserting) {
      context.missing(_scanIdMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => const {};
  @override
  DtcEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DtcEntry(
      scanId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}scan_id'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
    );
  }

  @override
  $DtcEntriesTable createAlias(String alias) {
    return $DtcEntriesTable(attachedDatabase, alias);
  }
}

class DtcEntry extends DataClass implements Insertable<DtcEntry> {
  final int scanId;
  final String code;
  final String status;
  const DtcEntry({
    required this.scanId,
    required this.code,
    required this.status,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['scan_id'] = Variable<int>(scanId);
    map['code'] = Variable<String>(code);
    map['status'] = Variable<String>(status);
    return map;
  }

  DtcEntriesCompanion toCompanion(bool nullToAbsent) {
    return DtcEntriesCompanion(
      scanId: Value(scanId),
      code: Value(code),
      status: Value(status),
    );
  }

  factory DtcEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DtcEntry(
      scanId: serializer.fromJson<int>(json['scanId']),
      code: serializer.fromJson<String>(json['code']),
      status: serializer.fromJson<String>(json['status']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'scanId': serializer.toJson<int>(scanId),
      'code': serializer.toJson<String>(code),
      'status': serializer.toJson<String>(status),
    };
  }

  DtcEntry copyWith({int? scanId, String? code, String? status}) => DtcEntry(
    scanId: scanId ?? this.scanId,
    code: code ?? this.code,
    status: status ?? this.status,
  );
  DtcEntry copyWithCompanion(DtcEntriesCompanion data) {
    return DtcEntry(
      scanId: data.scanId.present ? data.scanId.value : this.scanId,
      code: data.code.present ? data.code.value : this.code,
      status: data.status.present ? data.status.value : this.status,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DtcEntry(')
          ..write('scanId: $scanId, ')
          ..write('code: $code, ')
          ..write('status: $status')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(scanId, code, status);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DtcEntry &&
          other.scanId == this.scanId &&
          other.code == this.code &&
          other.status == this.status);
}

class DtcEntriesCompanion extends UpdateCompanion<DtcEntry> {
  final Value<int> scanId;
  final Value<String> code;
  final Value<String> status;
  final Value<int> rowid;
  const DtcEntriesCompanion({
    this.scanId = const Value.absent(),
    this.code = const Value.absent(),
    this.status = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DtcEntriesCompanion.insert({
    required int scanId,
    required String code,
    required String status,
    this.rowid = const Value.absent(),
  }) : scanId = Value(scanId),
       code = Value(code),
       status = Value(status);
  static Insertable<DtcEntry> custom({
    Expression<int>? scanId,
    Expression<String>? code,
    Expression<String>? status,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (scanId != null) 'scan_id': scanId,
      if (code != null) 'code': code,
      if (status != null) 'status': status,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DtcEntriesCompanion copyWith({
    Value<int>? scanId,
    Value<String>? code,
    Value<String>? status,
    Value<int>? rowid,
  }) {
    return DtcEntriesCompanion(
      scanId: scanId ?? this.scanId,
      code: code ?? this.code,
      status: status ?? this.status,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (scanId.present) {
      map['scan_id'] = Variable<int>(scanId.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DtcEntriesCompanion(')
          ..write('scanId: $scanId, ')
          ..write('code: $code, ')
          ..write('status: $status, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OfflineRegionsTable extends OfflineRegions
    with TableInfo<$OfflineRegionsTable, OfflineRegion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OfflineRegionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _southMeta = const VerificationMeta('south');
  @override
  late final GeneratedColumn<double> south = GeneratedColumn<double>(
    'south',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _westMeta = const VerificationMeta('west');
  @override
  late final GeneratedColumn<double> west = GeneratedColumn<double>(
    'west',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _northMeta = const VerificationMeta('north');
  @override
  late final GeneratedColumn<double> north = GeneratedColumn<double>(
    'north',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _eastMeta = const VerificationMeta('east');
  @override
  late final GeneratedColumn<double> east = GeneratedColumn<double>(
    'east',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mapPackageVersionMeta = const VerificationMeta(
    'mapPackageVersion',
  );
  @override
  late final GeneratedColumn<String> mapPackageVersion =
      GeneratedColumn<String>(
        'map_package_version',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _routingPackageVersionMeta =
      const VerificationMeta('routingPackageVersion');
  @override
  late final GeneratedColumn<String> routingPackageVersion =
      GeneratedColumn<String>(
        'routing_package_version',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _mapInstalledMeta = const VerificationMeta(
    'mapInstalled',
  );
  @override
  late final GeneratedColumn<bool> mapInstalled = GeneratedColumn<bool>(
    'map_installed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("map_installed" IN (0, 1))',
    ),
  );
  static const VerificationMeta _routingInstalledMeta = const VerificationMeta(
    'routingInstalled',
  );
  @override
  late final GeneratedColumn<bool> routingInstalled = GeneratedColumn<bool>(
    'routing_installed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("routing_installed" IN (0, 1))',
    ),
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<int> bytes = GeneratedColumn<int>(
    'bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _downloadedAtMeta = const VerificationMeta(
    'downloadedAt',
  );
  @override
  late final GeneratedColumn<DateTime> downloadedAt = GeneratedColumn<DateTime>(
    'downloaded_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _verifiedAtMeta = const VerificationMeta(
    'verifiedAt',
  );
  @override
  late final GeneratedColumn<DateTime> verifiedAt = GeneratedColumn<DateTime>(
    'verified_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _integrityProblemMeta = const VerificationMeta(
    'integrityProblem',
  );
  @override
  late final GeneratedColumn<String> integrityProblem = GeneratedColumn<String>(
    'integrity_problem',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    south,
    west,
    north,
    east,
    mapPackageVersion,
    routingPackageVersion,
    mapInstalled,
    routingInstalled,
    bytes,
    downloadedAt,
    verifiedAt,
    integrityProblem,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'offline_regions';
  @override
  VerificationContext validateIntegrity(
    Insertable<OfflineRegion> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('south')) {
      context.handle(
        _southMeta,
        south.isAcceptableOrUnknown(data['south']!, _southMeta),
      );
    } else if (isInserting) {
      context.missing(_southMeta);
    }
    if (data.containsKey('west')) {
      context.handle(
        _westMeta,
        west.isAcceptableOrUnknown(data['west']!, _westMeta),
      );
    } else if (isInserting) {
      context.missing(_westMeta);
    }
    if (data.containsKey('north')) {
      context.handle(
        _northMeta,
        north.isAcceptableOrUnknown(data['north']!, _northMeta),
      );
    } else if (isInserting) {
      context.missing(_northMeta);
    }
    if (data.containsKey('east')) {
      context.handle(
        _eastMeta,
        east.isAcceptableOrUnknown(data['east']!, _eastMeta),
      );
    } else if (isInserting) {
      context.missing(_eastMeta);
    }
    if (data.containsKey('map_package_version')) {
      context.handle(
        _mapPackageVersionMeta,
        mapPackageVersion.isAcceptableOrUnknown(
          data['map_package_version']!,
          _mapPackageVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_mapPackageVersionMeta);
    }
    if (data.containsKey('routing_package_version')) {
      context.handle(
        _routingPackageVersionMeta,
        routingPackageVersion.isAcceptableOrUnknown(
          data['routing_package_version']!,
          _routingPackageVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_routingPackageVersionMeta);
    }
    if (data.containsKey('map_installed')) {
      context.handle(
        _mapInstalledMeta,
        mapInstalled.isAcceptableOrUnknown(
          data['map_installed']!,
          _mapInstalledMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_mapInstalledMeta);
    }
    if (data.containsKey('routing_installed')) {
      context.handle(
        _routingInstalledMeta,
        routingInstalled.isAcceptableOrUnknown(
          data['routing_installed']!,
          _routingInstalledMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_routingInstalledMeta);
    }
    if (data.containsKey('bytes')) {
      context.handle(
        _bytesMeta,
        bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta),
      );
    } else if (isInserting) {
      context.missing(_bytesMeta);
    }
    if (data.containsKey('downloaded_at')) {
      context.handle(
        _downloadedAtMeta,
        downloadedAt.isAcceptableOrUnknown(
          data['downloaded_at']!,
          _downloadedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_downloadedAtMeta);
    }
    if (data.containsKey('verified_at')) {
      context.handle(
        _verifiedAtMeta,
        verifiedAt.isAcceptableOrUnknown(data['verified_at']!, _verifiedAtMeta),
      );
    }
    if (data.containsKey('integrity_problem')) {
      context.handle(
        _integrityProblemMeta,
        integrityProblem.isAcceptableOrUnknown(
          data['integrity_problem']!,
          _integrityProblemMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OfflineRegion map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OfflineRegion(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      south: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}south'],
      )!,
      west: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}west'],
      )!,
      north: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}north'],
      )!,
      east: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}east'],
      )!,
      mapPackageVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}map_package_version'],
      )!,
      routingPackageVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}routing_package_version'],
      )!,
      mapInstalled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}map_installed'],
      )!,
      routingInstalled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}routing_installed'],
      )!,
      bytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bytes'],
      )!,
      downloadedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}downloaded_at'],
      )!,
      verifiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}verified_at'],
      ),
      integrityProblem: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}integrity_problem'],
      ),
    );
  }

  @override
  $OfflineRegionsTable createAlias(String alias) {
    return $OfflineRegionsTable(attachedDatabase, alias);
  }
}

class OfflineRegion extends DataClass implements Insertable<OfflineRegion> {
  final String id;
  final String name;
  final double south;
  final double west;
  final double north;
  final double east;

  /// Ex.: `protomaps-v4@2026-11-04T17:19:42Z`.
  final String mapPackageVersion;

  /// Ex.: `valhalla-3.9.1@2026-11-04T17:19:42Z`.
  final String routingPackageVersion;
  final bool mapInstalled;
  final bool routingInstalled;
  final int bytes;
  final DateTime downloadedAt;
  final DateTime? verifiedAt;

  /// Nulo quando a última verificação passou (ou ainda não houve).
  final String? integrityProblem;
  const OfflineRegion({
    required this.id,
    required this.name,
    required this.south,
    required this.west,
    required this.north,
    required this.east,
    required this.mapPackageVersion,
    required this.routingPackageVersion,
    required this.mapInstalled,
    required this.routingInstalled,
    required this.bytes,
    required this.downloadedAt,
    this.verifiedAt,
    this.integrityProblem,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['south'] = Variable<double>(south);
    map['west'] = Variable<double>(west);
    map['north'] = Variable<double>(north);
    map['east'] = Variable<double>(east);
    map['map_package_version'] = Variable<String>(mapPackageVersion);
    map['routing_package_version'] = Variable<String>(routingPackageVersion);
    map['map_installed'] = Variable<bool>(mapInstalled);
    map['routing_installed'] = Variable<bool>(routingInstalled);
    map['bytes'] = Variable<int>(bytes);
    map['downloaded_at'] = Variable<DateTime>(downloadedAt);
    if (!nullToAbsent || verifiedAt != null) {
      map['verified_at'] = Variable<DateTime>(verifiedAt);
    }
    if (!nullToAbsent || integrityProblem != null) {
      map['integrity_problem'] = Variable<String>(integrityProblem);
    }
    return map;
  }

  OfflineRegionsCompanion toCompanion(bool nullToAbsent) {
    return OfflineRegionsCompanion(
      id: Value(id),
      name: Value(name),
      south: Value(south),
      west: Value(west),
      north: Value(north),
      east: Value(east),
      mapPackageVersion: Value(mapPackageVersion),
      routingPackageVersion: Value(routingPackageVersion),
      mapInstalled: Value(mapInstalled),
      routingInstalled: Value(routingInstalled),
      bytes: Value(bytes),
      downloadedAt: Value(downloadedAt),
      verifiedAt: verifiedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(verifiedAt),
      integrityProblem: integrityProblem == null && nullToAbsent
          ? const Value.absent()
          : Value(integrityProblem),
    );
  }

  factory OfflineRegion.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OfflineRegion(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      south: serializer.fromJson<double>(json['south']),
      west: serializer.fromJson<double>(json['west']),
      north: serializer.fromJson<double>(json['north']),
      east: serializer.fromJson<double>(json['east']),
      mapPackageVersion: serializer.fromJson<String>(json['mapPackageVersion']),
      routingPackageVersion: serializer.fromJson<String>(
        json['routingPackageVersion'],
      ),
      mapInstalled: serializer.fromJson<bool>(json['mapInstalled']),
      routingInstalled: serializer.fromJson<bool>(json['routingInstalled']),
      bytes: serializer.fromJson<int>(json['bytes']),
      downloadedAt: serializer.fromJson<DateTime>(json['downloadedAt']),
      verifiedAt: serializer.fromJson<DateTime?>(json['verifiedAt']),
      integrityProblem: serializer.fromJson<String?>(json['integrityProblem']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'south': serializer.toJson<double>(south),
      'west': serializer.toJson<double>(west),
      'north': serializer.toJson<double>(north),
      'east': serializer.toJson<double>(east),
      'mapPackageVersion': serializer.toJson<String>(mapPackageVersion),
      'routingPackageVersion': serializer.toJson<String>(routingPackageVersion),
      'mapInstalled': serializer.toJson<bool>(mapInstalled),
      'routingInstalled': serializer.toJson<bool>(routingInstalled),
      'bytes': serializer.toJson<int>(bytes),
      'downloadedAt': serializer.toJson<DateTime>(downloadedAt),
      'verifiedAt': serializer.toJson<DateTime?>(verifiedAt),
      'integrityProblem': serializer.toJson<String?>(integrityProblem),
    };
  }

  OfflineRegion copyWith({
    String? id,
    String? name,
    double? south,
    double? west,
    double? north,
    double? east,
    String? mapPackageVersion,
    String? routingPackageVersion,
    bool? mapInstalled,
    bool? routingInstalled,
    int? bytes,
    DateTime? downloadedAt,
    Value<DateTime?> verifiedAt = const Value.absent(),
    Value<String?> integrityProblem = const Value.absent(),
  }) => OfflineRegion(
    id: id ?? this.id,
    name: name ?? this.name,
    south: south ?? this.south,
    west: west ?? this.west,
    north: north ?? this.north,
    east: east ?? this.east,
    mapPackageVersion: mapPackageVersion ?? this.mapPackageVersion,
    routingPackageVersion: routingPackageVersion ?? this.routingPackageVersion,
    mapInstalled: mapInstalled ?? this.mapInstalled,
    routingInstalled: routingInstalled ?? this.routingInstalled,
    bytes: bytes ?? this.bytes,
    downloadedAt: downloadedAt ?? this.downloadedAt,
    verifiedAt: verifiedAt.present ? verifiedAt.value : this.verifiedAt,
    integrityProblem: integrityProblem.present
        ? integrityProblem.value
        : this.integrityProblem,
  );
  OfflineRegion copyWithCompanion(OfflineRegionsCompanion data) {
    return OfflineRegion(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      south: data.south.present ? data.south.value : this.south,
      west: data.west.present ? data.west.value : this.west,
      north: data.north.present ? data.north.value : this.north,
      east: data.east.present ? data.east.value : this.east,
      mapPackageVersion: data.mapPackageVersion.present
          ? data.mapPackageVersion.value
          : this.mapPackageVersion,
      routingPackageVersion: data.routingPackageVersion.present
          ? data.routingPackageVersion.value
          : this.routingPackageVersion,
      mapInstalled: data.mapInstalled.present
          ? data.mapInstalled.value
          : this.mapInstalled,
      routingInstalled: data.routingInstalled.present
          ? data.routingInstalled.value
          : this.routingInstalled,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
      downloadedAt: data.downloadedAt.present
          ? data.downloadedAt.value
          : this.downloadedAt,
      verifiedAt: data.verifiedAt.present
          ? data.verifiedAt.value
          : this.verifiedAt,
      integrityProblem: data.integrityProblem.present
          ? data.integrityProblem.value
          : this.integrityProblem,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OfflineRegion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('south: $south, ')
          ..write('west: $west, ')
          ..write('north: $north, ')
          ..write('east: $east, ')
          ..write('mapPackageVersion: $mapPackageVersion, ')
          ..write('routingPackageVersion: $routingPackageVersion, ')
          ..write('mapInstalled: $mapInstalled, ')
          ..write('routingInstalled: $routingInstalled, ')
          ..write('bytes: $bytes, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('verifiedAt: $verifiedAt, ')
          ..write('integrityProblem: $integrityProblem')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    south,
    west,
    north,
    east,
    mapPackageVersion,
    routingPackageVersion,
    mapInstalled,
    routingInstalled,
    bytes,
    downloadedAt,
    verifiedAt,
    integrityProblem,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OfflineRegion &&
          other.id == this.id &&
          other.name == this.name &&
          other.south == this.south &&
          other.west == this.west &&
          other.north == this.north &&
          other.east == this.east &&
          other.mapPackageVersion == this.mapPackageVersion &&
          other.routingPackageVersion == this.routingPackageVersion &&
          other.mapInstalled == this.mapInstalled &&
          other.routingInstalled == this.routingInstalled &&
          other.bytes == this.bytes &&
          other.downloadedAt == this.downloadedAt &&
          other.verifiedAt == this.verifiedAt &&
          other.integrityProblem == this.integrityProblem);
}

class OfflineRegionsCompanion extends UpdateCompanion<OfflineRegion> {
  final Value<String> id;
  final Value<String> name;
  final Value<double> south;
  final Value<double> west;
  final Value<double> north;
  final Value<double> east;
  final Value<String> mapPackageVersion;
  final Value<String> routingPackageVersion;
  final Value<bool> mapInstalled;
  final Value<bool> routingInstalled;
  final Value<int> bytes;
  final Value<DateTime> downloadedAt;
  final Value<DateTime?> verifiedAt;
  final Value<String?> integrityProblem;
  final Value<int> rowid;
  const OfflineRegionsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.south = const Value.absent(),
    this.west = const Value.absent(),
    this.north = const Value.absent(),
    this.east = const Value.absent(),
    this.mapPackageVersion = const Value.absent(),
    this.routingPackageVersion = const Value.absent(),
    this.mapInstalled = const Value.absent(),
    this.routingInstalled = const Value.absent(),
    this.bytes = const Value.absent(),
    this.downloadedAt = const Value.absent(),
    this.verifiedAt = const Value.absent(),
    this.integrityProblem = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OfflineRegionsCompanion.insert({
    required String id,
    required String name,
    required double south,
    required double west,
    required double north,
    required double east,
    required String mapPackageVersion,
    required String routingPackageVersion,
    required bool mapInstalled,
    required bool routingInstalled,
    required int bytes,
    required DateTime downloadedAt,
    this.verifiedAt = const Value.absent(),
    this.integrityProblem = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       south = Value(south),
       west = Value(west),
       north = Value(north),
       east = Value(east),
       mapPackageVersion = Value(mapPackageVersion),
       routingPackageVersion = Value(routingPackageVersion),
       mapInstalled = Value(mapInstalled),
       routingInstalled = Value(routingInstalled),
       bytes = Value(bytes),
       downloadedAt = Value(downloadedAt);
  static Insertable<OfflineRegion> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<double>? south,
    Expression<double>? west,
    Expression<double>? north,
    Expression<double>? east,
    Expression<String>? mapPackageVersion,
    Expression<String>? routingPackageVersion,
    Expression<bool>? mapInstalled,
    Expression<bool>? routingInstalled,
    Expression<int>? bytes,
    Expression<DateTime>? downloadedAt,
    Expression<DateTime>? verifiedAt,
    Expression<String>? integrityProblem,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (south != null) 'south': south,
      if (west != null) 'west': west,
      if (north != null) 'north': north,
      if (east != null) 'east': east,
      if (mapPackageVersion != null) 'map_package_version': mapPackageVersion,
      if (routingPackageVersion != null)
        'routing_package_version': routingPackageVersion,
      if (mapInstalled != null) 'map_installed': mapInstalled,
      if (routingInstalled != null) 'routing_installed': routingInstalled,
      if (bytes != null) 'bytes': bytes,
      if (downloadedAt != null) 'downloaded_at': downloadedAt,
      if (verifiedAt != null) 'verified_at': verifiedAt,
      if (integrityProblem != null) 'integrity_problem': integrityProblem,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OfflineRegionsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<double>? south,
    Value<double>? west,
    Value<double>? north,
    Value<double>? east,
    Value<String>? mapPackageVersion,
    Value<String>? routingPackageVersion,
    Value<bool>? mapInstalled,
    Value<bool>? routingInstalled,
    Value<int>? bytes,
    Value<DateTime>? downloadedAt,
    Value<DateTime?>? verifiedAt,
    Value<String?>? integrityProblem,
    Value<int>? rowid,
  }) {
    return OfflineRegionsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      south: south ?? this.south,
      west: west ?? this.west,
      north: north ?? this.north,
      east: east ?? this.east,
      mapPackageVersion: mapPackageVersion ?? this.mapPackageVersion,
      routingPackageVersion:
          routingPackageVersion ?? this.routingPackageVersion,
      mapInstalled: mapInstalled ?? this.mapInstalled,
      routingInstalled: routingInstalled ?? this.routingInstalled,
      bytes: bytes ?? this.bytes,
      downloadedAt: downloadedAt ?? this.downloadedAt,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      integrityProblem: integrityProblem ?? this.integrityProblem,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (south.present) {
      map['south'] = Variable<double>(south.value);
    }
    if (west.present) {
      map['west'] = Variable<double>(west.value);
    }
    if (north.present) {
      map['north'] = Variable<double>(north.value);
    }
    if (east.present) {
      map['east'] = Variable<double>(east.value);
    }
    if (mapPackageVersion.present) {
      map['map_package_version'] = Variable<String>(mapPackageVersion.value);
    }
    if (routingPackageVersion.present) {
      map['routing_package_version'] = Variable<String>(
        routingPackageVersion.value,
      );
    }
    if (mapInstalled.present) {
      map['map_installed'] = Variable<bool>(mapInstalled.value);
    }
    if (routingInstalled.present) {
      map['routing_installed'] = Variable<bool>(routingInstalled.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<int>(bytes.value);
    }
    if (downloadedAt.present) {
      map['downloaded_at'] = Variable<DateTime>(downloadedAt.value);
    }
    if (verifiedAt.present) {
      map['verified_at'] = Variable<DateTime>(verifiedAt.value);
    }
    if (integrityProblem.present) {
      map['integrity_problem'] = Variable<String>(integrityProblem.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OfflineRegionsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('south: $south, ')
          ..write('west: $west, ')
          ..write('north: $north, ')
          ..write('east: $east, ')
          ..write('mapPackageVersion: $mapPackageVersion, ')
          ..write('routingPackageVersion: $routingPackageVersion, ')
          ..write('mapInstalled: $mapInstalled, ')
          ..write('routingInstalled: $routingInstalled, ')
          ..write('bytes: $bytes, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('verifiedAt: $verifiedAt, ')
          ..write('integrityProblem: $integrityProblem, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$RsDatabase extends GeneratedDatabase {
  _$RsDatabase(QueryExecutor e) : super(e);
  $RsDatabaseManager get managers => $RsDatabaseManager(this);
  late final $VehiclesTable vehicles = $VehiclesTable(this);
  late final $DriveSessionsTable driveSessions = $DriveSessionsTable(this);
  late final $SamplesTable samples = $SamplesTable(this);
  late final $PerfRunsTable perfRuns = $PerfRunsTable(this);
  late final $DtcScansTable dtcScans = $DtcScansTable(this);
  late final $DtcEntriesTable dtcEntries = $DtcEntriesTable(this);
  late final $OfflineRegionsTable offlineRegions = $OfflineRegionsTable(this);
  late final Index sampleSessionPidT = Index(
    'sample_session_pid_t',
    'CREATE INDEX sample_session_pid_t ON samples (session_id, pid, t_ms)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    vehicles,
    driveSessions,
    samples,
    perfRuns,
    dtcScans,
    dtcEntries,
    offlineRegions,
    sampleSessionPidT,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'drive_sessions',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('samples', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'dtc_scans',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('dtc_entries', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$VehiclesTableCreateCompanionBuilder =
    VehiclesCompanion Function({
      Value<int> id,
      required String name,
      Value<int> redlineRpm,
      Value<int> shiftStartRpm,
      Value<String?> protocol,
      Value<String?> supportedPids,
    });
typedef $$VehiclesTableUpdateCompanionBuilder =
    VehiclesCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<int> redlineRpm,
      Value<int> shiftStartRpm,
      Value<String?> protocol,
      Value<String?> supportedPids,
    });

final class $$VehiclesTableReferences
    extends BaseReferences<_$RsDatabase, $VehiclesTable, Vehicle> {
  $$VehiclesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$DriveSessionsTable, List<DriveSession>>
  _driveSessionsRefsTable(_$RsDatabase db) => MultiTypedResultKey.fromTable(
    db.driveSessions,
    aliasName: 'vehicles__id__drive_sessions__vehicle_id',
  );

  $$DriveSessionsTableProcessedTableManager get driveSessionsRefs {
    final manager = $$DriveSessionsTableTableManager(
      $_db,
      $_db.driveSessions,
    ).filter((f) => f.vehicleId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_driveSessionsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PerfRunsTable, List<PerfRun>> _perfRunsRefsTable(
    _$RsDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.perfRuns,
    aliasName: 'vehicles__id__perf_runs__vehicle_id',
  );

  $$PerfRunsTableProcessedTableManager get perfRunsRefs {
    final manager = $$PerfRunsTableTableManager(
      $_db,
      $_db.perfRuns,
    ).filter((f) => f.vehicleId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_perfRunsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$DtcScansTable, List<DtcScan>> _dtcScansRefsTable(
    _$RsDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.dtcScans,
    aliasName: 'vehicles__id__dtc_scans__vehicle_id',
  );

  $$DtcScansTableProcessedTableManager get dtcScansRefs {
    final manager = $$DtcScansTableTableManager(
      $_db,
      $_db.dtcScans,
    ).filter((f) => f.vehicleId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_dtcScansRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$VehiclesTableFilterComposer
    extends Composer<_$RsDatabase, $VehiclesTable> {
  $$VehiclesTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get redlineRpm => $composableBuilder(
    column: $table.redlineRpm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get shiftStartRpm => $composableBuilder(
    column: $table.shiftStartRpm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get protocol => $composableBuilder(
    column: $table.protocol,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get supportedPids => $composableBuilder(
    column: $table.supportedPids,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> driveSessionsRefs(
    Expression<bool> Function($$DriveSessionsTableFilterComposer f) f,
  ) {
    final $$DriveSessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.driveSessions,
      getReferencedColumn: (t) => t.vehicleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DriveSessionsTableFilterComposer(
            $db: $db,
            $table: $db.driveSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> perfRunsRefs(
    Expression<bool> Function($$PerfRunsTableFilterComposer f) f,
  ) {
    final $$PerfRunsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.perfRuns,
      getReferencedColumn: (t) => t.vehicleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PerfRunsTableFilterComposer(
            $db: $db,
            $table: $db.perfRuns,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> dtcScansRefs(
    Expression<bool> Function($$DtcScansTableFilterComposer f) f,
  ) {
    final $$DtcScansTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.dtcScans,
      getReferencedColumn: (t) => t.vehicleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DtcScansTableFilterComposer(
            $db: $db,
            $table: $db.dtcScans,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$VehiclesTableOrderingComposer
    extends Composer<_$RsDatabase, $VehiclesTable> {
  $$VehiclesTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get redlineRpm => $composableBuilder(
    column: $table.redlineRpm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get shiftStartRpm => $composableBuilder(
    column: $table.shiftStartRpm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get protocol => $composableBuilder(
    column: $table.protocol,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get supportedPids => $composableBuilder(
    column: $table.supportedPids,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VehiclesTableAnnotationComposer
    extends Composer<_$RsDatabase, $VehiclesTable> {
  $$VehiclesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get redlineRpm => $composableBuilder(
    column: $table.redlineRpm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get shiftStartRpm => $composableBuilder(
    column: $table.shiftStartRpm,
    builder: (column) => column,
  );

  GeneratedColumn<String> get protocol =>
      $composableBuilder(column: $table.protocol, builder: (column) => column);

  GeneratedColumn<String> get supportedPids => $composableBuilder(
    column: $table.supportedPids,
    builder: (column) => column,
  );

  Expression<T> driveSessionsRefs<T extends Object>(
    Expression<T> Function($$DriveSessionsTableAnnotationComposer a) f,
  ) {
    final $$DriveSessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.driveSessions,
      getReferencedColumn: (t) => t.vehicleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DriveSessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.driveSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> perfRunsRefs<T extends Object>(
    Expression<T> Function($$PerfRunsTableAnnotationComposer a) f,
  ) {
    final $$PerfRunsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.perfRuns,
      getReferencedColumn: (t) => t.vehicleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PerfRunsTableAnnotationComposer(
            $db: $db,
            $table: $db.perfRuns,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> dtcScansRefs<T extends Object>(
    Expression<T> Function($$DtcScansTableAnnotationComposer a) f,
  ) {
    final $$DtcScansTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.dtcScans,
      getReferencedColumn: (t) => t.vehicleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DtcScansTableAnnotationComposer(
            $db: $db,
            $table: $db.dtcScans,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$VehiclesTableTableManager
    extends
        RootTableManager<
          _$RsDatabase,
          $VehiclesTable,
          Vehicle,
          $$VehiclesTableFilterComposer,
          $$VehiclesTableOrderingComposer,
          $$VehiclesTableAnnotationComposer,
          $$VehiclesTableCreateCompanionBuilder,
          $$VehiclesTableUpdateCompanionBuilder,
          (Vehicle, $$VehiclesTableReferences),
          Vehicle,
          PrefetchHooks Function({
            bool driveSessionsRefs,
            bool perfRunsRefs,
            bool dtcScansRefs,
          })
        > {
  $$VehiclesTableTableManager(_$RsDatabase db, $VehiclesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VehiclesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VehiclesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VehiclesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> redlineRpm = const Value.absent(),
                Value<int> shiftStartRpm = const Value.absent(),
                Value<String?> protocol = const Value.absent(),
                Value<String?> supportedPids = const Value.absent(),
              }) => VehiclesCompanion(
                id: id,
                name: name,
                redlineRpm: redlineRpm,
                shiftStartRpm: shiftStartRpm,
                protocol: protocol,
                supportedPids: supportedPids,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<int> redlineRpm = const Value.absent(),
                Value<int> shiftStartRpm = const Value.absent(),
                Value<String?> protocol = const Value.absent(),
                Value<String?> supportedPids = const Value.absent(),
              }) => VehiclesCompanion.insert(
                id: id,
                name: name,
                redlineRpm: redlineRpm,
                shiftStartRpm: shiftStartRpm,
                protocol: protocol,
                supportedPids: supportedPids,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$VehiclesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                driveSessionsRefs = false,
                perfRunsRefs = false,
                dtcScansRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (driveSessionsRefs) db.driveSessions,
                    if (perfRunsRefs) db.perfRuns,
                    if (dtcScansRefs) db.dtcScans,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (driveSessionsRefs)
                        await $_getPrefetchedData<
                          Vehicle,
                          $VehiclesTable,
                          DriveSession
                        >(
                          currentTable: table,
                          referencedTable: $$VehiclesTableReferences
                              ._driveSessionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$VehiclesTableReferences(
                                db,
                                table,
                                p0,
                              ).driveSessionsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.vehicleId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (perfRunsRefs)
                        await $_getPrefetchedData<
                          Vehicle,
                          $VehiclesTable,
                          PerfRun
                        >(
                          currentTable: table,
                          referencedTable: $$VehiclesTableReferences
                              ._perfRunsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$VehiclesTableReferences(
                                db,
                                table,
                                p0,
                              ).perfRunsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.vehicleId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (dtcScansRefs)
                        await $_getPrefetchedData<
                          Vehicle,
                          $VehiclesTable,
                          DtcScan
                        >(
                          currentTable: table,
                          referencedTable: $$VehiclesTableReferences
                              ._dtcScansRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$VehiclesTableReferences(
                                db,
                                table,
                                p0,
                              ).dtcScansRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.vehicleId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$VehiclesTableProcessedTableManager =
    ProcessedTableManager<
      _$RsDatabase,
      $VehiclesTable,
      Vehicle,
      $$VehiclesTableFilterComposer,
      $$VehiclesTableOrderingComposer,
      $$VehiclesTableAnnotationComposer,
      $$VehiclesTableCreateCompanionBuilder,
      $$VehiclesTableUpdateCompanionBuilder,
      (Vehicle, $$VehiclesTableReferences),
      Vehicle,
      PrefetchHooks Function({
        bool driveSessionsRefs,
        bool perfRunsRefs,
        bool dtcScansRefs,
      })
    >;
typedef $$DriveSessionsTableCreateCompanionBuilder =
    DriveSessionsCompanion Function({
      Value<int> id,
      required int vehicleId,
      required DateTime startedAt,
      Value<DateTime?> endedAt,
      Value<String> kind,
    });
typedef $$DriveSessionsTableUpdateCompanionBuilder =
    DriveSessionsCompanion Function({
      Value<int> id,
      Value<int> vehicleId,
      Value<DateTime> startedAt,
      Value<DateTime?> endedAt,
      Value<String> kind,
    });

final class $$DriveSessionsTableReferences
    extends BaseReferences<_$RsDatabase, $DriveSessionsTable, DriveSession> {
  $$DriveSessionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $VehiclesTable _vehicleIdTable(_$RsDatabase db) =>
      db.vehicles.createAlias('drive_sessions__vehicle_id__vehicles__id');

  $$VehiclesTableProcessedTableManager get vehicleId {
    final $_column = $_itemColumn<int>('vehicle_id')!;

    final manager = $$VehiclesTableTableManager(
      $_db,
      $_db.vehicles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_vehicleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$SamplesTable, List<Sample>> _samplesRefsTable(
    _$RsDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.samples,
    aliasName: 'drive_sessions__id__samples__session_id',
  );

  $$SamplesTableProcessedTableManager get samplesRefs {
    final manager = $$SamplesTableTableManager(
      $_db,
      $_db.samples,
    ).filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_samplesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$DriveSessionsTableFilterComposer
    extends Composer<_$RsDatabase, $DriveSessionsTable> {
  $$DriveSessionsTableFilterComposer({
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

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  $$VehiclesTableFilterComposer get vehicleId {
    final $$VehiclesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.vehicleId,
      referencedTable: $db.vehicles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VehiclesTableFilterComposer(
            $db: $db,
            $table: $db.vehicles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> samplesRefs(
    Expression<bool> Function($$SamplesTableFilterComposer f) f,
  ) {
    final $$SamplesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.samples,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SamplesTableFilterComposer(
            $db: $db,
            $table: $db.samples,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DriveSessionsTableOrderingComposer
    extends Composer<_$RsDatabase, $DriveSessionsTable> {
  $$DriveSessionsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  $$VehiclesTableOrderingComposer get vehicleId {
    final $$VehiclesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.vehicleId,
      referencedTable: $db.vehicles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VehiclesTableOrderingComposer(
            $db: $db,
            $table: $db.vehicles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DriveSessionsTableAnnotationComposer
    extends Composer<_$RsDatabase, $DriveSessionsTable> {
  $$DriveSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  $$VehiclesTableAnnotationComposer get vehicleId {
    final $$VehiclesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.vehicleId,
      referencedTable: $db.vehicles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VehiclesTableAnnotationComposer(
            $db: $db,
            $table: $db.vehicles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> samplesRefs<T extends Object>(
    Expression<T> Function($$SamplesTableAnnotationComposer a) f,
  ) {
    final $$SamplesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.samples,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SamplesTableAnnotationComposer(
            $db: $db,
            $table: $db.samples,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DriveSessionsTableTableManager
    extends
        RootTableManager<
          _$RsDatabase,
          $DriveSessionsTable,
          DriveSession,
          $$DriveSessionsTableFilterComposer,
          $$DriveSessionsTableOrderingComposer,
          $$DriveSessionsTableAnnotationComposer,
          $$DriveSessionsTableCreateCompanionBuilder,
          $$DriveSessionsTableUpdateCompanionBuilder,
          (DriveSession, $$DriveSessionsTableReferences),
          DriveSession,
          PrefetchHooks Function({bool vehicleId, bool samplesRefs})
        > {
  $$DriveSessionsTableTableManager(_$RsDatabase db, $DriveSessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DriveSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DriveSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DriveSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> vehicleId = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<String> kind = const Value.absent(),
              }) => DriveSessionsCompanion(
                id: id,
                vehicleId: vehicleId,
                startedAt: startedAt,
                endedAt: endedAt,
                kind: kind,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int vehicleId,
                required DateTime startedAt,
                Value<DateTime?> endedAt = const Value.absent(),
                Value<String> kind = const Value.absent(),
              }) => DriveSessionsCompanion.insert(
                id: id,
                vehicleId: vehicleId,
                startedAt: startedAt,
                endedAt: endedAt,
                kind: kind,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$DriveSessionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({vehicleId = false, samplesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (samplesRefs) db.samples],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (vehicleId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.vehicleId,
                                referencedTable: $$DriveSessionsTableReferences
                                    ._vehicleIdTable(db),
                                referencedColumn: $$DriveSessionsTableReferences
                                    ._vehicleIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (samplesRefs)
                    await $_getPrefetchedData<
                      DriveSession,
                      $DriveSessionsTable,
                      Sample
                    >(
                      currentTable: table,
                      referencedTable: $$DriveSessionsTableReferences
                          ._samplesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$DriveSessionsTableReferences(
                            db,
                            table,
                            p0,
                          ).samplesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.sessionId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$DriveSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$RsDatabase,
      $DriveSessionsTable,
      DriveSession,
      $$DriveSessionsTableFilterComposer,
      $$DriveSessionsTableOrderingComposer,
      $$DriveSessionsTableAnnotationComposer,
      $$DriveSessionsTableCreateCompanionBuilder,
      $$DriveSessionsTableUpdateCompanionBuilder,
      (DriveSession, $$DriveSessionsTableReferences),
      DriveSession,
      PrefetchHooks Function({bool vehicleId, bool samplesRefs})
    >;
typedef $$SamplesTableCreateCompanionBuilder =
    SamplesCompanion Function({
      required int sessionId,
      required String pid,
      required int tMs,
      required double value,
      Value<int> rowid,
    });
typedef $$SamplesTableUpdateCompanionBuilder =
    SamplesCompanion Function({
      Value<int> sessionId,
      Value<String> pid,
      Value<int> tMs,
      Value<double> value,
      Value<int> rowid,
    });

final class $$SamplesTableReferences
    extends BaseReferences<_$RsDatabase, $SamplesTable, Sample> {
  $$SamplesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DriveSessionsTable _sessionIdTable(_$RsDatabase db) =>
      db.driveSessions.createAlias('samples__session_id__drive_sessions__id');

  $$DriveSessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$DriveSessionsTableTableManager(
      $_db,
      $_db.driveSessions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SamplesTableFilterComposer
    extends Composer<_$RsDatabase, $SamplesTable> {
  $$SamplesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get pid => $composableBuilder(
    column: $table.pid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tMs => $composableBuilder(
    column: $table.tMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  $$DriveSessionsTableFilterComposer get sessionId {
    final $$DriveSessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.driveSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DriveSessionsTableFilterComposer(
            $db: $db,
            $table: $db.driveSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SamplesTableOrderingComposer
    extends Composer<_$RsDatabase, $SamplesTable> {
  $$SamplesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get pid => $composableBuilder(
    column: $table.pid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tMs => $composableBuilder(
    column: $table.tMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  $$DriveSessionsTableOrderingComposer get sessionId {
    final $$DriveSessionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.driveSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DriveSessionsTableOrderingComposer(
            $db: $db,
            $table: $db.driveSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SamplesTableAnnotationComposer
    extends Composer<_$RsDatabase, $SamplesTable> {
  $$SamplesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get pid =>
      $composableBuilder(column: $table.pid, builder: (column) => column);

  GeneratedColumn<int> get tMs =>
      $composableBuilder(column: $table.tMs, builder: (column) => column);

  GeneratedColumn<double> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  $$DriveSessionsTableAnnotationComposer get sessionId {
    final $$DriveSessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.driveSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DriveSessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.driveSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SamplesTableTableManager
    extends
        RootTableManager<
          _$RsDatabase,
          $SamplesTable,
          Sample,
          $$SamplesTableFilterComposer,
          $$SamplesTableOrderingComposer,
          $$SamplesTableAnnotationComposer,
          $$SamplesTableCreateCompanionBuilder,
          $$SamplesTableUpdateCompanionBuilder,
          (Sample, $$SamplesTableReferences),
          Sample,
          PrefetchHooks Function({bool sessionId})
        > {
  $$SamplesTableTableManager(_$RsDatabase db, $SamplesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SamplesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SamplesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SamplesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> sessionId = const Value.absent(),
                Value<String> pid = const Value.absent(),
                Value<int> tMs = const Value.absent(),
                Value<double> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SamplesCompanion(
                sessionId: sessionId,
                pid: pid,
                tMs: tMs,
                value: value,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int sessionId,
                required String pid,
                required int tMs,
                required double value,
                Value<int> rowid = const Value.absent(),
              }) => SamplesCompanion.insert(
                sessionId: sessionId,
                pid: pid,
                tMs: tMs,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SamplesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({sessionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (sessionId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.sessionId,
                                referencedTable: $$SamplesTableReferences
                                    ._sessionIdTable(db),
                                referencedColumn: $$SamplesTableReferences
                                    ._sessionIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SamplesTableProcessedTableManager =
    ProcessedTableManager<
      _$RsDatabase,
      $SamplesTable,
      Sample,
      $$SamplesTableFilterComposer,
      $$SamplesTableOrderingComposer,
      $$SamplesTableAnnotationComposer,
      $$SamplesTableCreateCompanionBuilder,
      $$SamplesTableUpdateCompanionBuilder,
      (Sample, $$SamplesTableReferences),
      Sample,
      PrefetchHooks Function({bool sessionId})
    >;
typedef $$PerfRunsTableCreateCompanionBuilder =
    PerfRunsCompanion Function({
      Value<int> id,
      required int vehicleId,
      required String kind,
      required DateTime at,
      required int durationMs,
      required double distanceM,
      required int precisionMs,
      Value<String> source,
    });
typedef $$PerfRunsTableUpdateCompanionBuilder =
    PerfRunsCompanion Function({
      Value<int> id,
      Value<int> vehicleId,
      Value<String> kind,
      Value<DateTime> at,
      Value<int> durationMs,
      Value<double> distanceM,
      Value<int> precisionMs,
      Value<String> source,
    });

final class $$PerfRunsTableReferences
    extends BaseReferences<_$RsDatabase, $PerfRunsTable, PerfRun> {
  $$PerfRunsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $VehiclesTable _vehicleIdTable(_$RsDatabase db) =>
      db.vehicles.createAlias('perf_runs__vehicle_id__vehicles__id');

  $$VehiclesTableProcessedTableManager get vehicleId {
    final $_column = $_itemColumn<int>('vehicle_id')!;

    final manager = $$VehiclesTableTableManager(
      $_db,
      $_db.vehicles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_vehicleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PerfRunsTableFilterComposer
    extends Composer<_$RsDatabase, $PerfRunsTable> {
  $$PerfRunsTableFilterComposer({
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

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get precisionMs => $composableBuilder(
    column: $table.precisionMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  $$VehiclesTableFilterComposer get vehicleId {
    final $$VehiclesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.vehicleId,
      referencedTable: $db.vehicles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VehiclesTableFilterComposer(
            $db: $db,
            $table: $db.vehicles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PerfRunsTableOrderingComposer
    extends Composer<_$RsDatabase, $PerfRunsTable> {
  $$PerfRunsTableOrderingComposer({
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

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get precisionMs => $composableBuilder(
    column: $table.precisionMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  $$VehiclesTableOrderingComposer get vehicleId {
    final $$VehiclesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.vehicleId,
      referencedTable: $db.vehicles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VehiclesTableOrderingComposer(
            $db: $db,
            $table: $db.vehicles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PerfRunsTableAnnotationComposer
    extends Composer<_$RsDatabase, $PerfRunsTable> {
  $$PerfRunsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<DateTime> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<double> get distanceM =>
      $composableBuilder(column: $table.distanceM, builder: (column) => column);

  GeneratedColumn<int> get precisionMs => $composableBuilder(
    column: $table.precisionMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  $$VehiclesTableAnnotationComposer get vehicleId {
    final $$VehiclesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.vehicleId,
      referencedTable: $db.vehicles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VehiclesTableAnnotationComposer(
            $db: $db,
            $table: $db.vehicles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PerfRunsTableTableManager
    extends
        RootTableManager<
          _$RsDatabase,
          $PerfRunsTable,
          PerfRun,
          $$PerfRunsTableFilterComposer,
          $$PerfRunsTableOrderingComposer,
          $$PerfRunsTableAnnotationComposer,
          $$PerfRunsTableCreateCompanionBuilder,
          $$PerfRunsTableUpdateCompanionBuilder,
          (PerfRun, $$PerfRunsTableReferences),
          PerfRun,
          PrefetchHooks Function({bool vehicleId})
        > {
  $$PerfRunsTableTableManager(_$RsDatabase db, $PerfRunsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PerfRunsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PerfRunsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PerfRunsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> vehicleId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<DateTime> at = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<double> distanceM = const Value.absent(),
                Value<int> precisionMs = const Value.absent(),
                Value<String> source = const Value.absent(),
              }) => PerfRunsCompanion(
                id: id,
                vehicleId: vehicleId,
                kind: kind,
                at: at,
                durationMs: durationMs,
                distanceM: distanceM,
                precisionMs: precisionMs,
                source: source,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int vehicleId,
                required String kind,
                required DateTime at,
                required int durationMs,
                required double distanceM,
                required int precisionMs,
                Value<String> source = const Value.absent(),
              }) => PerfRunsCompanion.insert(
                id: id,
                vehicleId: vehicleId,
                kind: kind,
                at: at,
                durationMs: durationMs,
                distanceM: distanceM,
                precisionMs: precisionMs,
                source: source,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$PerfRunsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({vehicleId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (vehicleId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.vehicleId,
                                referencedTable: $$PerfRunsTableReferences
                                    ._vehicleIdTable(db),
                                referencedColumn: $$PerfRunsTableReferences
                                    ._vehicleIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PerfRunsTableProcessedTableManager =
    ProcessedTableManager<
      _$RsDatabase,
      $PerfRunsTable,
      PerfRun,
      $$PerfRunsTableFilterComposer,
      $$PerfRunsTableOrderingComposer,
      $$PerfRunsTableAnnotationComposer,
      $$PerfRunsTableCreateCompanionBuilder,
      $$PerfRunsTableUpdateCompanionBuilder,
      (PerfRun, $$PerfRunsTableReferences),
      PerfRun,
      PrefetchHooks Function({bool vehicleId})
    >;
typedef $$DtcScansTableCreateCompanionBuilder =
    DtcScansCompanion Function({
      Value<int> id,
      required int vehicleId,
      required DateTime at,
      Value<bool?> milOn,
      required int count,
    });
typedef $$DtcScansTableUpdateCompanionBuilder =
    DtcScansCompanion Function({
      Value<int> id,
      Value<int> vehicleId,
      Value<DateTime> at,
      Value<bool?> milOn,
      Value<int> count,
    });

final class $$DtcScansTableReferences
    extends BaseReferences<_$RsDatabase, $DtcScansTable, DtcScan> {
  $$DtcScansTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $VehiclesTable _vehicleIdTable(_$RsDatabase db) =>
      db.vehicles.createAlias('dtc_scans__vehicle_id__vehicles__id');

  $$VehiclesTableProcessedTableManager get vehicleId {
    final $_column = $_itemColumn<int>('vehicle_id')!;

    final manager = $$VehiclesTableTableManager(
      $_db,
      $_db.vehicles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_vehicleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$DtcEntriesTable, List<DtcEntry>>
  _dtcEntriesRefsTable(_$RsDatabase db) => MultiTypedResultKey.fromTable(
    db.dtcEntries,
    aliasName: 'dtc_scans__id__dtc_entries__scan_id',
  );

  $$DtcEntriesTableProcessedTableManager get dtcEntriesRefs {
    final manager = $$DtcEntriesTableTableManager(
      $_db,
      $_db.dtcEntries,
    ).filter((f) => f.scanId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_dtcEntriesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$DtcScansTableFilterComposer
    extends Composer<_$RsDatabase, $DtcScansTable> {
  $$DtcScansTableFilterComposer({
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

  ColumnFilters<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get milOn => $composableBuilder(
    column: $table.milOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnFilters(column),
  );

  $$VehiclesTableFilterComposer get vehicleId {
    final $$VehiclesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.vehicleId,
      referencedTable: $db.vehicles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VehiclesTableFilterComposer(
            $db: $db,
            $table: $db.vehicles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> dtcEntriesRefs(
    Expression<bool> Function($$DtcEntriesTableFilterComposer f) f,
  ) {
    final $$DtcEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.dtcEntries,
      getReferencedColumn: (t) => t.scanId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DtcEntriesTableFilterComposer(
            $db: $db,
            $table: $db.dtcEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DtcScansTableOrderingComposer
    extends Composer<_$RsDatabase, $DtcScansTable> {
  $$DtcScansTableOrderingComposer({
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

  ColumnOrderings<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get milOn => $composableBuilder(
    column: $table.milOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnOrderings(column),
  );

  $$VehiclesTableOrderingComposer get vehicleId {
    final $$VehiclesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.vehicleId,
      referencedTable: $db.vehicles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VehiclesTableOrderingComposer(
            $db: $db,
            $table: $db.vehicles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DtcScansTableAnnotationComposer
    extends Composer<_$RsDatabase, $DtcScansTable> {
  $$DtcScansTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<bool> get milOn =>
      $composableBuilder(column: $table.milOn, builder: (column) => column);

  GeneratedColumn<int> get count =>
      $composableBuilder(column: $table.count, builder: (column) => column);

  $$VehiclesTableAnnotationComposer get vehicleId {
    final $$VehiclesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.vehicleId,
      referencedTable: $db.vehicles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VehiclesTableAnnotationComposer(
            $db: $db,
            $table: $db.vehicles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> dtcEntriesRefs<T extends Object>(
    Expression<T> Function($$DtcEntriesTableAnnotationComposer a) f,
  ) {
    final $$DtcEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.dtcEntries,
      getReferencedColumn: (t) => t.scanId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DtcEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.dtcEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DtcScansTableTableManager
    extends
        RootTableManager<
          _$RsDatabase,
          $DtcScansTable,
          DtcScan,
          $$DtcScansTableFilterComposer,
          $$DtcScansTableOrderingComposer,
          $$DtcScansTableAnnotationComposer,
          $$DtcScansTableCreateCompanionBuilder,
          $$DtcScansTableUpdateCompanionBuilder,
          (DtcScan, $$DtcScansTableReferences),
          DtcScan,
          PrefetchHooks Function({bool vehicleId, bool dtcEntriesRefs})
        > {
  $$DtcScansTableTableManager(_$RsDatabase db, $DtcScansTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DtcScansTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DtcScansTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DtcScansTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> vehicleId = const Value.absent(),
                Value<DateTime> at = const Value.absent(),
                Value<bool?> milOn = const Value.absent(),
                Value<int> count = const Value.absent(),
              }) => DtcScansCompanion(
                id: id,
                vehicleId: vehicleId,
                at: at,
                milOn: milOn,
                count: count,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int vehicleId,
                required DateTime at,
                Value<bool?> milOn = const Value.absent(),
                required int count,
              }) => DtcScansCompanion.insert(
                id: id,
                vehicleId: vehicleId,
                at: at,
                milOn: milOn,
                count: count,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$DtcScansTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({vehicleId = false, dtcEntriesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (dtcEntriesRefs) db.dtcEntries],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (vehicleId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.vehicleId,
                                referencedTable: $$DtcScansTableReferences
                                    ._vehicleIdTable(db),
                                referencedColumn: $$DtcScansTableReferences
                                    ._vehicleIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (dtcEntriesRefs)
                    await $_getPrefetchedData<
                      DtcScan,
                      $DtcScansTable,
                      DtcEntry
                    >(
                      currentTable: table,
                      referencedTable: $$DtcScansTableReferences
                          ._dtcEntriesRefsTable(db),
                      managerFromTypedResult: (p0) => $$DtcScansTableReferences(
                        db,
                        table,
                        p0,
                      ).dtcEntriesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.scanId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$DtcScansTableProcessedTableManager =
    ProcessedTableManager<
      _$RsDatabase,
      $DtcScansTable,
      DtcScan,
      $$DtcScansTableFilterComposer,
      $$DtcScansTableOrderingComposer,
      $$DtcScansTableAnnotationComposer,
      $$DtcScansTableCreateCompanionBuilder,
      $$DtcScansTableUpdateCompanionBuilder,
      (DtcScan, $$DtcScansTableReferences),
      DtcScan,
      PrefetchHooks Function({bool vehicleId, bool dtcEntriesRefs})
    >;
typedef $$DtcEntriesTableCreateCompanionBuilder =
    DtcEntriesCompanion Function({
      required int scanId,
      required String code,
      required String status,
      Value<int> rowid,
    });
typedef $$DtcEntriesTableUpdateCompanionBuilder =
    DtcEntriesCompanion Function({
      Value<int> scanId,
      Value<String> code,
      Value<String> status,
      Value<int> rowid,
    });

final class $$DtcEntriesTableReferences
    extends BaseReferences<_$RsDatabase, $DtcEntriesTable, DtcEntry> {
  $$DtcEntriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DtcScansTable _scanIdTable(_$RsDatabase db) =>
      db.dtcScans.createAlias('dtc_entries__scan_id__dtc_scans__id');

  $$DtcScansTableProcessedTableManager get scanId {
    final $_column = $_itemColumn<int>('scan_id')!;

    final manager = $$DtcScansTableTableManager(
      $_db,
      $_db.dtcScans,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_scanIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$DtcEntriesTableFilterComposer
    extends Composer<_$RsDatabase, $DtcEntriesTable> {
  $$DtcEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  $$DtcScansTableFilterComposer get scanId {
    final $$DtcScansTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.scanId,
      referencedTable: $db.dtcScans,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DtcScansTableFilterComposer(
            $db: $db,
            $table: $db.dtcScans,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DtcEntriesTableOrderingComposer
    extends Composer<_$RsDatabase, $DtcEntriesTable> {
  $$DtcEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  $$DtcScansTableOrderingComposer get scanId {
    final $$DtcScansTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.scanId,
      referencedTable: $db.dtcScans,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DtcScansTableOrderingComposer(
            $db: $db,
            $table: $db.dtcScans,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DtcEntriesTableAnnotationComposer
    extends Composer<_$RsDatabase, $DtcEntriesTable> {
  $$DtcEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  $$DtcScansTableAnnotationComposer get scanId {
    final $$DtcScansTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.scanId,
      referencedTable: $db.dtcScans,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DtcScansTableAnnotationComposer(
            $db: $db,
            $table: $db.dtcScans,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DtcEntriesTableTableManager
    extends
        RootTableManager<
          _$RsDatabase,
          $DtcEntriesTable,
          DtcEntry,
          $$DtcEntriesTableFilterComposer,
          $$DtcEntriesTableOrderingComposer,
          $$DtcEntriesTableAnnotationComposer,
          $$DtcEntriesTableCreateCompanionBuilder,
          $$DtcEntriesTableUpdateCompanionBuilder,
          (DtcEntry, $$DtcEntriesTableReferences),
          DtcEntry,
          PrefetchHooks Function({bool scanId})
        > {
  $$DtcEntriesTableTableManager(_$RsDatabase db, $DtcEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DtcEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DtcEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DtcEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> scanId = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DtcEntriesCompanion(
                scanId: scanId,
                code: code,
                status: status,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int scanId,
                required String code,
                required String status,
                Value<int> rowid = const Value.absent(),
              }) => DtcEntriesCompanion.insert(
                scanId: scanId,
                code: code,
                status: status,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$DtcEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({scanId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (scanId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.scanId,
                                referencedTable: $$DtcEntriesTableReferences
                                    ._scanIdTable(db),
                                referencedColumn: $$DtcEntriesTableReferences
                                    ._scanIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$DtcEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$RsDatabase,
      $DtcEntriesTable,
      DtcEntry,
      $$DtcEntriesTableFilterComposer,
      $$DtcEntriesTableOrderingComposer,
      $$DtcEntriesTableAnnotationComposer,
      $$DtcEntriesTableCreateCompanionBuilder,
      $$DtcEntriesTableUpdateCompanionBuilder,
      (DtcEntry, $$DtcEntriesTableReferences),
      DtcEntry,
      PrefetchHooks Function({bool scanId})
    >;
typedef $$OfflineRegionsTableCreateCompanionBuilder =
    OfflineRegionsCompanion Function({
      required String id,
      required String name,
      required double south,
      required double west,
      required double north,
      required double east,
      required String mapPackageVersion,
      required String routingPackageVersion,
      required bool mapInstalled,
      required bool routingInstalled,
      required int bytes,
      required DateTime downloadedAt,
      Value<DateTime?> verifiedAt,
      Value<String?> integrityProblem,
      Value<int> rowid,
    });
typedef $$OfflineRegionsTableUpdateCompanionBuilder =
    OfflineRegionsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<double> south,
      Value<double> west,
      Value<double> north,
      Value<double> east,
      Value<String> mapPackageVersion,
      Value<String> routingPackageVersion,
      Value<bool> mapInstalled,
      Value<bool> routingInstalled,
      Value<int> bytes,
      Value<DateTime> downloadedAt,
      Value<DateTime?> verifiedAt,
      Value<String?> integrityProblem,
      Value<int> rowid,
    });

class $$OfflineRegionsTableFilterComposer
    extends Composer<_$RsDatabase, $OfflineRegionsTable> {
  $$OfflineRegionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get south => $composableBuilder(
    column: $table.south,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get west => $composableBuilder(
    column: $table.west,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get north => $composableBuilder(
    column: $table.north,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get east => $composableBuilder(
    column: $table.east,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mapPackageVersion => $composableBuilder(
    column: $table.mapPackageVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get routingPackageVersion => $composableBuilder(
    column: $table.routingPackageVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get mapInstalled => $composableBuilder(
    column: $table.mapInstalled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get routingInstalled => $composableBuilder(
    column: $table.routingInstalled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get verifiedAt => $composableBuilder(
    column: $table.verifiedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get integrityProblem => $composableBuilder(
    column: $table.integrityProblem,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OfflineRegionsTableOrderingComposer
    extends Composer<_$RsDatabase, $OfflineRegionsTable> {
  $$OfflineRegionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get south => $composableBuilder(
    column: $table.south,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get west => $composableBuilder(
    column: $table.west,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get north => $composableBuilder(
    column: $table.north,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get east => $composableBuilder(
    column: $table.east,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mapPackageVersion => $composableBuilder(
    column: $table.mapPackageVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get routingPackageVersion => $composableBuilder(
    column: $table.routingPackageVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get mapInstalled => $composableBuilder(
    column: $table.mapInstalled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get routingInstalled => $composableBuilder(
    column: $table.routingInstalled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get verifiedAt => $composableBuilder(
    column: $table.verifiedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get integrityProblem => $composableBuilder(
    column: $table.integrityProblem,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OfflineRegionsTableAnnotationComposer
    extends Composer<_$RsDatabase, $OfflineRegionsTable> {
  $$OfflineRegionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<double> get south =>
      $composableBuilder(column: $table.south, builder: (column) => column);

  GeneratedColumn<double> get west =>
      $composableBuilder(column: $table.west, builder: (column) => column);

  GeneratedColumn<double> get north =>
      $composableBuilder(column: $table.north, builder: (column) => column);

  GeneratedColumn<double> get east =>
      $composableBuilder(column: $table.east, builder: (column) => column);

  GeneratedColumn<String> get mapPackageVersion => $composableBuilder(
    column: $table.mapPackageVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get routingPackageVersion => $composableBuilder(
    column: $table.routingPackageVersion,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get mapInstalled => $composableBuilder(
    column: $table.mapInstalled,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get routingInstalled => $composableBuilder(
    column: $table.routingInstalled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);

  GeneratedColumn<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get verifiedAt => $composableBuilder(
    column: $table.verifiedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get integrityProblem => $composableBuilder(
    column: $table.integrityProblem,
    builder: (column) => column,
  );
}

class $$OfflineRegionsTableTableManager
    extends
        RootTableManager<
          _$RsDatabase,
          $OfflineRegionsTable,
          OfflineRegion,
          $$OfflineRegionsTableFilterComposer,
          $$OfflineRegionsTableOrderingComposer,
          $$OfflineRegionsTableAnnotationComposer,
          $$OfflineRegionsTableCreateCompanionBuilder,
          $$OfflineRegionsTableUpdateCompanionBuilder,
          (
            OfflineRegion,
            BaseReferences<_$RsDatabase, $OfflineRegionsTable, OfflineRegion>,
          ),
          OfflineRegion,
          PrefetchHooks Function()
        > {
  $$OfflineRegionsTableTableManager(_$RsDatabase db, $OfflineRegionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OfflineRegionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OfflineRegionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OfflineRegionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<double> south = const Value.absent(),
                Value<double> west = const Value.absent(),
                Value<double> north = const Value.absent(),
                Value<double> east = const Value.absent(),
                Value<String> mapPackageVersion = const Value.absent(),
                Value<String> routingPackageVersion = const Value.absent(),
                Value<bool> mapInstalled = const Value.absent(),
                Value<bool> routingInstalled = const Value.absent(),
                Value<int> bytes = const Value.absent(),
                Value<DateTime> downloadedAt = const Value.absent(),
                Value<DateTime?> verifiedAt = const Value.absent(),
                Value<String?> integrityProblem = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OfflineRegionsCompanion(
                id: id,
                name: name,
                south: south,
                west: west,
                north: north,
                east: east,
                mapPackageVersion: mapPackageVersion,
                routingPackageVersion: routingPackageVersion,
                mapInstalled: mapInstalled,
                routingInstalled: routingInstalled,
                bytes: bytes,
                downloadedAt: downloadedAt,
                verifiedAt: verifiedAt,
                integrityProblem: integrityProblem,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required double south,
                required double west,
                required double north,
                required double east,
                required String mapPackageVersion,
                required String routingPackageVersion,
                required bool mapInstalled,
                required bool routingInstalled,
                required int bytes,
                required DateTime downloadedAt,
                Value<DateTime?> verifiedAt = const Value.absent(),
                Value<String?> integrityProblem = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OfflineRegionsCompanion.insert(
                id: id,
                name: name,
                south: south,
                west: west,
                north: north,
                east: east,
                mapPackageVersion: mapPackageVersion,
                routingPackageVersion: routingPackageVersion,
                mapInstalled: mapInstalled,
                routingInstalled: routingInstalled,
                bytes: bytes,
                downloadedAt: downloadedAt,
                verifiedAt: verifiedAt,
                integrityProblem: integrityProblem,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OfflineRegionsTableProcessedTableManager =
    ProcessedTableManager<
      _$RsDatabase,
      $OfflineRegionsTable,
      OfflineRegion,
      $$OfflineRegionsTableFilterComposer,
      $$OfflineRegionsTableOrderingComposer,
      $$OfflineRegionsTableAnnotationComposer,
      $$OfflineRegionsTableCreateCompanionBuilder,
      $$OfflineRegionsTableUpdateCompanionBuilder,
      (
        OfflineRegion,
        BaseReferences<_$RsDatabase, $OfflineRegionsTable, OfflineRegion>,
      ),
      OfflineRegion,
      PrefetchHooks Function()
    >;

class $RsDatabaseManager {
  final _$RsDatabase _db;
  $RsDatabaseManager(this._db);
  $$VehiclesTableTableManager get vehicles =>
      $$VehiclesTableTableManager(_db, _db.vehicles);
  $$DriveSessionsTableTableManager get driveSessions =>
      $$DriveSessionsTableTableManager(_db, _db.driveSessions);
  $$SamplesTableTableManager get samples =>
      $$SamplesTableTableManager(_db, _db.samples);
  $$PerfRunsTableTableManager get perfRuns =>
      $$PerfRunsTableTableManager(_db, _db.perfRuns);
  $$DtcScansTableTableManager get dtcScans =>
      $$DtcScansTableTableManager(_db, _db.dtcScans);
  $$DtcEntriesTableTableManager get dtcEntries =>
      $$DtcEntriesTableTableManager(_db, _db.dtcEntries);
  $$OfflineRegionsTableTableManager get offlineRegions =>
      $$OfflineRegionsTableTableManager(_db, _db.offlineRegions);
}
