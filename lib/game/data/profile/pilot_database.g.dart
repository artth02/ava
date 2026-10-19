// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pilot_database.dart';

// ignore_for_file: type=lint
class $OwnedShipsTable extends OwnedShips
    with TableInfo<$OwnedShipsTable, OwnedShipRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OwnedShipsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _shipIdMeta = const VerificationMeta('shipId');
  @override
  late final GeneratedColumn<String> shipId = GeneratedColumn<String>(
    'ship_id',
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
  static const VerificationMeta _nicknameMeta = const VerificationMeta(
    'nickname',
  );
  @override
  late final GeneratedColumn<String> nickname = GeneratedColumn<String>(
    'nickname',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    shipId,
    name,
    nickname,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'owned_ships';
  @override
  VerificationContext validateIntegrity(
    Insertable<OwnedShipRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('ship_id')) {
      context.handle(
        _shipIdMeta,
        shipId.isAcceptableOrUnknown(data['ship_id']!, _shipIdMeta),
      );
    } else if (isInserting) {
      context.missing(_shipIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('nickname')) {
      context.handle(
        _nicknameMeta,
        nickname.isAcceptableOrUnknown(data['nickname']!, _nicknameMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OwnedShipRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OwnedShipRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      shipId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ship_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      nickname: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nickname'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $OwnedShipsTable createAlias(String alias) {
    return $OwnedShipsTable(attachedDatabase, alias);
  }
}

class OwnedShipRow extends DataClass implements Insertable<OwnedShipRow> {
  final String id;
  final String shipId;
  final String name;
  final String? nickname;
  final DateTime createdAt;
  final DateTime updatedAt;
  const OwnedShipRow({
    required this.id,
    required this.shipId,
    required this.name,
    this.nickname,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['ship_id'] = Variable<String>(shipId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || nickname != null) {
      map['nickname'] = Variable<String>(nickname);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  OwnedShipsCompanion toCompanion(bool nullToAbsent) {
    return OwnedShipsCompanion(
      id: Value(id),
      shipId: Value(shipId),
      name: Value(name),
      nickname: nickname == null && nullToAbsent
          ? const Value.absent()
          : Value(nickname),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory OwnedShipRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OwnedShipRow(
      id: serializer.fromJson<String>(json['id']),
      shipId: serializer.fromJson<String>(json['shipId']),
      name: serializer.fromJson<String>(json['name']),
      nickname: serializer.fromJson<String?>(json['nickname']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'shipId': serializer.toJson<String>(shipId),
      'name': serializer.toJson<String>(name),
      'nickname': serializer.toJson<String?>(nickname),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  OwnedShipRow copyWith({
    String? id,
    String? shipId,
    String? name,
    Value<String?> nickname = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => OwnedShipRow(
    id: id ?? this.id,
    shipId: shipId ?? this.shipId,
    name: name ?? this.name,
    nickname: nickname.present ? nickname.value : this.nickname,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  OwnedShipRow copyWithCompanion(OwnedShipsCompanion data) {
    return OwnedShipRow(
      id: data.id.present ? data.id.value : this.id,
      shipId: data.shipId.present ? data.shipId.value : this.shipId,
      name: data.name.present ? data.name.value : this.name,
      nickname: data.nickname.present ? data.nickname.value : this.nickname,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OwnedShipRow(')
          ..write('id: $id, ')
          ..write('shipId: $shipId, ')
          ..write('name: $name, ')
          ..write('nickname: $nickname, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, shipId, name, nickname, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OwnedShipRow &&
          other.id == this.id &&
          other.shipId == this.shipId &&
          other.name == this.name &&
          other.nickname == this.nickname &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class OwnedShipsCompanion extends UpdateCompanion<OwnedShipRow> {
  final Value<String> id;
  final Value<String> shipId;
  final Value<String> name;
  final Value<String?> nickname;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const OwnedShipsCompanion({
    this.id = const Value.absent(),
    this.shipId = const Value.absent(),
    this.name = const Value.absent(),
    this.nickname = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OwnedShipsCompanion.insert({
    required String id,
    required String shipId,
    required String name,
    this.nickname = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       shipId = Value(shipId),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<OwnedShipRow> custom({
    Expression<String>? id,
    Expression<String>? shipId,
    Expression<String>? name,
    Expression<String>? nickname,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (shipId != null) 'ship_id': shipId,
      if (name != null) 'name': name,
      if (nickname != null) 'nickname': nickname,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OwnedShipsCompanion copyWith({
    Value<String>? id,
    Value<String>? shipId,
    Value<String>? name,
    Value<String?>? nickname,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return OwnedShipsCompanion(
      id: id ?? this.id,
      shipId: shipId ?? this.shipId,
      name: name ?? this.name,
      nickname: nickname ?? this.nickname,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (shipId.present) {
      map['ship_id'] = Variable<String>(shipId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (nickname.present) {
      map['nickname'] = Variable<String>(nickname.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OwnedShipsCompanion(')
          ..write('id: $id, ')
          ..write('shipId: $shipId, ')
          ..write('name: $name, ')
          ..write('nickname: $nickname, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FittingsTable extends Fittings
    with TableInfo<$FittingsTable, FittingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FittingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ownedShipIdMeta = const VerificationMeta(
    'ownedShipId',
  );
  @override
  late final GeneratedColumn<String> ownedShipId = GeneratedColumn<String>(
    'owned_ship_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _portPathMeta = const VerificationMeta(
    'portPath',
  );
  @override
  late final GeneratedColumn<String> portPath = GeneratedColumn<String>(
    'port_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemNameMeta = const VerificationMeta(
    'itemName',
  );
  @override
  late final GeneratedColumn<String> itemName = GeneratedColumn<String>(
    'item_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    ownedShipId,
    portPath,
    itemId,
    itemName,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fittings';
  @override
  VerificationContext validateIntegrity(
    Insertable<FittingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('owned_ship_id')) {
      context.handle(
        _ownedShipIdMeta,
        ownedShipId.isAcceptableOrUnknown(
          data['owned_ship_id']!,
          _ownedShipIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ownedShipIdMeta);
    }
    if (data.containsKey('port_path')) {
      context.handle(
        _portPathMeta,
        portPath.isAcceptableOrUnknown(data['port_path']!, _portPathMeta),
      );
    } else if (isInserting) {
      context.missing(_portPathMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('item_name')) {
      context.handle(
        _itemNameMeta,
        itemName.isAcceptableOrUnknown(data['item_name']!, _itemNameMeta),
      );
    } else if (isInserting) {
      context.missing(_itemNameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ownedShipId, portPath};
  @override
  FittingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FittingRow(
      ownedShipId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owned_ship_id'],
      )!,
      portPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}port_path'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      itemName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $FittingsTable createAlias(String alias) {
    return $FittingsTable(attachedDatabase, alias);
  }
}

class FittingRow extends DataClass implements Insertable<FittingRow> {
  final String ownedShipId;
  final String portPath;
  final String itemId;
  final String itemName;
  final DateTime createdAt;
  final DateTime updatedAt;
  const FittingRow({
    required this.ownedShipId,
    required this.portPath,
    required this.itemId,
    required this.itemName,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['owned_ship_id'] = Variable<String>(ownedShipId);
    map['port_path'] = Variable<String>(portPath);
    map['item_id'] = Variable<String>(itemId);
    map['item_name'] = Variable<String>(itemName);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  FittingsCompanion toCompanion(bool nullToAbsent) {
    return FittingsCompanion(
      ownedShipId: Value(ownedShipId),
      portPath: Value(portPath),
      itemId: Value(itemId),
      itemName: Value(itemName),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory FittingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FittingRow(
      ownedShipId: serializer.fromJson<String>(json['ownedShipId']),
      portPath: serializer.fromJson<String>(json['portPath']),
      itemId: serializer.fromJson<String>(json['itemId']),
      itemName: serializer.fromJson<String>(json['itemName']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ownedShipId': serializer.toJson<String>(ownedShipId),
      'portPath': serializer.toJson<String>(portPath),
      'itemId': serializer.toJson<String>(itemId),
      'itemName': serializer.toJson<String>(itemName),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  FittingRow copyWith({
    String? ownedShipId,
    String? portPath,
    String? itemId,
    String? itemName,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => FittingRow(
    ownedShipId: ownedShipId ?? this.ownedShipId,
    portPath: portPath ?? this.portPath,
    itemId: itemId ?? this.itemId,
    itemName: itemName ?? this.itemName,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  FittingRow copyWithCompanion(FittingsCompanion data) {
    return FittingRow(
      ownedShipId: data.ownedShipId.present
          ? data.ownedShipId.value
          : this.ownedShipId,
      portPath: data.portPath.present ? data.portPath.value : this.portPath,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      itemName: data.itemName.present ? data.itemName.value : this.itemName,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FittingRow(')
          ..write('ownedShipId: $ownedShipId, ')
          ..write('portPath: $portPath, ')
          ..write('itemId: $itemId, ')
          ..write('itemName: $itemName, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    ownedShipId,
    portPath,
    itemId,
    itemName,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FittingRow &&
          other.ownedShipId == this.ownedShipId &&
          other.portPath == this.portPath &&
          other.itemId == this.itemId &&
          other.itemName == this.itemName &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class FittingsCompanion extends UpdateCompanion<FittingRow> {
  final Value<String> ownedShipId;
  final Value<String> portPath;
  final Value<String> itemId;
  final Value<String> itemName;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const FittingsCompanion({
    this.ownedShipId = const Value.absent(),
    this.portPath = const Value.absent(),
    this.itemId = const Value.absent(),
    this.itemName = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FittingsCompanion.insert({
    required String ownedShipId,
    required String portPath,
    required String itemId,
    required String itemName,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : ownedShipId = Value(ownedShipId),
       portPath = Value(portPath),
       itemId = Value(itemId),
       itemName = Value(itemName),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<FittingRow> custom({
    Expression<String>? ownedShipId,
    Expression<String>? portPath,
    Expression<String>? itemId,
    Expression<String>? itemName,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ownedShipId != null) 'owned_ship_id': ownedShipId,
      if (portPath != null) 'port_path': portPath,
      if (itemId != null) 'item_id': itemId,
      if (itemName != null) 'item_name': itemName,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FittingsCompanion copyWith({
    Value<String>? ownedShipId,
    Value<String>? portPath,
    Value<String>? itemId,
    Value<String>? itemName,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return FittingsCompanion(
      ownedShipId: ownedShipId ?? this.ownedShipId,
      portPath: portPath ?? this.portPath,
      itemId: itemId ?? this.itemId,
      itemName: itemName ?? this.itemName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ownedShipId.present) {
      map['owned_ship_id'] = Variable<String>(ownedShipId.value);
    }
    if (portPath.present) {
      map['port_path'] = Variable<String>(portPath.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (itemName.present) {
      map['item_name'] = Variable<String>(itemName.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FittingsCompanion(')
          ..write('ownedShipId: $ownedShipId, ')
          ..write('portPath: $portPath, ')
          ..write('itemId: $itemId, ')
          ..write('itemName: $itemName, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CargoHoldsTable extends CargoHolds
    with TableInfo<$CargoHoldsTable, CargoRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CargoHoldsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _commodityIdMeta = const VerificationMeta(
    'commodityId',
  );
  @override
  late final GeneratedColumn<String> commodityId = GeneratedColumn<String>(
    'commodity_id',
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
  static const VerificationMeta _scuMeta = const VerificationMeta('scu');
  @override
  late final GeneratedColumn<double> scu = GeneratedColumn<double>(
    'scu',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locationIdMeta = const VerificationMeta(
    'locationId',
  );
  @override
  late final GeneratedColumn<String> locationId = GeneratedColumn<String>(
    'location_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _locationNameMeta = const VerificationMeta(
    'locationName',
  );
  @override
  late final GeneratedColumn<String> locationName = GeneratedColumn<String>(
    'location_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    commodityId,
    name,
    scu,
    locationId,
    locationName,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cargo_holds';
  @override
  VerificationContext validateIntegrity(
    Insertable<CargoRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('commodity_id')) {
      context.handle(
        _commodityIdMeta,
        commodityId.isAcceptableOrUnknown(
          data['commodity_id']!,
          _commodityIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_commodityIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('scu')) {
      context.handle(
        _scuMeta,
        scu.isAcceptableOrUnknown(data['scu']!, _scuMeta),
      );
    } else if (isInserting) {
      context.missing(_scuMeta);
    }
    if (data.containsKey('location_id')) {
      context.handle(
        _locationIdMeta,
        locationId.isAcceptableOrUnknown(data['location_id']!, _locationIdMeta),
      );
    }
    if (data.containsKey('location_name')) {
      context.handle(
        _locationNameMeta,
        locationName.isAcceptableOrUnknown(
          data['location_name']!,
          _locationNameMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CargoRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CargoRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      commodityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}commodity_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      scu: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}scu'],
      )!,
      locationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location_id'],
      ),
      locationName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location_name'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $CargoHoldsTable createAlias(String alias) {
    return $CargoHoldsTable(attachedDatabase, alias);
  }
}

class CargoRow extends DataClass implements Insertable<CargoRow> {
  final String id;
  final String commodityId;
  final String name;
  final double scu;
  final String? locationId;
  final String? locationName;
  final DateTime createdAt;
  final DateTime updatedAt;
  const CargoRow({
    required this.id,
    required this.commodityId,
    required this.name,
    required this.scu,
    this.locationId,
    this.locationName,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['commodity_id'] = Variable<String>(commodityId);
    map['name'] = Variable<String>(name);
    map['scu'] = Variable<double>(scu);
    if (!nullToAbsent || locationId != null) {
      map['location_id'] = Variable<String>(locationId);
    }
    if (!nullToAbsent || locationName != null) {
      map['location_name'] = Variable<String>(locationName);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  CargoHoldsCompanion toCompanion(bool nullToAbsent) {
    return CargoHoldsCompanion(
      id: Value(id),
      commodityId: Value(commodityId),
      name: Value(name),
      scu: Value(scu),
      locationId: locationId == null && nullToAbsent
          ? const Value.absent()
          : Value(locationId),
      locationName: locationName == null && nullToAbsent
          ? const Value.absent()
          : Value(locationName),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory CargoRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CargoRow(
      id: serializer.fromJson<String>(json['id']),
      commodityId: serializer.fromJson<String>(json['commodityId']),
      name: serializer.fromJson<String>(json['name']),
      scu: serializer.fromJson<double>(json['scu']),
      locationId: serializer.fromJson<String?>(json['locationId']),
      locationName: serializer.fromJson<String?>(json['locationName']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'commodityId': serializer.toJson<String>(commodityId),
      'name': serializer.toJson<String>(name),
      'scu': serializer.toJson<double>(scu),
      'locationId': serializer.toJson<String?>(locationId),
      'locationName': serializer.toJson<String?>(locationName),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  CargoRow copyWith({
    String? id,
    String? commodityId,
    String? name,
    double? scu,
    Value<String?> locationId = const Value.absent(),
    Value<String?> locationName = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => CargoRow(
    id: id ?? this.id,
    commodityId: commodityId ?? this.commodityId,
    name: name ?? this.name,
    scu: scu ?? this.scu,
    locationId: locationId.present ? locationId.value : this.locationId,
    locationName: locationName.present ? locationName.value : this.locationName,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  CargoRow copyWithCompanion(CargoHoldsCompanion data) {
    return CargoRow(
      id: data.id.present ? data.id.value : this.id,
      commodityId: data.commodityId.present
          ? data.commodityId.value
          : this.commodityId,
      name: data.name.present ? data.name.value : this.name,
      scu: data.scu.present ? data.scu.value : this.scu,
      locationId: data.locationId.present
          ? data.locationId.value
          : this.locationId,
      locationName: data.locationName.present
          ? data.locationName.value
          : this.locationName,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CargoRow(')
          ..write('id: $id, ')
          ..write('commodityId: $commodityId, ')
          ..write('name: $name, ')
          ..write('scu: $scu, ')
          ..write('locationId: $locationId, ')
          ..write('locationName: $locationName, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    commodityId,
    name,
    scu,
    locationId,
    locationName,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CargoRow &&
          other.id == this.id &&
          other.commodityId == this.commodityId &&
          other.name == this.name &&
          other.scu == this.scu &&
          other.locationId == this.locationId &&
          other.locationName == this.locationName &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class CargoHoldsCompanion extends UpdateCompanion<CargoRow> {
  final Value<String> id;
  final Value<String> commodityId;
  final Value<String> name;
  final Value<double> scu;
  final Value<String?> locationId;
  final Value<String?> locationName;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const CargoHoldsCompanion({
    this.id = const Value.absent(),
    this.commodityId = const Value.absent(),
    this.name = const Value.absent(),
    this.scu = const Value.absent(),
    this.locationId = const Value.absent(),
    this.locationName = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CargoHoldsCompanion.insert({
    required String id,
    required String commodityId,
    required String name,
    required double scu,
    this.locationId = const Value.absent(),
    this.locationName = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       commodityId = Value(commodityId),
       name = Value(name),
       scu = Value(scu),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<CargoRow> custom({
    Expression<String>? id,
    Expression<String>? commodityId,
    Expression<String>? name,
    Expression<double>? scu,
    Expression<String>? locationId,
    Expression<String>? locationName,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (commodityId != null) 'commodity_id': commodityId,
      if (name != null) 'name': name,
      if (scu != null) 'scu': scu,
      if (locationId != null) 'location_id': locationId,
      if (locationName != null) 'location_name': locationName,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CargoHoldsCompanion copyWith({
    Value<String>? id,
    Value<String>? commodityId,
    Value<String>? name,
    Value<double>? scu,
    Value<String?>? locationId,
    Value<String?>? locationName,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return CargoHoldsCompanion(
      id: id ?? this.id,
      commodityId: commodityId ?? this.commodityId,
      name: name ?? this.name,
      scu: scu ?? this.scu,
      locationId: locationId ?? this.locationId,
      locationName: locationName ?? this.locationName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (commodityId.present) {
      map['commodity_id'] = Variable<String>(commodityId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (scu.present) {
      map['scu'] = Variable<double>(scu.value);
    }
    if (locationId.present) {
      map['location_id'] = Variable<String>(locationId.value);
    }
    if (locationName.present) {
      map['location_name'] = Variable<String>(locationName.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CargoHoldsCompanion(')
          ..write('id: $id, ')
          ..write('commodityId: $commodityId, ')
          ..write('name: $name, ')
          ..write('scu: $scu, ')
          ..write('locationId: $locationId, ')
          ..write('locationName: $locationName, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InventoryItemsTable extends InventoryItems
    with TableInfo<$InventoryItemsTable, InventoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InventoryItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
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
  static const VerificationMeta _quantityMeta = const VerificationMeta(
    'quantity',
  );
  @override
  late final GeneratedColumn<int> quantity = GeneratedColumn<int>(
    'quantity',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locationIdMeta = const VerificationMeta(
    'locationId',
  );
  @override
  late final GeneratedColumn<String> locationId = GeneratedColumn<String>(
    'location_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _locationNameMeta = const VerificationMeta(
    'locationName',
  );
  @override
  late final GeneratedColumn<String> locationName = GeneratedColumn<String>(
    'location_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    itemId,
    name,
    quantity,
    locationId,
    locationName,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'inventory_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<InventoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    } else if (isInserting) {
      context.missing(_quantityMeta);
    }
    if (data.containsKey('location_id')) {
      context.handle(
        _locationIdMeta,
        locationId.isAcceptableOrUnknown(data['location_id']!, _locationIdMeta),
      );
    }
    if (data.containsKey('location_name')) {
      context.handle(
        _locationNameMeta,
        locationName.isAcceptableOrUnknown(
          data['location_name']!,
          _locationNameMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {itemId, locationId};
  @override
  InventoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InventoryRow(
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}quantity'],
      )!,
      locationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location_id'],
      )!,
      locationName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location_name'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $InventoryItemsTable createAlias(String alias) {
    return $InventoryItemsTable(attachedDatabase, alias);
  }
}

class InventoryRow extends DataClass implements Insertable<InventoryRow> {
  final String itemId;
  final String name;
  final int quantity;
  final String locationId;
  final String? locationName;
  final DateTime createdAt;
  final DateTime updatedAt;
  const InventoryRow({
    required this.itemId,
    required this.name,
    required this.quantity,
    required this.locationId,
    this.locationName,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['item_id'] = Variable<String>(itemId);
    map['name'] = Variable<String>(name);
    map['quantity'] = Variable<int>(quantity);
    map['location_id'] = Variable<String>(locationId);
    if (!nullToAbsent || locationName != null) {
      map['location_name'] = Variable<String>(locationName);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  InventoryItemsCompanion toCompanion(bool nullToAbsent) {
    return InventoryItemsCompanion(
      itemId: Value(itemId),
      name: Value(name),
      quantity: Value(quantity),
      locationId: Value(locationId),
      locationName: locationName == null && nullToAbsent
          ? const Value.absent()
          : Value(locationName),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory InventoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InventoryRow(
      itemId: serializer.fromJson<String>(json['itemId']),
      name: serializer.fromJson<String>(json['name']),
      quantity: serializer.fromJson<int>(json['quantity']),
      locationId: serializer.fromJson<String>(json['locationId']),
      locationName: serializer.fromJson<String?>(json['locationName']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'itemId': serializer.toJson<String>(itemId),
      'name': serializer.toJson<String>(name),
      'quantity': serializer.toJson<int>(quantity),
      'locationId': serializer.toJson<String>(locationId),
      'locationName': serializer.toJson<String?>(locationName),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  InventoryRow copyWith({
    String? itemId,
    String? name,
    int? quantity,
    String? locationId,
    Value<String?> locationName = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => InventoryRow(
    itemId: itemId ?? this.itemId,
    name: name ?? this.name,
    quantity: quantity ?? this.quantity,
    locationId: locationId ?? this.locationId,
    locationName: locationName.present ? locationName.value : this.locationName,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  InventoryRow copyWithCompanion(InventoryItemsCompanion data) {
    return InventoryRow(
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      name: data.name.present ? data.name.value : this.name,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      locationId: data.locationId.present
          ? data.locationId.value
          : this.locationId,
      locationName: data.locationName.present
          ? data.locationName.value
          : this.locationName,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InventoryRow(')
          ..write('itemId: $itemId, ')
          ..write('name: $name, ')
          ..write('quantity: $quantity, ')
          ..write('locationId: $locationId, ')
          ..write('locationName: $locationName, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    itemId,
    name,
    quantity,
    locationId,
    locationName,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InventoryRow &&
          other.itemId == this.itemId &&
          other.name == this.name &&
          other.quantity == this.quantity &&
          other.locationId == this.locationId &&
          other.locationName == this.locationName &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class InventoryItemsCompanion extends UpdateCompanion<InventoryRow> {
  final Value<String> itemId;
  final Value<String> name;
  final Value<int> quantity;
  final Value<String> locationId;
  final Value<String?> locationName;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const InventoryItemsCompanion({
    this.itemId = const Value.absent(),
    this.name = const Value.absent(),
    this.quantity = const Value.absent(),
    this.locationId = const Value.absent(),
    this.locationName = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InventoryItemsCompanion.insert({
    required String itemId,
    required String name,
    required int quantity,
    this.locationId = const Value.absent(),
    this.locationName = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : itemId = Value(itemId),
       name = Value(name),
       quantity = Value(quantity),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<InventoryRow> custom({
    Expression<String>? itemId,
    Expression<String>? name,
    Expression<int>? quantity,
    Expression<String>? locationId,
    Expression<String>? locationName,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (itemId != null) 'item_id': itemId,
      if (name != null) 'name': name,
      if (quantity != null) 'quantity': quantity,
      if (locationId != null) 'location_id': locationId,
      if (locationName != null) 'location_name': locationName,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InventoryItemsCompanion copyWith({
    Value<String>? itemId,
    Value<String>? name,
    Value<int>? quantity,
    Value<String>? locationId,
    Value<String?>? locationName,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return InventoryItemsCompanion(
      itemId: itemId ?? this.itemId,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      locationId: locationId ?? this.locationId,
      locationName: locationName ?? this.locationName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<int>(quantity.value);
    }
    if (locationId.present) {
      map['location_id'] = Variable<String>(locationId.value);
    }
    if (locationName.present) {
      map['location_name'] = Variable<String>(locationName.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InventoryItemsCompanion(')
          ..write('itemId: $itemId, ')
          ..write('name: $name, ')
          ..write('quantity: $quantity, ')
          ..write('locationId: $locationId, ')
          ..write('locationName: $locationName, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OwnedBlueprintsTable extends OwnedBlueprints
    with TableInfo<$OwnedBlueprintsTable, OwnedBlueprintRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OwnedBlueprintsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _blueprintIdMeta = const VerificationMeta(
    'blueprintId',
  );
  @override
  late final GeneratedColumn<String> blueprintId = GeneratedColumn<String>(
    'blueprint_id',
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
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    blueprintId,
    name,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'owned_blueprints';
  @override
  VerificationContext validateIntegrity(
    Insertable<OwnedBlueprintRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('blueprint_id')) {
      context.handle(
        _blueprintIdMeta,
        blueprintId.isAcceptableOrUnknown(
          data['blueprint_id']!,
          _blueprintIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_blueprintIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {blueprintId};
  @override
  OwnedBlueprintRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OwnedBlueprintRow(
      blueprintId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}blueprint_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $OwnedBlueprintsTable createAlias(String alias) {
    return $OwnedBlueprintsTable(attachedDatabase, alias);
  }
}

class OwnedBlueprintRow extends DataClass
    implements Insertable<OwnedBlueprintRow> {
  final String blueprintId;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  const OwnedBlueprintRow({
    required this.blueprintId,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['blueprint_id'] = Variable<String>(blueprintId);
    map['name'] = Variable<String>(name);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  OwnedBlueprintsCompanion toCompanion(bool nullToAbsent) {
    return OwnedBlueprintsCompanion(
      blueprintId: Value(blueprintId),
      name: Value(name),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory OwnedBlueprintRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OwnedBlueprintRow(
      blueprintId: serializer.fromJson<String>(json['blueprintId']),
      name: serializer.fromJson<String>(json['name']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'blueprintId': serializer.toJson<String>(blueprintId),
      'name': serializer.toJson<String>(name),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  OwnedBlueprintRow copyWith({
    String? blueprintId,
    String? name,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => OwnedBlueprintRow(
    blueprintId: blueprintId ?? this.blueprintId,
    name: name ?? this.name,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  OwnedBlueprintRow copyWithCompanion(OwnedBlueprintsCompanion data) {
    return OwnedBlueprintRow(
      blueprintId: data.blueprintId.present
          ? data.blueprintId.value
          : this.blueprintId,
      name: data.name.present ? data.name.value : this.name,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OwnedBlueprintRow(')
          ..write('blueprintId: $blueprintId, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(blueprintId, name, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OwnedBlueprintRow &&
          other.blueprintId == this.blueprintId &&
          other.name == this.name &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class OwnedBlueprintsCompanion extends UpdateCompanion<OwnedBlueprintRow> {
  final Value<String> blueprintId;
  final Value<String> name;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const OwnedBlueprintsCompanion({
    this.blueprintId = const Value.absent(),
    this.name = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OwnedBlueprintsCompanion.insert({
    required String blueprintId,
    required String name,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : blueprintId = Value(blueprintId),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<OwnedBlueprintRow> custom({
    Expression<String>? blueprintId,
    Expression<String>? name,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (blueprintId != null) 'blueprint_id': blueprintId,
      if (name != null) 'name': name,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OwnedBlueprintsCompanion copyWith({
    Value<String>? blueprintId,
    Value<String>? name,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return OwnedBlueprintsCompanion(
      blueprintId: blueprintId ?? this.blueprintId,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (blueprintId.present) {
      map['blueprint_id'] = Variable<String>(blueprintId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OwnedBlueprintsCompanion(')
          ..write('blueprintId: $blueprintId, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProfileChangesTable extends ProfileChanges
    with TableInfo<$ProfileChangesTable, ProfileChangeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProfileChangesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _utteranceMeta = const VerificationMeta(
    'utterance',
  );
  @override
  late final GeneratedColumn<String> utterance = GeneratedColumn<String>(
    'utterance',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _summaryMeta = const VerificationMeta(
    'summary',
  );
  @override
  late final GeneratedColumn<String> summary = GeneratedColumn<String>(
    'summary',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rowsMeta = const VerificationMeta('rows');
  @override
  late final GeneratedColumn<String> rows = GeneratedColumn<String>(
    'rows',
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
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _undoneMeta = const VerificationMeta('undone');
  @override
  late final GeneratedColumn<bool> undone = GeneratedColumn<bool>(
    'undone',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("undone" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    source,
    utterance,
    summary,
    rows,
    at,
    seq,
    undone,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'profile_changes';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProfileChangeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('utterance')) {
      context.handle(
        _utteranceMeta,
        utterance.isAcceptableOrUnknown(data['utterance']!, _utteranceMeta),
      );
    }
    if (data.containsKey('summary')) {
      context.handle(
        _summaryMeta,
        summary.isAcceptableOrUnknown(data['summary']!, _summaryMeta),
      );
    } else if (isInserting) {
      context.missing(_summaryMeta);
    }
    if (data.containsKey('rows')) {
      context.handle(
        _rowsMeta,
        rows.isAcceptableOrUnknown(data['rows']!, _rowsMeta),
      );
    } else if (isInserting) {
      context.missing(_rowsMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    if (data.containsKey('undone')) {
      context.handle(
        _undoneMeta,
        undone.isAcceptableOrUnknown(data['undone']!, _undoneMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ProfileChangeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProfileChangeRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      utterance: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}utterance'],
      ),
      summary: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary'],
      )!,
      rows: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rows'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}at'],
      )!,
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      undone: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}undone'],
      )!,
    );
  }

  @override
  $ProfileChangesTable createAlias(String alias) {
    return $ProfileChangesTable(attachedDatabase, alias);
  }
}

class ProfileChangeRow extends DataClass
    implements Insertable<ProfileChangeRow> {
  final String id;

  /// `ChangeSource.name`.
  final String source;
  final String? utterance;
  final String summary;

  /// `[{table, key, before, after}]`, before/after null for a row that
  /// didn't exist on that side.
  final String rows;
  final DateTime at;

  /// 1, 2, 3… in the order changes were made: "the last change" never
  /// depends on two clocks agreeing to the millisecond.
  final int seq;
  final bool undone;
  const ProfileChangeRow({
    required this.id,
    required this.source,
    this.utterance,
    required this.summary,
    required this.rows,
    required this.at,
    required this.seq,
    required this.undone,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || utterance != null) {
      map['utterance'] = Variable<String>(utterance);
    }
    map['summary'] = Variable<String>(summary);
    map['rows'] = Variable<String>(rows);
    map['at'] = Variable<DateTime>(at);
    map['seq'] = Variable<int>(seq);
    map['undone'] = Variable<bool>(undone);
    return map;
  }

  ProfileChangesCompanion toCompanion(bool nullToAbsent) {
    return ProfileChangesCompanion(
      id: Value(id),
      source: Value(source),
      utterance: utterance == null && nullToAbsent
          ? const Value.absent()
          : Value(utterance),
      summary: Value(summary),
      rows: Value(rows),
      at: Value(at),
      seq: Value(seq),
      undone: Value(undone),
    );
  }

  factory ProfileChangeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProfileChangeRow(
      id: serializer.fromJson<String>(json['id']),
      source: serializer.fromJson<String>(json['source']),
      utterance: serializer.fromJson<String?>(json['utterance']),
      summary: serializer.fromJson<String>(json['summary']),
      rows: serializer.fromJson<String>(json['rows']),
      at: serializer.fromJson<DateTime>(json['at']),
      seq: serializer.fromJson<int>(json['seq']),
      undone: serializer.fromJson<bool>(json['undone']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'source': serializer.toJson<String>(source),
      'utterance': serializer.toJson<String?>(utterance),
      'summary': serializer.toJson<String>(summary),
      'rows': serializer.toJson<String>(rows),
      'at': serializer.toJson<DateTime>(at),
      'seq': serializer.toJson<int>(seq),
      'undone': serializer.toJson<bool>(undone),
    };
  }

  ProfileChangeRow copyWith({
    String? id,
    String? source,
    Value<String?> utterance = const Value.absent(),
    String? summary,
    String? rows,
    DateTime? at,
    int? seq,
    bool? undone,
  }) => ProfileChangeRow(
    id: id ?? this.id,
    source: source ?? this.source,
    utterance: utterance.present ? utterance.value : this.utterance,
    summary: summary ?? this.summary,
    rows: rows ?? this.rows,
    at: at ?? this.at,
    seq: seq ?? this.seq,
    undone: undone ?? this.undone,
  );
  ProfileChangeRow copyWithCompanion(ProfileChangesCompanion data) {
    return ProfileChangeRow(
      id: data.id.present ? data.id.value : this.id,
      source: data.source.present ? data.source.value : this.source,
      utterance: data.utterance.present ? data.utterance.value : this.utterance,
      summary: data.summary.present ? data.summary.value : this.summary,
      rows: data.rows.present ? data.rows.value : this.rows,
      at: data.at.present ? data.at.value : this.at,
      seq: data.seq.present ? data.seq.value : this.seq,
      undone: data.undone.present ? data.undone.value : this.undone,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProfileChangeRow(')
          ..write('id: $id, ')
          ..write('source: $source, ')
          ..write('utterance: $utterance, ')
          ..write('summary: $summary, ')
          ..write('rows: $rows, ')
          ..write('at: $at, ')
          ..write('seq: $seq, ')
          ..write('undone: $undone')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, source, utterance, summary, rows, at, seq, undone);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProfileChangeRow &&
          other.id == this.id &&
          other.source == this.source &&
          other.utterance == this.utterance &&
          other.summary == this.summary &&
          other.rows == this.rows &&
          other.at == this.at &&
          other.seq == this.seq &&
          other.undone == this.undone);
}

class ProfileChangesCompanion extends UpdateCompanion<ProfileChangeRow> {
  final Value<String> id;
  final Value<String> source;
  final Value<String?> utterance;
  final Value<String> summary;
  final Value<String> rows;
  final Value<DateTime> at;
  final Value<int> seq;
  final Value<bool> undone;
  final Value<int> rowid;
  const ProfileChangesCompanion({
    this.id = const Value.absent(),
    this.source = const Value.absent(),
    this.utterance = const Value.absent(),
    this.summary = const Value.absent(),
    this.rows = const Value.absent(),
    this.at = const Value.absent(),
    this.seq = const Value.absent(),
    this.undone = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProfileChangesCompanion.insert({
    required String id,
    required String source,
    this.utterance = const Value.absent(),
    required String summary,
    required String rows,
    required DateTime at,
    required int seq,
    this.undone = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       source = Value(source),
       summary = Value(summary),
       rows = Value(rows),
       at = Value(at),
       seq = Value(seq);
  static Insertable<ProfileChangeRow> custom({
    Expression<String>? id,
    Expression<String>? source,
    Expression<String>? utterance,
    Expression<String>? summary,
    Expression<String>? rows,
    Expression<DateTime>? at,
    Expression<int>? seq,
    Expression<bool>? undone,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (source != null) 'source': source,
      if (utterance != null) 'utterance': utterance,
      if (summary != null) 'summary': summary,
      if (rows != null) 'rows': rows,
      if (at != null) 'at': at,
      if (seq != null) 'seq': seq,
      if (undone != null) 'undone': undone,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProfileChangesCompanion copyWith({
    Value<String>? id,
    Value<String>? source,
    Value<String?>? utterance,
    Value<String>? summary,
    Value<String>? rows,
    Value<DateTime>? at,
    Value<int>? seq,
    Value<bool>? undone,
    Value<int>? rowid,
  }) {
    return ProfileChangesCompanion(
      id: id ?? this.id,
      source: source ?? this.source,
      utterance: utterance ?? this.utterance,
      summary: summary ?? this.summary,
      rows: rows ?? this.rows,
      at: at ?? this.at,
      seq: seq ?? this.seq,
      undone: undone ?? this.undone,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (utterance.present) {
      map['utterance'] = Variable<String>(utterance.value);
    }
    if (summary.present) {
      map['summary'] = Variable<String>(summary.value);
    }
    if (rows.present) {
      map['rows'] = Variable<String>(rows.value);
    }
    if (at.present) {
      map['at'] = Variable<DateTime>(at.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (undone.present) {
      map['undone'] = Variable<bool>(undone.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProfileChangesCompanion(')
          ..write('id: $id, ')
          ..write('source: $source, ')
          ..write('utterance: $utterance, ')
          ..write('summary: $summary, ')
          ..write('rows: $rows, ')
          ..write('at: $at, ')
          ..write('seq: $seq, ')
          ..write('undone: $undone, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PersonalLoadoutsTable extends PersonalLoadouts
    with TableInfo<$PersonalLoadoutsTable, PersonalLoadoutRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PersonalLoadoutsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _wearingMeta = const VerificationMeta(
    'wearing',
  );
  @override
  late final GeneratedColumn<bool> wearing = GeneratedColumn<bool>(
    'wearing',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("wearing" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    wearing,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'personal_loadouts';
  @override
  VerificationContext validateIntegrity(
    Insertable<PersonalLoadoutRow> instance, {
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
    if (data.containsKey('wearing')) {
      context.handle(
        _wearingMeta,
        wearing.isAcceptableOrUnknown(data['wearing']!, _wearingMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PersonalLoadoutRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PersonalLoadoutRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      wearing: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}wearing'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PersonalLoadoutsTable createAlias(String alias) {
    return $PersonalLoadoutsTable(attachedDatabase, alias);
  }
}

class PersonalLoadoutRow extends DataClass
    implements Insertable<PersonalLoadoutRow> {
  final String id;
  final String name;
  final bool wearing;
  final DateTime createdAt;
  final DateTime updatedAt;
  const PersonalLoadoutRow({
    required this.id,
    required this.name,
    required this.wearing,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['wearing'] = Variable<bool>(wearing);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PersonalLoadoutsCompanion toCompanion(bool nullToAbsent) {
    return PersonalLoadoutsCompanion(
      id: Value(id),
      name: Value(name),
      wearing: Value(wearing),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory PersonalLoadoutRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PersonalLoadoutRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      wearing: serializer.fromJson<bool>(json['wearing']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'wearing': serializer.toJson<bool>(wearing),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PersonalLoadoutRow copyWith({
    String? id,
    String? name,
    bool? wearing,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => PersonalLoadoutRow(
    id: id ?? this.id,
    name: name ?? this.name,
    wearing: wearing ?? this.wearing,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PersonalLoadoutRow copyWithCompanion(PersonalLoadoutsCompanion data) {
    return PersonalLoadoutRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      wearing: data.wearing.present ? data.wearing.value : this.wearing,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PersonalLoadoutRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('wearing: $wearing, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, wearing, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PersonalLoadoutRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.wearing == this.wearing &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PersonalLoadoutsCompanion extends UpdateCompanion<PersonalLoadoutRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<bool> wearing;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PersonalLoadoutsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.wearing = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PersonalLoadoutsCompanion.insert({
    required String id,
    required String name,
    this.wearing = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<PersonalLoadoutRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<bool>? wearing,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (wearing != null) 'wearing': wearing,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PersonalLoadoutsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<bool>? wearing,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PersonalLoadoutsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      wearing: wearing ?? this.wearing,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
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
    if (wearing.present) {
      map['wearing'] = Variable<bool>(wearing.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PersonalLoadoutsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('wearing: $wearing, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GearFittingsTable extends GearFittings
    with TableInfo<$GearFittingsTable, GearFittingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GearFittingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _loadoutIdMeta = const VerificationMeta(
    'loadoutId',
  );
  @override
  late final GeneratedColumn<String> loadoutId = GeneratedColumn<String>(
    'loadout_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _slotPathMeta = const VerificationMeta(
    'slotPath',
  );
  @override
  late final GeneratedColumn<String> slotPath = GeneratedColumn<String>(
    'slot_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemNameMeta = const VerificationMeta(
    'itemName',
  );
  @override
  late final GeneratedColumn<String> itemName = GeneratedColumn<String>(
    'item_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    loadoutId,
    slotPath,
    itemId,
    itemName,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'gear_fittings';
  @override
  VerificationContext validateIntegrity(
    Insertable<GearFittingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('loadout_id')) {
      context.handle(
        _loadoutIdMeta,
        loadoutId.isAcceptableOrUnknown(data['loadout_id']!, _loadoutIdMeta),
      );
    } else if (isInserting) {
      context.missing(_loadoutIdMeta);
    }
    if (data.containsKey('slot_path')) {
      context.handle(
        _slotPathMeta,
        slotPath.isAcceptableOrUnknown(data['slot_path']!, _slotPathMeta),
      );
    } else if (isInserting) {
      context.missing(_slotPathMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('item_name')) {
      context.handle(
        _itemNameMeta,
        itemName.isAcceptableOrUnknown(data['item_name']!, _itemNameMeta),
      );
    } else if (isInserting) {
      context.missing(_itemNameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {loadoutId, slotPath};
  @override
  GearFittingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GearFittingRow(
      loadoutId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}loadout_id'],
      )!,
      slotPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}slot_path'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      itemName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $GearFittingsTable createAlias(String alias) {
    return $GearFittingsTable(attachedDatabase, alias);
  }
}

class GearFittingRow extends DataClass implements Insertable<GearFittingRow> {
  final String loadoutId;
  final String slotPath;
  final String itemId;
  final String itemName;
  final DateTime createdAt;
  final DateTime updatedAt;
  const GearFittingRow({
    required this.loadoutId,
    required this.slotPath,
    required this.itemId,
    required this.itemName,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['loadout_id'] = Variable<String>(loadoutId);
    map['slot_path'] = Variable<String>(slotPath);
    map['item_id'] = Variable<String>(itemId);
    map['item_name'] = Variable<String>(itemName);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  GearFittingsCompanion toCompanion(bool nullToAbsent) {
    return GearFittingsCompanion(
      loadoutId: Value(loadoutId),
      slotPath: Value(slotPath),
      itemId: Value(itemId),
      itemName: Value(itemName),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory GearFittingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GearFittingRow(
      loadoutId: serializer.fromJson<String>(json['loadoutId']),
      slotPath: serializer.fromJson<String>(json['slotPath']),
      itemId: serializer.fromJson<String>(json['itemId']),
      itemName: serializer.fromJson<String>(json['itemName']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'loadoutId': serializer.toJson<String>(loadoutId),
      'slotPath': serializer.toJson<String>(slotPath),
      'itemId': serializer.toJson<String>(itemId),
      'itemName': serializer.toJson<String>(itemName),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  GearFittingRow copyWith({
    String? loadoutId,
    String? slotPath,
    String? itemId,
    String? itemName,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => GearFittingRow(
    loadoutId: loadoutId ?? this.loadoutId,
    slotPath: slotPath ?? this.slotPath,
    itemId: itemId ?? this.itemId,
    itemName: itemName ?? this.itemName,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  GearFittingRow copyWithCompanion(GearFittingsCompanion data) {
    return GearFittingRow(
      loadoutId: data.loadoutId.present ? data.loadoutId.value : this.loadoutId,
      slotPath: data.slotPath.present ? data.slotPath.value : this.slotPath,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      itemName: data.itemName.present ? data.itemName.value : this.itemName,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GearFittingRow(')
          ..write('loadoutId: $loadoutId, ')
          ..write('slotPath: $slotPath, ')
          ..write('itemId: $itemId, ')
          ..write('itemName: $itemName, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(loadoutId, slotPath, itemId, itemName, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GearFittingRow &&
          other.loadoutId == this.loadoutId &&
          other.slotPath == this.slotPath &&
          other.itemId == this.itemId &&
          other.itemName == this.itemName &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class GearFittingsCompanion extends UpdateCompanion<GearFittingRow> {
  final Value<String> loadoutId;
  final Value<String> slotPath;
  final Value<String> itemId;
  final Value<String> itemName;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const GearFittingsCompanion({
    this.loadoutId = const Value.absent(),
    this.slotPath = const Value.absent(),
    this.itemId = const Value.absent(),
    this.itemName = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GearFittingsCompanion.insert({
    required String loadoutId,
    required String slotPath,
    required String itemId,
    required String itemName,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : loadoutId = Value(loadoutId),
       slotPath = Value(slotPath),
       itemId = Value(itemId),
       itemName = Value(itemName),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<GearFittingRow> custom({
    Expression<String>? loadoutId,
    Expression<String>? slotPath,
    Expression<String>? itemId,
    Expression<String>? itemName,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (loadoutId != null) 'loadout_id': loadoutId,
      if (slotPath != null) 'slot_path': slotPath,
      if (itemId != null) 'item_id': itemId,
      if (itemName != null) 'item_name': itemName,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GearFittingsCompanion copyWith({
    Value<String>? loadoutId,
    Value<String>? slotPath,
    Value<String>? itemId,
    Value<String>? itemName,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return GearFittingsCompanion(
      loadoutId: loadoutId ?? this.loadoutId,
      slotPath: slotPath ?? this.slotPath,
      itemId: itemId ?? this.itemId,
      itemName: itemName ?? this.itemName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (loadoutId.present) {
      map['loadout_id'] = Variable<String>(loadoutId.value);
    }
    if (slotPath.present) {
      map['slot_path'] = Variable<String>(slotPath.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (itemName.present) {
      map['item_name'] = Variable<String>(itemName.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GearFittingsCompanion(')
          ..write('loadoutId: $loadoutId, ')
          ..write('slotPath: $slotPath, ')
          ..write('itemId: $itemId, ')
          ..write('itemName: $itemName, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PartQualitiesTable extends PartQualities
    with TableInfo<$PartQualitiesTable, PartQualityRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PartQualitiesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ownedShipIdMeta = const VerificationMeta(
    'ownedShipId',
  );
  @override
  late final GeneratedColumn<String> ownedShipId = GeneratedColumn<String>(
    'owned_ship_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _portPathMeta = const VerificationMeta(
    'portPath',
  );
  @override
  late final GeneratedColumn<String> portPath = GeneratedColumn<String>(
    'port_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qualityMeta = const VerificationMeta(
    'quality',
  );
  @override
  late final GeneratedColumn<int> quality = GeneratedColumn<int>(
    'quality',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    ownedShipId,
    portPath,
    itemId,
    quality,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'part_qualities';
  @override
  VerificationContext validateIntegrity(
    Insertable<PartQualityRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('owned_ship_id')) {
      context.handle(
        _ownedShipIdMeta,
        ownedShipId.isAcceptableOrUnknown(
          data['owned_ship_id']!,
          _ownedShipIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ownedShipIdMeta);
    }
    if (data.containsKey('port_path')) {
      context.handle(
        _portPathMeta,
        portPath.isAcceptableOrUnknown(data['port_path']!, _portPathMeta),
      );
    } else if (isInserting) {
      context.missing(_portPathMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('quality')) {
      context.handle(
        _qualityMeta,
        quality.isAcceptableOrUnknown(data['quality']!, _qualityMeta),
      );
    } else if (isInserting) {
      context.missing(_qualityMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ownedShipId, portPath};
  @override
  PartQualityRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PartQualityRow(
      ownedShipId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owned_ship_id'],
      )!,
      portPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}port_path'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      quality: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}quality'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PartQualitiesTable createAlias(String alias) {
    return $PartQualitiesTable(attachedDatabase, alias);
  }
}

class PartQualityRow extends DataClass implements Insertable<PartQualityRow> {
  final String ownedShipId;
  final String portPath;
  final String itemId;
  final int quality;
  final DateTime createdAt;
  final DateTime updatedAt;
  const PartQualityRow({
    required this.ownedShipId,
    required this.portPath,
    required this.itemId,
    required this.quality,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['owned_ship_id'] = Variable<String>(ownedShipId);
    map['port_path'] = Variable<String>(portPath);
    map['item_id'] = Variable<String>(itemId);
    map['quality'] = Variable<int>(quality);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PartQualitiesCompanion toCompanion(bool nullToAbsent) {
    return PartQualitiesCompanion(
      ownedShipId: Value(ownedShipId),
      portPath: Value(portPath),
      itemId: Value(itemId),
      quality: Value(quality),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory PartQualityRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PartQualityRow(
      ownedShipId: serializer.fromJson<String>(json['ownedShipId']),
      portPath: serializer.fromJson<String>(json['portPath']),
      itemId: serializer.fromJson<String>(json['itemId']),
      quality: serializer.fromJson<int>(json['quality']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ownedShipId': serializer.toJson<String>(ownedShipId),
      'portPath': serializer.toJson<String>(portPath),
      'itemId': serializer.toJson<String>(itemId),
      'quality': serializer.toJson<int>(quality),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PartQualityRow copyWith({
    String? ownedShipId,
    String? portPath,
    String? itemId,
    int? quality,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => PartQualityRow(
    ownedShipId: ownedShipId ?? this.ownedShipId,
    portPath: portPath ?? this.portPath,
    itemId: itemId ?? this.itemId,
    quality: quality ?? this.quality,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PartQualityRow copyWithCompanion(PartQualitiesCompanion data) {
    return PartQualityRow(
      ownedShipId: data.ownedShipId.present
          ? data.ownedShipId.value
          : this.ownedShipId,
      portPath: data.portPath.present ? data.portPath.value : this.portPath,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      quality: data.quality.present ? data.quality.value : this.quality,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PartQualityRow(')
          ..write('ownedShipId: $ownedShipId, ')
          ..write('portPath: $portPath, ')
          ..write('itemId: $itemId, ')
          ..write('quality: $quality, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(ownedShipId, portPath, itemId, quality, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PartQualityRow &&
          other.ownedShipId == this.ownedShipId &&
          other.portPath == this.portPath &&
          other.itemId == this.itemId &&
          other.quality == this.quality &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PartQualitiesCompanion extends UpdateCompanion<PartQualityRow> {
  final Value<String> ownedShipId;
  final Value<String> portPath;
  final Value<String> itemId;
  final Value<int> quality;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PartQualitiesCompanion({
    this.ownedShipId = const Value.absent(),
    this.portPath = const Value.absent(),
    this.itemId = const Value.absent(),
    this.quality = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PartQualitiesCompanion.insert({
    required String ownedShipId,
    required String portPath,
    required String itemId,
    required int quality,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : ownedShipId = Value(ownedShipId),
       portPath = Value(portPath),
       itemId = Value(itemId),
       quality = Value(quality),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<PartQualityRow> custom({
    Expression<String>? ownedShipId,
    Expression<String>? portPath,
    Expression<String>? itemId,
    Expression<int>? quality,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ownedShipId != null) 'owned_ship_id': ownedShipId,
      if (portPath != null) 'port_path': portPath,
      if (itemId != null) 'item_id': itemId,
      if (quality != null) 'quality': quality,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PartQualitiesCompanion copyWith({
    Value<String>? ownedShipId,
    Value<String>? portPath,
    Value<String>? itemId,
    Value<int>? quality,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PartQualitiesCompanion(
      ownedShipId: ownedShipId ?? this.ownedShipId,
      portPath: portPath ?? this.portPath,
      itemId: itemId ?? this.itemId,
      quality: quality ?? this.quality,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ownedShipId.present) {
      map['owned_ship_id'] = Variable<String>(ownedShipId.value);
    }
    if (portPath.present) {
      map['port_path'] = Variable<String>(portPath.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (quality.present) {
      map['quality'] = Variable<int>(quality.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PartQualitiesCompanion(')
          ..write('ownedShipId: $ownedShipId, ')
          ..write('portPath: $portPath, ')
          ..write('itemId: $itemId, ')
          ..write('quality: $quality, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StorageLocationsTable extends StorageLocations
    with TableInfo<$StorageLocationsTable, StorageLocationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StorageLocationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _locationIdMeta = const VerificationMeta(
    'locationId',
  );
  @override
  late final GeneratedColumn<String> locationId = GeneratedColumn<String>(
    'location_id',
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
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    locationId,
    name,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'storage_locations';
  @override
  VerificationContext validateIntegrity(
    Insertable<StorageLocationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('location_id')) {
      context.handle(
        _locationIdMeta,
        locationId.isAcceptableOrUnknown(data['location_id']!, _locationIdMeta),
      );
    } else if (isInserting) {
      context.missing(_locationIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {locationId};
  @override
  StorageLocationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StorageLocationRow(
      locationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $StorageLocationsTable createAlias(String alias) {
    return $StorageLocationsTable(attachedDatabase, alias);
  }
}

class StorageLocationRow extends DataClass
    implements Insertable<StorageLocationRow> {
  final String locationId;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  const StorageLocationRow({
    required this.locationId,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['location_id'] = Variable<String>(locationId);
    map['name'] = Variable<String>(name);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StorageLocationsCompanion toCompanion(bool nullToAbsent) {
    return StorageLocationsCompanion(
      locationId: Value(locationId),
      name: Value(name),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory StorageLocationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StorageLocationRow(
      locationId: serializer.fromJson<String>(json['locationId']),
      name: serializer.fromJson<String>(json['name']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'locationId': serializer.toJson<String>(locationId),
      'name': serializer.toJson<String>(name),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StorageLocationRow copyWith({
    String? locationId,
    String? name,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => StorageLocationRow(
    locationId: locationId ?? this.locationId,
    name: name ?? this.name,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  StorageLocationRow copyWithCompanion(StorageLocationsCompanion data) {
    return StorageLocationRow(
      locationId: data.locationId.present
          ? data.locationId.value
          : this.locationId,
      name: data.name.present ? data.name.value : this.name,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StorageLocationRow(')
          ..write('locationId: $locationId, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(locationId, name, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StorageLocationRow &&
          other.locationId == this.locationId &&
          other.name == this.name &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class StorageLocationsCompanion extends UpdateCompanion<StorageLocationRow> {
  final Value<String> locationId;
  final Value<String> name;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StorageLocationsCompanion({
    this.locationId = const Value.absent(),
    this.name = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StorageLocationsCompanion.insert({
    required String locationId,
    required String name,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : locationId = Value(locationId),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<StorageLocationRow> custom({
    Expression<String>? locationId,
    Expression<String>? name,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (locationId != null) 'location_id': locationId,
      if (name != null) 'name': name,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StorageLocationsCompanion copyWith({
    Value<String>? locationId,
    Value<String>? name,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return StorageLocationsCompanion(
      locationId: locationId ?? this.locationId,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (locationId.present) {
      map['location_id'] = Variable<String>(locationId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StorageLocationsCompanion(')
          ..write('locationId: $locationId, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$PilotDatabase extends GeneratedDatabase {
  _$PilotDatabase(QueryExecutor e) : super(e);
  $PilotDatabaseManager get managers => $PilotDatabaseManager(this);
  late final $OwnedShipsTable ownedShips = $OwnedShipsTable(this);
  late final $FittingsTable fittings = $FittingsTable(this);
  late final $CargoHoldsTable cargoHolds = $CargoHoldsTable(this);
  late final $InventoryItemsTable inventoryItems = $InventoryItemsTable(this);
  late final $OwnedBlueprintsTable ownedBlueprints = $OwnedBlueprintsTable(
    this,
  );
  late final $ProfileChangesTable profileChanges = $ProfileChangesTable(this);
  late final $PersonalLoadoutsTable personalLoadouts = $PersonalLoadoutsTable(
    this,
  );
  late final $GearFittingsTable gearFittings = $GearFittingsTable(this);
  late final $PartQualitiesTable partQualities = $PartQualitiesTable(this);
  late final $StorageLocationsTable storageLocations = $StorageLocationsTable(
    this,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    ownedShips,
    fittings,
    cargoHolds,
    inventoryItems,
    ownedBlueprints,
    profileChanges,
    personalLoadouts,
    gearFittings,
    partQualities,
    storageLocations,
  ];
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$OwnedShipsTableCreateCompanionBuilder =
    OwnedShipsCompanion Function({
      required String id,
      required String shipId,
      required String name,
      Value<String?> nickname,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$OwnedShipsTableUpdateCompanionBuilder =
    OwnedShipsCompanion Function({
      Value<String> id,
      Value<String> shipId,
      Value<String> name,
      Value<String?> nickname,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$OwnedShipsTableFilterComposer
    extends Composer<_$PilotDatabase, $OwnedShipsTable> {
  $$OwnedShipsTableFilterComposer({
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

  ColumnFilters<String> get shipId => $composableBuilder(
    column: $table.shipId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nickname => $composableBuilder(
    column: $table.nickname,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OwnedShipsTableOrderingComposer
    extends Composer<_$PilotDatabase, $OwnedShipsTable> {
  $$OwnedShipsTableOrderingComposer({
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

  ColumnOrderings<String> get shipId => $composableBuilder(
    column: $table.shipId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nickname => $composableBuilder(
    column: $table.nickname,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OwnedShipsTableAnnotationComposer
    extends Composer<_$PilotDatabase, $OwnedShipsTable> {
  $$OwnedShipsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get shipId =>
      $composableBuilder(column: $table.shipId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get nickname =>
      $composableBuilder(column: $table.nickname, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$OwnedShipsTableTableManager
    extends
        RootTableManager<
          _$PilotDatabase,
          $OwnedShipsTable,
          OwnedShipRow,
          $$OwnedShipsTableFilterComposer,
          $$OwnedShipsTableOrderingComposer,
          $$OwnedShipsTableAnnotationComposer,
          $$OwnedShipsTableCreateCompanionBuilder,
          $$OwnedShipsTableUpdateCompanionBuilder,
          (
            OwnedShipRow,
            BaseReferences<_$PilotDatabase, $OwnedShipsTable, OwnedShipRow>,
          ),
          OwnedShipRow,
          PrefetchHooks Function()
        > {
  $$OwnedShipsTableTableManager(_$PilotDatabase db, $OwnedShipsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OwnedShipsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OwnedShipsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OwnedShipsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> shipId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> nickname = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OwnedShipsCompanion(
                id: id,
                shipId: shipId,
                name: name,
                nickname: nickname,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String shipId,
                required String name,
                Value<String?> nickname = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => OwnedShipsCompanion.insert(
                id: id,
                shipId: shipId,
                name: name,
                nickname: nickname,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OwnedShipsTable, OwnedShipRow>(table),
                  BaseReferences<
                    _$PilotDatabase,
                    $OwnedShipsTable,
                    OwnedShipRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OwnedShipsTableProcessedTableManager =
    ProcessedTableManager<
      _$PilotDatabase,
      $OwnedShipsTable,
      OwnedShipRow,
      $$OwnedShipsTableFilterComposer,
      $$OwnedShipsTableOrderingComposer,
      $$OwnedShipsTableAnnotationComposer,
      $$OwnedShipsTableCreateCompanionBuilder,
      $$OwnedShipsTableUpdateCompanionBuilder,
      (
        OwnedShipRow,
        BaseReferences<_$PilotDatabase, $OwnedShipsTable, OwnedShipRow>,
      ),
      OwnedShipRow,
      PrefetchHooks Function()
    >;
typedef $$FittingsTableCreateCompanionBuilder =
    FittingsCompanion Function({
      required String ownedShipId,
      required String portPath,
      required String itemId,
      required String itemName,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$FittingsTableUpdateCompanionBuilder =
    FittingsCompanion Function({
      Value<String> ownedShipId,
      Value<String> portPath,
      Value<String> itemId,
      Value<String> itemName,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$FittingsTableFilterComposer
    extends Composer<_$PilotDatabase, $FittingsTable> {
  $$FittingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ownedShipId => $composableBuilder(
    column: $table.ownedShipId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get portPath => $composableBuilder(
    column: $table.portPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemName => $composableBuilder(
    column: $table.itemName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FittingsTableOrderingComposer
    extends Composer<_$PilotDatabase, $FittingsTable> {
  $$FittingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ownedShipId => $composableBuilder(
    column: $table.ownedShipId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get portPath => $composableBuilder(
    column: $table.portPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemName => $composableBuilder(
    column: $table.itemName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FittingsTableAnnotationComposer
    extends Composer<_$PilotDatabase, $FittingsTable> {
  $$FittingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ownedShipId => $composableBuilder(
    column: $table.ownedShipId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get portPath =>
      $composableBuilder(column: $table.portPath, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get itemName =>
      $composableBuilder(column: $table.itemName, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$FittingsTableTableManager
    extends
        RootTableManager<
          _$PilotDatabase,
          $FittingsTable,
          FittingRow,
          $$FittingsTableFilterComposer,
          $$FittingsTableOrderingComposer,
          $$FittingsTableAnnotationComposer,
          $$FittingsTableCreateCompanionBuilder,
          $$FittingsTableUpdateCompanionBuilder,
          (
            FittingRow,
            BaseReferences<_$PilotDatabase, $FittingsTable, FittingRow>,
          ),
          FittingRow,
          PrefetchHooks Function()
        > {
  $$FittingsTableTableManager(_$PilotDatabase db, $FittingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FittingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FittingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FittingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ownedShipId = const Value.absent(),
                Value<String> portPath = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<String> itemName = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FittingsCompanion(
                ownedShipId: ownedShipId,
                portPath: portPath,
                itemId: itemId,
                itemName: itemName,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ownedShipId,
                required String portPath,
                required String itemId,
                required String itemName,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => FittingsCompanion.insert(
                ownedShipId: ownedShipId,
                portPath: portPath,
                itemId: itemId,
                itemName: itemName,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FittingsTable, FittingRow>(table),
                  BaseReferences<_$PilotDatabase, $FittingsTable, FittingRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FittingsTableProcessedTableManager =
    ProcessedTableManager<
      _$PilotDatabase,
      $FittingsTable,
      FittingRow,
      $$FittingsTableFilterComposer,
      $$FittingsTableOrderingComposer,
      $$FittingsTableAnnotationComposer,
      $$FittingsTableCreateCompanionBuilder,
      $$FittingsTableUpdateCompanionBuilder,
      (FittingRow, BaseReferences<_$PilotDatabase, $FittingsTable, FittingRow>),
      FittingRow,
      PrefetchHooks Function()
    >;
typedef $$CargoHoldsTableCreateCompanionBuilder =
    CargoHoldsCompanion Function({
      required String id,
      required String commodityId,
      required String name,
      required double scu,
      Value<String?> locationId,
      Value<String?> locationName,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$CargoHoldsTableUpdateCompanionBuilder =
    CargoHoldsCompanion Function({
      Value<String> id,
      Value<String> commodityId,
      Value<String> name,
      Value<double> scu,
      Value<String?> locationId,
      Value<String?> locationName,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$CargoHoldsTableFilterComposer
    extends Composer<_$PilotDatabase, $CargoHoldsTable> {
  $$CargoHoldsTableFilterComposer({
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

  ColumnFilters<String> get commodityId => $composableBuilder(
    column: $table.commodityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get scu => $composableBuilder(
    column: $table.scu,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locationName => $composableBuilder(
    column: $table.locationName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CargoHoldsTableOrderingComposer
    extends Composer<_$PilotDatabase, $CargoHoldsTable> {
  $$CargoHoldsTableOrderingComposer({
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

  ColumnOrderings<String> get commodityId => $composableBuilder(
    column: $table.commodityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get scu => $composableBuilder(
    column: $table.scu,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locationName => $composableBuilder(
    column: $table.locationName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CargoHoldsTableAnnotationComposer
    extends Composer<_$PilotDatabase, $CargoHoldsTable> {
  $$CargoHoldsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get commodityId => $composableBuilder(
    column: $table.commodityId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<double> get scu =>
      $composableBuilder(column: $table.scu, builder: (column) => column);

  GeneratedColumn<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get locationName => $composableBuilder(
    column: $table.locationName,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$CargoHoldsTableTableManager
    extends
        RootTableManager<
          _$PilotDatabase,
          $CargoHoldsTable,
          CargoRow,
          $$CargoHoldsTableFilterComposer,
          $$CargoHoldsTableOrderingComposer,
          $$CargoHoldsTableAnnotationComposer,
          $$CargoHoldsTableCreateCompanionBuilder,
          $$CargoHoldsTableUpdateCompanionBuilder,
          (
            CargoRow,
            BaseReferences<_$PilotDatabase, $CargoHoldsTable, CargoRow>,
          ),
          CargoRow,
          PrefetchHooks Function()
        > {
  $$CargoHoldsTableTableManager(_$PilotDatabase db, $CargoHoldsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CargoHoldsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CargoHoldsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CargoHoldsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> commodityId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<double> scu = const Value.absent(),
                Value<String?> locationId = const Value.absent(),
                Value<String?> locationName = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CargoHoldsCompanion(
                id: id,
                commodityId: commodityId,
                name: name,
                scu: scu,
                locationId: locationId,
                locationName: locationName,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String commodityId,
                required String name,
                required double scu,
                Value<String?> locationId = const Value.absent(),
                Value<String?> locationName = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => CargoHoldsCompanion.insert(
                id: id,
                commodityId: commodityId,
                name: name,
                scu: scu,
                locationId: locationId,
                locationName: locationName,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CargoHoldsTable, CargoRow>(table),
                  BaseReferences<_$PilotDatabase, $CargoHoldsTable, CargoRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CargoHoldsTableProcessedTableManager =
    ProcessedTableManager<
      _$PilotDatabase,
      $CargoHoldsTable,
      CargoRow,
      $$CargoHoldsTableFilterComposer,
      $$CargoHoldsTableOrderingComposer,
      $$CargoHoldsTableAnnotationComposer,
      $$CargoHoldsTableCreateCompanionBuilder,
      $$CargoHoldsTableUpdateCompanionBuilder,
      (CargoRow, BaseReferences<_$PilotDatabase, $CargoHoldsTable, CargoRow>),
      CargoRow,
      PrefetchHooks Function()
    >;
typedef $$InventoryItemsTableCreateCompanionBuilder =
    InventoryItemsCompanion Function({
      required String itemId,
      required String name,
      required int quantity,
      Value<String> locationId,
      Value<String?> locationName,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$InventoryItemsTableUpdateCompanionBuilder =
    InventoryItemsCompanion Function({
      Value<String> itemId,
      Value<String> name,
      Value<int> quantity,
      Value<String> locationId,
      Value<String?> locationName,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$InventoryItemsTableFilterComposer
    extends Composer<_$PilotDatabase, $InventoryItemsTable> {
  $$InventoryItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locationName => $composableBuilder(
    column: $table.locationName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$InventoryItemsTableOrderingComposer
    extends Composer<_$PilotDatabase, $InventoryItemsTable> {
  $$InventoryItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locationName => $composableBuilder(
    column: $table.locationName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$InventoryItemsTableAnnotationComposer
    extends Composer<_$PilotDatabase, $InventoryItemsTable> {
  $$InventoryItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get locationName => $composableBuilder(
    column: $table.locationName,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$InventoryItemsTableTableManager
    extends
        RootTableManager<
          _$PilotDatabase,
          $InventoryItemsTable,
          InventoryRow,
          $$InventoryItemsTableFilterComposer,
          $$InventoryItemsTableOrderingComposer,
          $$InventoryItemsTableAnnotationComposer,
          $$InventoryItemsTableCreateCompanionBuilder,
          $$InventoryItemsTableUpdateCompanionBuilder,
          (
            InventoryRow,
            BaseReferences<_$PilotDatabase, $InventoryItemsTable, InventoryRow>,
          ),
          InventoryRow,
          PrefetchHooks Function()
        > {
  $$InventoryItemsTableTableManager(
    _$PilotDatabase db,
    $InventoryItemsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InventoryItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InventoryItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InventoryItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> itemId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> quantity = const Value.absent(),
                Value<String> locationId = const Value.absent(),
                Value<String?> locationName = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InventoryItemsCompanion(
                itemId: itemId,
                name: name,
                quantity: quantity,
                locationId: locationId,
                locationName: locationName,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String itemId,
                required String name,
                required int quantity,
                Value<String> locationId = const Value.absent(),
                Value<String?> locationName = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => InventoryItemsCompanion.insert(
                itemId: itemId,
                name: name,
                quantity: quantity,
                locationId: locationId,
                locationName: locationName,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$InventoryItemsTable, InventoryRow>(table),
                  BaseReferences<
                    _$PilotDatabase,
                    $InventoryItemsTable,
                    InventoryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$InventoryItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$PilotDatabase,
      $InventoryItemsTable,
      InventoryRow,
      $$InventoryItemsTableFilterComposer,
      $$InventoryItemsTableOrderingComposer,
      $$InventoryItemsTableAnnotationComposer,
      $$InventoryItemsTableCreateCompanionBuilder,
      $$InventoryItemsTableUpdateCompanionBuilder,
      (
        InventoryRow,
        BaseReferences<_$PilotDatabase, $InventoryItemsTable, InventoryRow>,
      ),
      InventoryRow,
      PrefetchHooks Function()
    >;
typedef $$OwnedBlueprintsTableCreateCompanionBuilder =
    OwnedBlueprintsCompanion Function({
      required String blueprintId,
      required String name,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$OwnedBlueprintsTableUpdateCompanionBuilder =
    OwnedBlueprintsCompanion Function({
      Value<String> blueprintId,
      Value<String> name,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$OwnedBlueprintsTableFilterComposer
    extends Composer<_$PilotDatabase, $OwnedBlueprintsTable> {
  $$OwnedBlueprintsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get blueprintId => $composableBuilder(
    column: $table.blueprintId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OwnedBlueprintsTableOrderingComposer
    extends Composer<_$PilotDatabase, $OwnedBlueprintsTable> {
  $$OwnedBlueprintsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get blueprintId => $composableBuilder(
    column: $table.blueprintId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OwnedBlueprintsTableAnnotationComposer
    extends Composer<_$PilotDatabase, $OwnedBlueprintsTable> {
  $$OwnedBlueprintsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get blueprintId => $composableBuilder(
    column: $table.blueprintId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$OwnedBlueprintsTableTableManager
    extends
        RootTableManager<
          _$PilotDatabase,
          $OwnedBlueprintsTable,
          OwnedBlueprintRow,
          $$OwnedBlueprintsTableFilterComposer,
          $$OwnedBlueprintsTableOrderingComposer,
          $$OwnedBlueprintsTableAnnotationComposer,
          $$OwnedBlueprintsTableCreateCompanionBuilder,
          $$OwnedBlueprintsTableUpdateCompanionBuilder,
          (
            OwnedBlueprintRow,
            BaseReferences<
              _$PilotDatabase,
              $OwnedBlueprintsTable,
              OwnedBlueprintRow
            >,
          ),
          OwnedBlueprintRow,
          PrefetchHooks Function()
        > {
  $$OwnedBlueprintsTableTableManager(
    _$PilotDatabase db,
    $OwnedBlueprintsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OwnedBlueprintsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OwnedBlueprintsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OwnedBlueprintsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> blueprintId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OwnedBlueprintsCompanion(
                blueprintId: blueprintId,
                name: name,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String blueprintId,
                required String name,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => OwnedBlueprintsCompanion.insert(
                blueprintId: blueprintId,
                name: name,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OwnedBlueprintsTable, OwnedBlueprintRow>(table),
                  BaseReferences<
                    _$PilotDatabase,
                    $OwnedBlueprintsTable,
                    OwnedBlueprintRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OwnedBlueprintsTableProcessedTableManager =
    ProcessedTableManager<
      _$PilotDatabase,
      $OwnedBlueprintsTable,
      OwnedBlueprintRow,
      $$OwnedBlueprintsTableFilterComposer,
      $$OwnedBlueprintsTableOrderingComposer,
      $$OwnedBlueprintsTableAnnotationComposer,
      $$OwnedBlueprintsTableCreateCompanionBuilder,
      $$OwnedBlueprintsTableUpdateCompanionBuilder,
      (
        OwnedBlueprintRow,
        BaseReferences<
          _$PilotDatabase,
          $OwnedBlueprintsTable,
          OwnedBlueprintRow
        >,
      ),
      OwnedBlueprintRow,
      PrefetchHooks Function()
    >;
typedef $$ProfileChangesTableCreateCompanionBuilder =
    ProfileChangesCompanion Function({
      required String id,
      required String source,
      Value<String?> utterance,
      required String summary,
      required String rows,
      required DateTime at,
      required int seq,
      Value<bool> undone,
      Value<int> rowid,
    });
typedef $$ProfileChangesTableUpdateCompanionBuilder =
    ProfileChangesCompanion Function({
      Value<String> id,
      Value<String> source,
      Value<String?> utterance,
      Value<String> summary,
      Value<String> rows,
      Value<DateTime> at,
      Value<int> seq,
      Value<bool> undone,
      Value<int> rowid,
    });

class $$ProfileChangesTableFilterComposer
    extends Composer<_$PilotDatabase, $ProfileChangesTable> {
  $$ProfileChangesTableFilterComposer({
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

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get utterance => $composableBuilder(
    column: $table.utterance,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rows => $composableBuilder(
    column: $table.rows,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get undone => $composableBuilder(
    column: $table.undone,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProfileChangesTableOrderingComposer
    extends Composer<_$PilotDatabase, $ProfileChangesTable> {
  $$ProfileChangesTableOrderingComposer({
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

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get utterance => $composableBuilder(
    column: $table.utterance,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rows => $composableBuilder(
    column: $table.rows,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get undone => $composableBuilder(
    column: $table.undone,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProfileChangesTableAnnotationComposer
    extends Composer<_$PilotDatabase, $ProfileChangesTable> {
  $$ProfileChangesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get utterance =>
      $composableBuilder(column: $table.utterance, builder: (column) => column);

  GeneratedColumn<String> get summary =>
      $composableBuilder(column: $table.summary, builder: (column) => column);

  GeneratedColumn<String> get rows =>
      $composableBuilder(column: $table.rows, builder: (column) => column);

  GeneratedColumn<DateTime> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<bool> get undone =>
      $composableBuilder(column: $table.undone, builder: (column) => column);
}

class $$ProfileChangesTableTableManager
    extends
        RootTableManager<
          _$PilotDatabase,
          $ProfileChangesTable,
          ProfileChangeRow,
          $$ProfileChangesTableFilterComposer,
          $$ProfileChangesTableOrderingComposer,
          $$ProfileChangesTableAnnotationComposer,
          $$ProfileChangesTableCreateCompanionBuilder,
          $$ProfileChangesTableUpdateCompanionBuilder,
          (
            ProfileChangeRow,
            BaseReferences<
              _$PilotDatabase,
              $ProfileChangesTable,
              ProfileChangeRow
            >,
          ),
          ProfileChangeRow,
          PrefetchHooks Function()
        > {
  $$ProfileChangesTableTableManager(
    _$PilotDatabase db,
    $ProfileChangesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProfileChangesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProfileChangesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProfileChangesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> utterance = const Value.absent(),
                Value<String> summary = const Value.absent(),
                Value<String> rows = const Value.absent(),
                Value<DateTime> at = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<bool> undone = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfileChangesCompanion(
                id: id,
                source: source,
                utterance: utterance,
                summary: summary,
                rows: rows,
                at: at,
                seq: seq,
                undone: undone,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String source,
                Value<String?> utterance = const Value.absent(),
                required String summary,
                required String rows,
                required DateTime at,
                required int seq,
                Value<bool> undone = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfileChangesCompanion.insert(
                id: id,
                source: source,
                utterance: utterance,
                summary: summary,
                rows: rows,
                at: at,
                seq: seq,
                undone: undone,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProfileChangesTable, ProfileChangeRow>(table),
                  BaseReferences<
                    _$PilotDatabase,
                    $ProfileChangesTable,
                    ProfileChangeRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProfileChangesTableProcessedTableManager =
    ProcessedTableManager<
      _$PilotDatabase,
      $ProfileChangesTable,
      ProfileChangeRow,
      $$ProfileChangesTableFilterComposer,
      $$ProfileChangesTableOrderingComposer,
      $$ProfileChangesTableAnnotationComposer,
      $$ProfileChangesTableCreateCompanionBuilder,
      $$ProfileChangesTableUpdateCompanionBuilder,
      (
        ProfileChangeRow,
        BaseReferences<_$PilotDatabase, $ProfileChangesTable, ProfileChangeRow>,
      ),
      ProfileChangeRow,
      PrefetchHooks Function()
    >;
typedef $$PersonalLoadoutsTableCreateCompanionBuilder =
    PersonalLoadoutsCompanion Function({
      required String id,
      required String name,
      Value<bool> wearing,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$PersonalLoadoutsTableUpdateCompanionBuilder =
    PersonalLoadoutsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<bool> wearing,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$PersonalLoadoutsTableFilterComposer
    extends Composer<_$PilotDatabase, $PersonalLoadoutsTable> {
  $$PersonalLoadoutsTableFilterComposer({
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

  ColumnFilters<bool> get wearing => $composableBuilder(
    column: $table.wearing,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PersonalLoadoutsTableOrderingComposer
    extends Composer<_$PilotDatabase, $PersonalLoadoutsTable> {
  $$PersonalLoadoutsTableOrderingComposer({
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

  ColumnOrderings<bool> get wearing => $composableBuilder(
    column: $table.wearing,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PersonalLoadoutsTableAnnotationComposer
    extends Composer<_$PilotDatabase, $PersonalLoadoutsTable> {
  $$PersonalLoadoutsTableAnnotationComposer({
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

  GeneratedColumn<bool> get wearing =>
      $composableBuilder(column: $table.wearing, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PersonalLoadoutsTableTableManager
    extends
        RootTableManager<
          _$PilotDatabase,
          $PersonalLoadoutsTable,
          PersonalLoadoutRow,
          $$PersonalLoadoutsTableFilterComposer,
          $$PersonalLoadoutsTableOrderingComposer,
          $$PersonalLoadoutsTableAnnotationComposer,
          $$PersonalLoadoutsTableCreateCompanionBuilder,
          $$PersonalLoadoutsTableUpdateCompanionBuilder,
          (
            PersonalLoadoutRow,
            BaseReferences<
              _$PilotDatabase,
              $PersonalLoadoutsTable,
              PersonalLoadoutRow
            >,
          ),
          PersonalLoadoutRow,
          PrefetchHooks Function()
        > {
  $$PersonalLoadoutsTableTableManager(
    _$PilotDatabase db,
    $PersonalLoadoutsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PersonalLoadoutsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PersonalLoadoutsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PersonalLoadoutsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<bool> wearing = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PersonalLoadoutsCompanion(
                id: id,
                name: name,
                wearing: wearing,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<bool> wearing = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PersonalLoadoutsCompanion.insert(
                id: id,
                name: name,
                wearing: wearing,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PersonalLoadoutsTable, PersonalLoadoutRow>(
                    table,
                  ),
                  BaseReferences<
                    _$PilotDatabase,
                    $PersonalLoadoutsTable,
                    PersonalLoadoutRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PersonalLoadoutsTableProcessedTableManager =
    ProcessedTableManager<
      _$PilotDatabase,
      $PersonalLoadoutsTable,
      PersonalLoadoutRow,
      $$PersonalLoadoutsTableFilterComposer,
      $$PersonalLoadoutsTableOrderingComposer,
      $$PersonalLoadoutsTableAnnotationComposer,
      $$PersonalLoadoutsTableCreateCompanionBuilder,
      $$PersonalLoadoutsTableUpdateCompanionBuilder,
      (
        PersonalLoadoutRow,
        BaseReferences<
          _$PilotDatabase,
          $PersonalLoadoutsTable,
          PersonalLoadoutRow
        >,
      ),
      PersonalLoadoutRow,
      PrefetchHooks Function()
    >;
typedef $$GearFittingsTableCreateCompanionBuilder =
    GearFittingsCompanion Function({
      required String loadoutId,
      required String slotPath,
      required String itemId,
      required String itemName,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$GearFittingsTableUpdateCompanionBuilder =
    GearFittingsCompanion Function({
      Value<String> loadoutId,
      Value<String> slotPath,
      Value<String> itemId,
      Value<String> itemName,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$GearFittingsTableFilterComposer
    extends Composer<_$PilotDatabase, $GearFittingsTable> {
  $$GearFittingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get loadoutId => $composableBuilder(
    column: $table.loadoutId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get slotPath => $composableBuilder(
    column: $table.slotPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemName => $composableBuilder(
    column: $table.itemName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$GearFittingsTableOrderingComposer
    extends Composer<_$PilotDatabase, $GearFittingsTable> {
  $$GearFittingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get loadoutId => $composableBuilder(
    column: $table.loadoutId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get slotPath => $composableBuilder(
    column: $table.slotPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemName => $composableBuilder(
    column: $table.itemName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$GearFittingsTableAnnotationComposer
    extends Composer<_$PilotDatabase, $GearFittingsTable> {
  $$GearFittingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get loadoutId =>
      $composableBuilder(column: $table.loadoutId, builder: (column) => column);

  GeneratedColumn<String> get slotPath =>
      $composableBuilder(column: $table.slotPath, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get itemName =>
      $composableBuilder(column: $table.itemName, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$GearFittingsTableTableManager
    extends
        RootTableManager<
          _$PilotDatabase,
          $GearFittingsTable,
          GearFittingRow,
          $$GearFittingsTableFilterComposer,
          $$GearFittingsTableOrderingComposer,
          $$GearFittingsTableAnnotationComposer,
          $$GearFittingsTableCreateCompanionBuilder,
          $$GearFittingsTableUpdateCompanionBuilder,
          (
            GearFittingRow,
            BaseReferences<_$PilotDatabase, $GearFittingsTable, GearFittingRow>,
          ),
          GearFittingRow,
          PrefetchHooks Function()
        > {
  $$GearFittingsTableTableManager(_$PilotDatabase db, $GearFittingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GearFittingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GearFittingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GearFittingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> loadoutId = const Value.absent(),
                Value<String> slotPath = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<String> itemName = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GearFittingsCompanion(
                loadoutId: loadoutId,
                slotPath: slotPath,
                itemId: itemId,
                itemName: itemName,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String loadoutId,
                required String slotPath,
                required String itemId,
                required String itemName,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => GearFittingsCompanion.insert(
                loadoutId: loadoutId,
                slotPath: slotPath,
                itemId: itemId,
                itemName: itemName,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GearFittingsTable, GearFittingRow>(table),
                  BaseReferences<
                    _$PilotDatabase,
                    $GearFittingsTable,
                    GearFittingRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$GearFittingsTableProcessedTableManager =
    ProcessedTableManager<
      _$PilotDatabase,
      $GearFittingsTable,
      GearFittingRow,
      $$GearFittingsTableFilterComposer,
      $$GearFittingsTableOrderingComposer,
      $$GearFittingsTableAnnotationComposer,
      $$GearFittingsTableCreateCompanionBuilder,
      $$GearFittingsTableUpdateCompanionBuilder,
      (
        GearFittingRow,
        BaseReferences<_$PilotDatabase, $GearFittingsTable, GearFittingRow>,
      ),
      GearFittingRow,
      PrefetchHooks Function()
    >;
typedef $$PartQualitiesTableCreateCompanionBuilder =
    PartQualitiesCompanion Function({
      required String ownedShipId,
      required String portPath,
      required String itemId,
      required int quality,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$PartQualitiesTableUpdateCompanionBuilder =
    PartQualitiesCompanion Function({
      Value<String> ownedShipId,
      Value<String> portPath,
      Value<String> itemId,
      Value<int> quality,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$PartQualitiesTableFilterComposer
    extends Composer<_$PilotDatabase, $PartQualitiesTable> {
  $$PartQualitiesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ownedShipId => $composableBuilder(
    column: $table.ownedShipId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get portPath => $composableBuilder(
    column: $table.portPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get quality => $composableBuilder(
    column: $table.quality,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PartQualitiesTableOrderingComposer
    extends Composer<_$PilotDatabase, $PartQualitiesTable> {
  $$PartQualitiesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ownedShipId => $composableBuilder(
    column: $table.ownedShipId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get portPath => $composableBuilder(
    column: $table.portPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get quality => $composableBuilder(
    column: $table.quality,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PartQualitiesTableAnnotationComposer
    extends Composer<_$PilotDatabase, $PartQualitiesTable> {
  $$PartQualitiesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ownedShipId => $composableBuilder(
    column: $table.ownedShipId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get portPath =>
      $composableBuilder(column: $table.portPath, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<int> get quality =>
      $composableBuilder(column: $table.quality, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PartQualitiesTableTableManager
    extends
        RootTableManager<
          _$PilotDatabase,
          $PartQualitiesTable,
          PartQualityRow,
          $$PartQualitiesTableFilterComposer,
          $$PartQualitiesTableOrderingComposer,
          $$PartQualitiesTableAnnotationComposer,
          $$PartQualitiesTableCreateCompanionBuilder,
          $$PartQualitiesTableUpdateCompanionBuilder,
          (
            PartQualityRow,
            BaseReferences<
              _$PilotDatabase,
              $PartQualitiesTable,
              PartQualityRow
            >,
          ),
          PartQualityRow,
          PrefetchHooks Function()
        > {
  $$PartQualitiesTableTableManager(
    _$PilotDatabase db,
    $PartQualitiesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PartQualitiesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PartQualitiesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PartQualitiesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ownedShipId = const Value.absent(),
                Value<String> portPath = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<int> quality = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PartQualitiesCompanion(
                ownedShipId: ownedShipId,
                portPath: portPath,
                itemId: itemId,
                quality: quality,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ownedShipId,
                required String portPath,
                required String itemId,
                required int quality,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PartQualitiesCompanion.insert(
                ownedShipId: ownedShipId,
                portPath: portPath,
                itemId: itemId,
                quality: quality,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PartQualitiesTable, PartQualityRow>(table),
                  BaseReferences<
                    _$PilotDatabase,
                    $PartQualitiesTable,
                    PartQualityRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PartQualitiesTableProcessedTableManager =
    ProcessedTableManager<
      _$PilotDatabase,
      $PartQualitiesTable,
      PartQualityRow,
      $$PartQualitiesTableFilterComposer,
      $$PartQualitiesTableOrderingComposer,
      $$PartQualitiesTableAnnotationComposer,
      $$PartQualitiesTableCreateCompanionBuilder,
      $$PartQualitiesTableUpdateCompanionBuilder,
      (
        PartQualityRow,
        BaseReferences<_$PilotDatabase, $PartQualitiesTable, PartQualityRow>,
      ),
      PartQualityRow,
      PrefetchHooks Function()
    >;
typedef $$StorageLocationsTableCreateCompanionBuilder =
    StorageLocationsCompanion Function({
      required String locationId,
      required String name,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$StorageLocationsTableUpdateCompanionBuilder =
    StorageLocationsCompanion Function({
      Value<String> locationId,
      Value<String> name,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$StorageLocationsTableFilterComposer
    extends Composer<_$PilotDatabase, $StorageLocationsTable> {
  $$StorageLocationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StorageLocationsTableOrderingComposer
    extends Composer<_$PilotDatabase, $StorageLocationsTable> {
  $$StorageLocationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StorageLocationsTableAnnotationComposer
    extends Composer<_$PilotDatabase, $StorageLocationsTable> {
  $$StorageLocationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$StorageLocationsTableTableManager
    extends
        RootTableManager<
          _$PilotDatabase,
          $StorageLocationsTable,
          StorageLocationRow,
          $$StorageLocationsTableFilterComposer,
          $$StorageLocationsTableOrderingComposer,
          $$StorageLocationsTableAnnotationComposer,
          $$StorageLocationsTableCreateCompanionBuilder,
          $$StorageLocationsTableUpdateCompanionBuilder,
          (
            StorageLocationRow,
            BaseReferences<
              _$PilotDatabase,
              $StorageLocationsTable,
              StorageLocationRow
            >,
          ),
          StorageLocationRow,
          PrefetchHooks Function()
        > {
  $$StorageLocationsTableTableManager(
    _$PilotDatabase db,
    $StorageLocationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StorageLocationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StorageLocationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StorageLocationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> locationId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StorageLocationsCompanion(
                locationId: locationId,
                name: name,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String locationId,
                required String name,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => StorageLocationsCompanion.insert(
                locationId: locationId,
                name: name,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StorageLocationsTable, StorageLocationRow>(
                    table,
                  ),
                  BaseReferences<
                    _$PilotDatabase,
                    $StorageLocationsTable,
                    StorageLocationRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StorageLocationsTableProcessedTableManager =
    ProcessedTableManager<
      _$PilotDatabase,
      $StorageLocationsTable,
      StorageLocationRow,
      $$StorageLocationsTableFilterComposer,
      $$StorageLocationsTableOrderingComposer,
      $$StorageLocationsTableAnnotationComposer,
      $$StorageLocationsTableCreateCompanionBuilder,
      $$StorageLocationsTableUpdateCompanionBuilder,
      (
        StorageLocationRow,
        BaseReferences<
          _$PilotDatabase,
          $StorageLocationsTable,
          StorageLocationRow
        >,
      ),
      StorageLocationRow,
      PrefetchHooks Function()
    >;

class $PilotDatabaseManager {
  final _$PilotDatabase _db;
  $PilotDatabaseManager(this._db);
  $$OwnedShipsTableTableManager get ownedShips =>
      $$OwnedShipsTableTableManager(_db, _db.ownedShips);
  $$FittingsTableTableManager get fittings =>
      $$FittingsTableTableManager(_db, _db.fittings);
  $$CargoHoldsTableTableManager get cargoHolds =>
      $$CargoHoldsTableTableManager(_db, _db.cargoHolds);
  $$InventoryItemsTableTableManager get inventoryItems =>
      $$InventoryItemsTableTableManager(_db, _db.inventoryItems);
  $$OwnedBlueprintsTableTableManager get ownedBlueprints =>
      $$OwnedBlueprintsTableTableManager(_db, _db.ownedBlueprints);
  $$ProfileChangesTableTableManager get profileChanges =>
      $$ProfileChangesTableTableManager(_db, _db.profileChanges);
  $$PersonalLoadoutsTableTableManager get personalLoadouts =>
      $$PersonalLoadoutsTableTableManager(_db, _db.personalLoadouts);
  $$GearFittingsTableTableManager get gearFittings =>
      $$GearFittingsTableTableManager(_db, _db.gearFittings);
  $$PartQualitiesTableTableManager get partQualities =>
      $$PartQualitiesTableTableManager(_db, _db.partQualities);
  $$StorageLocationsTableTableManager get storageLocations =>
      $$StorageLocationsTableTableManager(_db, _db.storageLocations);
}
