// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $ManufacturersTable extends Manufacturers
    with TableInfo<$ManufacturersTable, Manufacturer> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ManufacturersTable(this.attachedDatabase, [this._alias]);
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
  @override
  List<GeneratedColumn> get $columns => [id, name];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'manufacturers';
  @override
  VerificationContext validateIntegrity(
    Insertable<Manufacturer> instance, {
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
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Manufacturer map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Manufacturer(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
    );
  }

  @override
  $ManufacturersTable createAlias(String alias) {
    return $ManufacturersTable(attachedDatabase, alias);
  }
}

class Manufacturer extends DataClass implements Insertable<Manufacturer> {
  final String id;
  final String name;
  const Manufacturer({required this.id, required this.name});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    return map;
  }

  ManufacturersCompanion toCompanion(bool nullToAbsent) {
    return ManufacturersCompanion(id: Value(id), name: Value(name));
  }

  factory Manufacturer.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Manufacturer(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
    };
  }

  Manufacturer copyWith({String? id, String? name}) =>
      Manufacturer(id: id ?? this.id, name: name ?? this.name);
  Manufacturer copyWithCompanion(ManufacturersCompanion data) {
    return Manufacturer(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Manufacturer(')
          ..write('id: $id, ')
          ..write('name: $name')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Manufacturer && other.id == this.id && other.name == this.name);
}

class ManufacturersCompanion extends UpdateCompanion<Manufacturer> {
  final Value<String> id;
  final Value<String> name;
  final Value<int> rowid;
  const ManufacturersCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ManufacturersCompanion.insert({
    required String id,
    required String name,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<Manufacturer> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ManufacturersCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<int>? rowid,
  }) {
    return ManufacturersCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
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
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ManufacturersCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ItemsTable extends Items with TableInfo<$ItemsTable, Item> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ItemsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nameNormMeta = const VerificationMeta(
    'nameNorm',
  );
  @override
  late final GeneratedColumn<String> nameNorm = GeneratedColumn<String>(
    'name_norm',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _familyMeta = const VerificationMeta('family');
  @override
  late final GeneratedColumn<String> family = GeneratedColumn<String>(
    'family',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subTypeMeta = const VerificationMeta(
    'subType',
  );
  @override
  late final GeneratedColumn<String> subType = GeneratedColumn<String>(
    'sub_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _gradeMeta = const VerificationMeta('grade');
  @override
  late final GeneratedColumn<String> grade = GeneratedColumn<String>(
    'grade',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _manufacturerIdMeta = const VerificationMeta(
    'manufacturerId',
  );
  @override
  late final GeneratedColumn<String> manufacturerId = GeneratedColumn<String>(
    'manufacturer_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    nameNorm,
    family,
    kind,
    type,
    subType,
    size,
    grade,
    manufacturerId,
    description,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'items';
  @override
  VerificationContext validateIntegrity(
    Insertable<Item> instance, {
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
    if (data.containsKey('name_norm')) {
      context.handle(
        _nameNormMeta,
        nameNorm.isAcceptableOrUnknown(data['name_norm']!, _nameNormMeta),
      );
    } else if (isInserting) {
      context.missing(_nameNormMeta);
    }
    if (data.containsKey('family')) {
      context.handle(
        _familyMeta,
        family.isAcceptableOrUnknown(data['family']!, _familyMeta),
      );
    } else if (isInserting) {
      context.missing(_familyMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('sub_type')) {
      context.handle(
        _subTypeMeta,
        subType.isAcceptableOrUnknown(data['sub_type']!, _subTypeMeta),
      );
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    }
    if (data.containsKey('grade')) {
      context.handle(
        _gradeMeta,
        grade.isAcceptableOrUnknown(data['grade']!, _gradeMeta),
      );
    }
    if (data.containsKey('manufacturer_id')) {
      context.handle(
        _manufacturerIdMeta,
        manufacturerId.isAcceptableOrUnknown(
          data['manufacturer_id']!,
          _manufacturerIdMeta,
        ),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_descriptionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Item map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Item(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      nameNorm: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_norm'],
      )!,
      family: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}family'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      subType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sub_type'],
      ),
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      ),
      grade: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}grade'],
      ),
      manufacturerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}manufacturer_id'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      )!,
    );
  }

  @override
  $ItemsTable createAlias(String alias) {
    return $ItemsTable(attachedDatabase, alias);
  }
}

class Item extends DataClass implements Insertable<Item> {
  /// scunpacked `className`.
  final String id;
  final String name;
  final String nameNorm;

  /// e.g. `'KLWE:WeaponGun:LaserRepeater'`.
  final String family;

  /// [ItemKind.name].
  final String kind;
  final String type;
  final String? subType;
  final int? size;
  final String? grade;
  final String? manufacturerId;
  final String description;
  const Item({
    required this.id,
    required this.name,
    required this.nameNorm,
    required this.family,
    required this.kind,
    required this.type,
    this.subType,
    this.size,
    this.grade,
    this.manufacturerId,
    required this.description,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['name_norm'] = Variable<String>(nameNorm);
    map['family'] = Variable<String>(family);
    map['kind'] = Variable<String>(kind);
    map['type'] = Variable<String>(type);
    if (!nullToAbsent || subType != null) {
      map['sub_type'] = Variable<String>(subType);
    }
    if (!nullToAbsent || size != null) {
      map['size'] = Variable<int>(size);
    }
    if (!nullToAbsent || grade != null) {
      map['grade'] = Variable<String>(grade);
    }
    if (!nullToAbsent || manufacturerId != null) {
      map['manufacturer_id'] = Variable<String>(manufacturerId);
    }
    map['description'] = Variable<String>(description);
    return map;
  }

  ItemsCompanion toCompanion(bool nullToAbsent) {
    return ItemsCompanion(
      id: Value(id),
      name: Value(name),
      nameNorm: Value(nameNorm),
      family: Value(family),
      kind: Value(kind),
      type: Value(type),
      subType: subType == null && nullToAbsent
          ? const Value.absent()
          : Value(subType),
      size: size == null && nullToAbsent ? const Value.absent() : Value(size),
      grade: grade == null && nullToAbsent
          ? const Value.absent()
          : Value(grade),
      manufacturerId: manufacturerId == null && nullToAbsent
          ? const Value.absent()
          : Value(manufacturerId),
      description: Value(description),
    );
  }

  factory Item.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Item(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      nameNorm: serializer.fromJson<String>(json['nameNorm']),
      family: serializer.fromJson<String>(json['family']),
      kind: serializer.fromJson<String>(json['kind']),
      type: serializer.fromJson<String>(json['type']),
      subType: serializer.fromJson<String?>(json['subType']),
      size: serializer.fromJson<int?>(json['size']),
      grade: serializer.fromJson<String?>(json['grade']),
      manufacturerId: serializer.fromJson<String?>(json['manufacturerId']),
      description: serializer.fromJson<String>(json['description']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'nameNorm': serializer.toJson<String>(nameNorm),
      'family': serializer.toJson<String>(family),
      'kind': serializer.toJson<String>(kind),
      'type': serializer.toJson<String>(type),
      'subType': serializer.toJson<String?>(subType),
      'size': serializer.toJson<int?>(size),
      'grade': serializer.toJson<String?>(grade),
      'manufacturerId': serializer.toJson<String?>(manufacturerId),
      'description': serializer.toJson<String>(description),
    };
  }

  Item copyWith({
    String? id,
    String? name,
    String? nameNorm,
    String? family,
    String? kind,
    String? type,
    Value<String?> subType = const Value.absent(),
    Value<int?> size = const Value.absent(),
    Value<String?> grade = const Value.absent(),
    Value<String?> manufacturerId = const Value.absent(),
    String? description,
  }) => Item(
    id: id ?? this.id,
    name: name ?? this.name,
    nameNorm: nameNorm ?? this.nameNorm,
    family: family ?? this.family,
    kind: kind ?? this.kind,
    type: type ?? this.type,
    subType: subType.present ? subType.value : this.subType,
    size: size.present ? size.value : this.size,
    grade: grade.present ? grade.value : this.grade,
    manufacturerId: manufacturerId.present
        ? manufacturerId.value
        : this.manufacturerId,
    description: description ?? this.description,
  );
  Item copyWithCompanion(ItemsCompanion data) {
    return Item(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      nameNorm: data.nameNorm.present ? data.nameNorm.value : this.nameNorm,
      family: data.family.present ? data.family.value : this.family,
      kind: data.kind.present ? data.kind.value : this.kind,
      type: data.type.present ? data.type.value : this.type,
      subType: data.subType.present ? data.subType.value : this.subType,
      size: data.size.present ? data.size.value : this.size,
      grade: data.grade.present ? data.grade.value : this.grade,
      manufacturerId: data.manufacturerId.present
          ? data.manufacturerId.value
          : this.manufacturerId,
      description: data.description.present
          ? data.description.value
          : this.description,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Item(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('nameNorm: $nameNorm, ')
          ..write('family: $family, ')
          ..write('kind: $kind, ')
          ..write('type: $type, ')
          ..write('subType: $subType, ')
          ..write('size: $size, ')
          ..write('grade: $grade, ')
          ..write('manufacturerId: $manufacturerId, ')
          ..write('description: $description')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    nameNorm,
    family,
    kind,
    type,
    subType,
    size,
    grade,
    manufacturerId,
    description,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Item &&
          other.id == this.id &&
          other.name == this.name &&
          other.nameNorm == this.nameNorm &&
          other.family == this.family &&
          other.kind == this.kind &&
          other.type == this.type &&
          other.subType == this.subType &&
          other.size == this.size &&
          other.grade == this.grade &&
          other.manufacturerId == this.manufacturerId &&
          other.description == this.description);
}

class ItemsCompanion extends UpdateCompanion<Item> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> nameNorm;
  final Value<String> family;
  final Value<String> kind;
  final Value<String> type;
  final Value<String?> subType;
  final Value<int?> size;
  final Value<String?> grade;
  final Value<String?> manufacturerId;
  final Value<String> description;
  final Value<int> rowid;
  const ItemsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.nameNorm = const Value.absent(),
    this.family = const Value.absent(),
    this.kind = const Value.absent(),
    this.type = const Value.absent(),
    this.subType = const Value.absent(),
    this.size = const Value.absent(),
    this.grade = const Value.absent(),
    this.manufacturerId = const Value.absent(),
    this.description = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ItemsCompanion.insert({
    required String id,
    required String name,
    required String nameNorm,
    required String family,
    required String kind,
    required String type,
    this.subType = const Value.absent(),
    this.size = const Value.absent(),
    this.grade = const Value.absent(),
    this.manufacturerId = const Value.absent(),
    required String description,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       nameNorm = Value(nameNorm),
       family = Value(family),
       kind = Value(kind),
       type = Value(type),
       description = Value(description);
  static Insertable<Item> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? nameNorm,
    Expression<String>? family,
    Expression<String>? kind,
    Expression<String>? type,
    Expression<String>? subType,
    Expression<int>? size,
    Expression<String>? grade,
    Expression<String>? manufacturerId,
    Expression<String>? description,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (nameNorm != null) 'name_norm': nameNorm,
      if (family != null) 'family': family,
      if (kind != null) 'kind': kind,
      if (type != null) 'type': type,
      if (subType != null) 'sub_type': subType,
      if (size != null) 'size': size,
      if (grade != null) 'grade': grade,
      if (manufacturerId != null) 'manufacturer_id': manufacturerId,
      if (description != null) 'description': description,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? nameNorm,
    Value<String>? family,
    Value<String>? kind,
    Value<String>? type,
    Value<String?>? subType,
    Value<int?>? size,
    Value<String?>? grade,
    Value<String?>? manufacturerId,
    Value<String>? description,
    Value<int>? rowid,
  }) {
    return ItemsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      nameNorm: nameNorm ?? this.nameNorm,
      family: family ?? this.family,
      kind: kind ?? this.kind,
      type: type ?? this.type,
      subType: subType ?? this.subType,
      size: size ?? this.size,
      grade: grade ?? this.grade,
      manufacturerId: manufacturerId ?? this.manufacturerId,
      description: description ?? this.description,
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
    if (nameNorm.present) {
      map['name_norm'] = Variable<String>(nameNorm.value);
    }
    if (family.present) {
      map['family'] = Variable<String>(family.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (subType.present) {
      map['sub_type'] = Variable<String>(subType.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (grade.present) {
      map['grade'] = Variable<String>(grade.value);
    }
    if (manufacturerId.present) {
      map['manufacturer_id'] = Variable<String>(manufacturerId.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ItemsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('nameNorm: $nameNorm, ')
          ..write('family: $family, ')
          ..write('kind: $kind, ')
          ..write('type: $type, ')
          ..write('subType: $subType, ')
          ..write('size: $size, ')
          ..write('grade: $grade, ')
          ..write('manufacturerId: $manufacturerId, ')
          ..write('description: $description, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ShipsTable extends Ships with TableInfo<$ShipsTable, Ship> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShipsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nameNormMeta = const VerificationMeta(
    'nameNorm',
  );
  @override
  late final GeneratedColumn<String> nameNorm = GeneratedColumn<String>(
    'name_norm',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _manufacturerIdMeta = const VerificationMeta(
    'manufacturerId',
  );
  @override
  late final GeneratedColumn<String> manufacturerId = GeneratedColumn<String>(
    'manufacturer_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
    'role',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _careerMeta = const VerificationMeta('career');
  @override
  late final GeneratedColumn<String> career = GeneratedColumn<String>(
    'career',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sizeClassMeta = const VerificationMeta(
    'sizeClass',
  );
  @override
  late final GeneratedColumn<String> sizeClass = GeneratedColumn<String>(
    'size_class',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hardpointSummaryMeta = const VerificationMeta(
    'hardpointSummary',
  );
  @override
  late final GeneratedColumn<String> hardpointSummary = GeneratedColumn<String>(
    'hardpoint_summary',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    nameNorm,
    manufacturerId,
    role,
    career,
    sizeClass,
    description,
    hardpointSummary,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ships';
  @override
  VerificationContext validateIntegrity(
    Insertable<Ship> instance, {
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
    if (data.containsKey('name_norm')) {
      context.handle(
        _nameNormMeta,
        nameNorm.isAcceptableOrUnknown(data['name_norm']!, _nameNormMeta),
      );
    } else if (isInserting) {
      context.missing(_nameNormMeta);
    }
    if (data.containsKey('manufacturer_id')) {
      context.handle(
        _manufacturerIdMeta,
        manufacturerId.isAcceptableOrUnknown(
          data['manufacturer_id']!,
          _manufacturerIdMeta,
        ),
      );
    }
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    } else if (isInserting) {
      context.missing(_roleMeta);
    }
    if (data.containsKey('career')) {
      context.handle(
        _careerMeta,
        career.isAcceptableOrUnknown(data['career']!, _careerMeta),
      );
    }
    if (data.containsKey('size_class')) {
      context.handle(
        _sizeClassMeta,
        sizeClass.isAcceptableOrUnknown(data['size_class']!, _sizeClassMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_descriptionMeta);
    }
    if (data.containsKey('hardpoint_summary')) {
      context.handle(
        _hardpointSummaryMeta,
        hardpointSummary.isAcceptableOrUnknown(
          data['hardpoint_summary']!,
          _hardpointSummaryMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hardpointSummaryMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Ship map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Ship(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      nameNorm: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_norm'],
      )!,
      manufacturerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}manufacturer_id'],
      ),
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      )!,
      career: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}career'],
      ),
      sizeClass: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}size_class'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      )!,
      hardpointSummary: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hardpoint_summary'],
      )!,
    );
  }

  @override
  $ShipsTable createAlias(String alias) {
    return $ShipsTable(attachedDatabase, alias);
  }
}

class Ship extends DataClass implements Insertable<Ship> {
  final String id;
  final String name;
  final String nameNorm;
  final String? manufacturerId;
  final String role;
  final String? career;
  final String? sizeClass;
  final String description;
  final String hardpointSummary;
  const Ship({
    required this.id,
    required this.name,
    required this.nameNorm,
    this.manufacturerId,
    required this.role,
    this.career,
    this.sizeClass,
    required this.description,
    required this.hardpointSummary,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['name_norm'] = Variable<String>(nameNorm);
    if (!nullToAbsent || manufacturerId != null) {
      map['manufacturer_id'] = Variable<String>(manufacturerId);
    }
    map['role'] = Variable<String>(role);
    if (!nullToAbsent || career != null) {
      map['career'] = Variable<String>(career);
    }
    if (!nullToAbsent || sizeClass != null) {
      map['size_class'] = Variable<String>(sizeClass);
    }
    map['description'] = Variable<String>(description);
    map['hardpoint_summary'] = Variable<String>(hardpointSummary);
    return map;
  }

  ShipsCompanion toCompanion(bool nullToAbsent) {
    return ShipsCompanion(
      id: Value(id),
      name: Value(name),
      nameNorm: Value(nameNorm),
      manufacturerId: manufacturerId == null && nullToAbsent
          ? const Value.absent()
          : Value(manufacturerId),
      role: Value(role),
      career: career == null && nullToAbsent
          ? const Value.absent()
          : Value(career),
      sizeClass: sizeClass == null && nullToAbsent
          ? const Value.absent()
          : Value(sizeClass),
      description: Value(description),
      hardpointSummary: Value(hardpointSummary),
    );
  }

  factory Ship.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Ship(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      nameNorm: serializer.fromJson<String>(json['nameNorm']),
      manufacturerId: serializer.fromJson<String?>(json['manufacturerId']),
      role: serializer.fromJson<String>(json['role']),
      career: serializer.fromJson<String?>(json['career']),
      sizeClass: serializer.fromJson<String?>(json['sizeClass']),
      description: serializer.fromJson<String>(json['description']),
      hardpointSummary: serializer.fromJson<String>(json['hardpointSummary']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'nameNorm': serializer.toJson<String>(nameNorm),
      'manufacturerId': serializer.toJson<String?>(manufacturerId),
      'role': serializer.toJson<String>(role),
      'career': serializer.toJson<String?>(career),
      'sizeClass': serializer.toJson<String?>(sizeClass),
      'description': serializer.toJson<String>(description),
      'hardpointSummary': serializer.toJson<String>(hardpointSummary),
    };
  }

  Ship copyWith({
    String? id,
    String? name,
    String? nameNorm,
    Value<String?> manufacturerId = const Value.absent(),
    String? role,
    Value<String?> career = const Value.absent(),
    Value<String?> sizeClass = const Value.absent(),
    String? description,
    String? hardpointSummary,
  }) => Ship(
    id: id ?? this.id,
    name: name ?? this.name,
    nameNorm: nameNorm ?? this.nameNorm,
    manufacturerId: manufacturerId.present
        ? manufacturerId.value
        : this.manufacturerId,
    role: role ?? this.role,
    career: career.present ? career.value : this.career,
    sizeClass: sizeClass.present ? sizeClass.value : this.sizeClass,
    description: description ?? this.description,
    hardpointSummary: hardpointSummary ?? this.hardpointSummary,
  );
  Ship copyWithCompanion(ShipsCompanion data) {
    return Ship(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      nameNorm: data.nameNorm.present ? data.nameNorm.value : this.nameNorm,
      manufacturerId: data.manufacturerId.present
          ? data.manufacturerId.value
          : this.manufacturerId,
      role: data.role.present ? data.role.value : this.role,
      career: data.career.present ? data.career.value : this.career,
      sizeClass: data.sizeClass.present ? data.sizeClass.value : this.sizeClass,
      description: data.description.present
          ? data.description.value
          : this.description,
      hardpointSummary: data.hardpointSummary.present
          ? data.hardpointSummary.value
          : this.hardpointSummary,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Ship(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('nameNorm: $nameNorm, ')
          ..write('manufacturerId: $manufacturerId, ')
          ..write('role: $role, ')
          ..write('career: $career, ')
          ..write('sizeClass: $sizeClass, ')
          ..write('description: $description, ')
          ..write('hardpointSummary: $hardpointSummary')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    nameNorm,
    manufacturerId,
    role,
    career,
    sizeClass,
    description,
    hardpointSummary,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Ship &&
          other.id == this.id &&
          other.name == this.name &&
          other.nameNorm == this.nameNorm &&
          other.manufacturerId == this.manufacturerId &&
          other.role == this.role &&
          other.career == this.career &&
          other.sizeClass == this.sizeClass &&
          other.description == this.description &&
          other.hardpointSummary == this.hardpointSummary);
}

class ShipsCompanion extends UpdateCompanion<Ship> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> nameNorm;
  final Value<String?> manufacturerId;
  final Value<String> role;
  final Value<String?> career;
  final Value<String?> sizeClass;
  final Value<String> description;
  final Value<String> hardpointSummary;
  final Value<int> rowid;
  const ShipsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.nameNorm = const Value.absent(),
    this.manufacturerId = const Value.absent(),
    this.role = const Value.absent(),
    this.career = const Value.absent(),
    this.sizeClass = const Value.absent(),
    this.description = const Value.absent(),
    this.hardpointSummary = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ShipsCompanion.insert({
    required String id,
    required String name,
    required String nameNorm,
    this.manufacturerId = const Value.absent(),
    required String role,
    this.career = const Value.absent(),
    this.sizeClass = const Value.absent(),
    required String description,
    required String hardpointSummary,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       nameNorm = Value(nameNorm),
       role = Value(role),
       description = Value(description),
       hardpointSummary = Value(hardpointSummary);
  static Insertable<Ship> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? nameNorm,
    Expression<String>? manufacturerId,
    Expression<String>? role,
    Expression<String>? career,
    Expression<String>? sizeClass,
    Expression<String>? description,
    Expression<String>? hardpointSummary,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (nameNorm != null) 'name_norm': nameNorm,
      if (manufacturerId != null) 'manufacturer_id': manufacturerId,
      if (role != null) 'role': role,
      if (career != null) 'career': career,
      if (sizeClass != null) 'size_class': sizeClass,
      if (description != null) 'description': description,
      if (hardpointSummary != null) 'hardpoint_summary': hardpointSummary,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ShipsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? nameNorm,
    Value<String?>? manufacturerId,
    Value<String>? role,
    Value<String?>? career,
    Value<String?>? sizeClass,
    Value<String>? description,
    Value<String>? hardpointSummary,
    Value<int>? rowid,
  }) {
    return ShipsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      nameNorm: nameNorm ?? this.nameNorm,
      manufacturerId: manufacturerId ?? this.manufacturerId,
      role: role ?? this.role,
      career: career ?? this.career,
      sizeClass: sizeClass ?? this.sizeClass,
      description: description ?? this.description,
      hardpointSummary: hardpointSummary ?? this.hardpointSummary,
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
    if (nameNorm.present) {
      map['name_norm'] = Variable<String>(nameNorm.value);
    }
    if (manufacturerId.present) {
      map['manufacturer_id'] = Variable<String>(manufacturerId.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (career.present) {
      map['career'] = Variable<String>(career.value);
    }
    if (sizeClass.present) {
      map['size_class'] = Variable<String>(sizeClass.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (hardpointSummary.present) {
      map['hardpoint_summary'] = Variable<String>(hardpointSummary.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShipsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('nameNorm: $nameNorm, ')
          ..write('manufacturerId: $manufacturerId, ')
          ..write('role: $role, ')
          ..write('career: $career, ')
          ..write('sizeClass: $sizeClass, ')
          ..write('description: $description, ')
          ..write('hardpointSummary: $hardpointSummary, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ShipLoadoutsTable extends ShipLoadouts
    with TableInfo<$ShipLoadoutsTable, ShipLoadout> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShipLoadoutsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _shipIdMeta = const VerificationMeta('shipId');
  @override
  late final GeneratedColumn<String> shipId = GeneratedColumn<String>(
    'ship_id',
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
  static const VerificationMeta _portMeta = const VerificationMeta('port');
  @override
  late final GeneratedColumn<String> port = GeneratedColumn<String>(
    'port',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [shipId, itemId, port];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ship_loadouts';
  @override
  VerificationContext validateIntegrity(
    Insertable<ShipLoadout> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('ship_id')) {
      context.handle(
        _shipIdMeta,
        shipId.isAcceptableOrUnknown(data['ship_id']!, _shipIdMeta),
      );
    } else if (isInserting) {
      context.missing(_shipIdMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('port')) {
      context.handle(
        _portMeta,
        port.isAcceptableOrUnknown(data['port']!, _portMeta),
      );
    } else if (isInserting) {
      context.missing(_portMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {shipId, itemId, port};
  @override
  ShipLoadout map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShipLoadout(
      shipId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ship_id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      port: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}port'],
      )!,
    );
  }

  @override
  $ShipLoadoutsTable createAlias(String alias) {
    return $ShipLoadoutsTable(attachedDatabase, alias);
  }
}

class ShipLoadout extends DataClass implements Insertable<ShipLoadout> {
  final String shipId;
  final String itemId;
  final String port;
  const ShipLoadout({
    required this.shipId,
    required this.itemId,
    required this.port,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['ship_id'] = Variable<String>(shipId);
    map['item_id'] = Variable<String>(itemId);
    map['port'] = Variable<String>(port);
    return map;
  }

  ShipLoadoutsCompanion toCompanion(bool nullToAbsent) {
    return ShipLoadoutsCompanion(
      shipId: Value(shipId),
      itemId: Value(itemId),
      port: Value(port),
    );
  }

  factory ShipLoadout.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShipLoadout(
      shipId: serializer.fromJson<String>(json['shipId']),
      itemId: serializer.fromJson<String>(json['itemId']),
      port: serializer.fromJson<String>(json['port']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'shipId': serializer.toJson<String>(shipId),
      'itemId': serializer.toJson<String>(itemId),
      'port': serializer.toJson<String>(port),
    };
  }

  ShipLoadout copyWith({String? shipId, String? itemId, String? port}) =>
      ShipLoadout(
        shipId: shipId ?? this.shipId,
        itemId: itemId ?? this.itemId,
        port: port ?? this.port,
      );
  ShipLoadout copyWithCompanion(ShipLoadoutsCompanion data) {
    return ShipLoadout(
      shipId: data.shipId.present ? data.shipId.value : this.shipId,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      port: data.port.present ? data.port.value : this.port,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShipLoadout(')
          ..write('shipId: $shipId, ')
          ..write('itemId: $itemId, ')
          ..write('port: $port')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(shipId, itemId, port);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShipLoadout &&
          other.shipId == this.shipId &&
          other.itemId == this.itemId &&
          other.port == this.port);
}

class ShipLoadoutsCompanion extends UpdateCompanion<ShipLoadout> {
  final Value<String> shipId;
  final Value<String> itemId;
  final Value<String> port;
  final Value<int> rowid;
  const ShipLoadoutsCompanion({
    this.shipId = const Value.absent(),
    this.itemId = const Value.absent(),
    this.port = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ShipLoadoutsCompanion.insert({
    required String shipId,
    required String itemId,
    required String port,
    this.rowid = const Value.absent(),
  }) : shipId = Value(shipId),
       itemId = Value(itemId),
       port = Value(port);
  static Insertable<ShipLoadout> custom({
    Expression<String>? shipId,
    Expression<String>? itemId,
    Expression<String>? port,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (shipId != null) 'ship_id': shipId,
      if (itemId != null) 'item_id': itemId,
      if (port != null) 'port': port,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ShipLoadoutsCompanion copyWith({
    Value<String>? shipId,
    Value<String>? itemId,
    Value<String>? port,
    Value<int>? rowid,
  }) {
    return ShipLoadoutsCompanion(
      shipId: shipId ?? this.shipId,
      itemId: itemId ?? this.itemId,
      port: port ?? this.port,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (shipId.present) {
      map['ship_id'] = Variable<String>(shipId.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (port.present) {
      map['port'] = Variable<String>(port.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShipLoadoutsCompanion(')
          ..write('shipId: $shipId, ')
          ..write('itemId: $itemId, ')
          ..write('port: $port, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocationsTable extends Locations
    with TableInfo<$LocationsTable, Location> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocationsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nameNormMeta = const VerificationMeta(
    'nameNorm',
  );
  @override
  late final GeneratedColumn<String> nameNorm = GeneratedColumn<String>(
    'name_norm',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  @override
  late final GeneratedColumn<String> parentId = GeneratedColumn<String>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, nameNorm, kind, parentId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'locations';
  @override
  VerificationContext validateIntegrity(
    Insertable<Location> instance, {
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
    if (data.containsKey('name_norm')) {
      context.handle(
        _nameNormMeta,
        nameNorm.isAcceptableOrUnknown(data['name_norm']!, _nameNormMeta),
      );
    } else if (isInserting) {
      context.missing(_nameNormMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Location map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Location(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      nameNorm: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_norm'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_id'],
      ),
    );
  }

  @override
  $LocationsTable createAlias(String alias) {
    return $LocationsTable(attachedDatabase, alias);
  }
}

class Location extends DataClass implements Insertable<Location> {
  final String id;
  final String name;
  final String nameNorm;

  /// Free text from the source: `system|planet|moon|station|asteroid_belt|
  /// lagrange|cluster|…`.
  final String kind;
  final String? parentId;
  const Location({
    required this.id,
    required this.name,
    required this.nameNorm,
    required this.kind,
    this.parentId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['name_norm'] = Variable<String>(nameNorm);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    return map;
  }

  LocationsCompanion toCompanion(bool nullToAbsent) {
    return LocationsCompanion(
      id: Value(id),
      name: Value(name),
      nameNorm: Value(nameNorm),
      kind: Value(kind),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
    );
  }

  factory Location.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Location(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      nameNorm: serializer.fromJson<String>(json['nameNorm']),
      kind: serializer.fromJson<String>(json['kind']),
      parentId: serializer.fromJson<String?>(json['parentId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'nameNorm': serializer.toJson<String>(nameNorm),
      'kind': serializer.toJson<String>(kind),
      'parentId': serializer.toJson<String?>(parentId),
    };
  }

  Location copyWith({
    String? id,
    String? name,
    String? nameNorm,
    String? kind,
    Value<String?> parentId = const Value.absent(),
  }) => Location(
    id: id ?? this.id,
    name: name ?? this.name,
    nameNorm: nameNorm ?? this.nameNorm,
    kind: kind ?? this.kind,
    parentId: parentId.present ? parentId.value : this.parentId,
  );
  Location copyWithCompanion(LocationsCompanion data) {
    return Location(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      nameNorm: data.nameNorm.present ? data.nameNorm.value : this.nameNorm,
      kind: data.kind.present ? data.kind.value : this.kind,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Location(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('nameNorm: $nameNorm, ')
          ..write('kind: $kind, ')
          ..write('parentId: $parentId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, nameNorm, kind, parentId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Location &&
          other.id == this.id &&
          other.name == this.name &&
          other.nameNorm == this.nameNorm &&
          other.kind == this.kind &&
          other.parentId == this.parentId);
}

class LocationsCompanion extends UpdateCompanion<Location> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> nameNorm;
  final Value<String> kind;
  final Value<String?> parentId;
  final Value<int> rowid;
  const LocationsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.nameNorm = const Value.absent(),
    this.kind = const Value.absent(),
    this.parentId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocationsCompanion.insert({
    required String id,
    required String name,
    required String nameNorm,
    required String kind,
    this.parentId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       nameNorm = Value(nameNorm),
       kind = Value(kind);
  static Insertable<Location> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? nameNorm,
    Expression<String>? kind,
    Expression<String>? parentId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (nameNorm != null) 'name_norm': nameNorm,
      if (kind != null) 'kind': kind,
      if (parentId != null) 'parent_id': parentId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocationsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? nameNorm,
    Value<String>? kind,
    Value<String?>? parentId,
    Value<int>? rowid,
  }) {
    return LocationsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      nameNorm: nameNorm ?? this.nameNorm,
      kind: kind ?? this.kind,
      parentId: parentId ?? this.parentId,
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
    if (nameNorm.present) {
      map['name_norm'] = Variable<String>(nameNorm.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocationsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('nameNorm: $nameNorm, ')
          ..write('kind: $kind, ')
          ..write('parentId: $parentId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ShopsTable extends Shops with TableInfo<$ShopsTable, Shop> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShopsTable(this.attachedDatabase, [this._alias]);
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
  @override
  List<GeneratedColumn> get $columns => [id, name, locationId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shops';
  @override
  VerificationContext validateIntegrity(
    Insertable<Shop> instance, {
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
    if (data.containsKey('location_id')) {
      context.handle(
        _locationIdMeta,
        locationId.isAcceptableOrUnknown(data['location_id']!, _locationIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Shop map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Shop(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      locationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location_id'],
      ),
    );
  }

  @override
  $ShopsTable createAlias(String alias) {
    return $ShopsTable(attachedDatabase, alias);
  }
}

class Shop extends DataClass implements Insertable<Shop> {
  final String id;
  final String name;
  final String? locationId;
  const Shop({required this.id, required this.name, this.locationId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || locationId != null) {
      map['location_id'] = Variable<String>(locationId);
    }
    return map;
  }

  ShopsCompanion toCompanion(bool nullToAbsent) {
    return ShopsCompanion(
      id: Value(id),
      name: Value(name),
      locationId: locationId == null && nullToAbsent
          ? const Value.absent()
          : Value(locationId),
    );
  }

  factory Shop.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Shop(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      locationId: serializer.fromJson<String?>(json['locationId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'locationId': serializer.toJson<String?>(locationId),
    };
  }

  Shop copyWith({
    String? id,
    String? name,
    Value<String?> locationId = const Value.absent(),
  }) => Shop(
    id: id ?? this.id,
    name: name ?? this.name,
    locationId: locationId.present ? locationId.value : this.locationId,
  );
  Shop copyWithCompanion(ShopsCompanion data) {
    return Shop(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      locationId: data.locationId.present
          ? data.locationId.value
          : this.locationId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Shop(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('locationId: $locationId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, locationId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Shop &&
          other.id == this.id &&
          other.name == this.name &&
          other.locationId == this.locationId);
}

class ShopsCompanion extends UpdateCompanion<Shop> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> locationId;
  final Value<int> rowid;
  const ShopsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.locationId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ShopsCompanion.insert({
    required String id,
    required String name,
    this.locationId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<Shop> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? locationId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (locationId != null) 'location_id': locationId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ShopsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String?>? locationId,
    Value<int>? rowid,
  }) {
    return ShopsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      locationId: locationId ?? this.locationId,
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
    if (locationId.present) {
      map['location_id'] = Variable<String>(locationId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShopsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('locationId: $locationId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ShopInventoryTable extends ShopInventory
    with TableInfo<$ShopInventoryTable, ShopInventoryData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShopInventoryTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _shopIdMeta = const VerificationMeta('shopId');
  @override
  late final GeneratedColumn<String> shopId = GeneratedColumn<String>(
    'shop_id',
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
  static const VerificationMeta _priceBuyMeta = const VerificationMeta(
    'priceBuy',
  );
  @override
  late final GeneratedColumn<double> priceBuy = GeneratedColumn<double>(
    'price_buy',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _priceSellMeta = const VerificationMeta(
    'priceSell',
  );
  @override
  late final GeneratedColumn<double> priceSell = GeneratedColumn<double>(
    'price_sell',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _priceRentMeta = const VerificationMeta(
    'priceRent',
  );
  @override
  late final GeneratedColumn<double> priceRent = GeneratedColumn<double>(
    'price_rent',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    shopId,
    itemId,
    priceBuy,
    priceSell,
    priceRent,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shop_inventory';
  @override
  VerificationContext validateIntegrity(
    Insertable<ShopInventoryData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('shop_id')) {
      context.handle(
        _shopIdMeta,
        shopId.isAcceptableOrUnknown(data['shop_id']!, _shopIdMeta),
      );
    } else if (isInserting) {
      context.missing(_shopIdMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('price_buy')) {
      context.handle(
        _priceBuyMeta,
        priceBuy.isAcceptableOrUnknown(data['price_buy']!, _priceBuyMeta),
      );
    }
    if (data.containsKey('price_sell')) {
      context.handle(
        _priceSellMeta,
        priceSell.isAcceptableOrUnknown(data['price_sell']!, _priceSellMeta),
      );
    }
    if (data.containsKey('price_rent')) {
      context.handle(
        _priceRentMeta,
        priceRent.isAcceptableOrUnknown(data['price_rent']!, _priceRentMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {shopId, itemId};
  @override
  ShopInventoryData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShopInventoryData(
      shopId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shop_id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      priceBuy: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}price_buy'],
      ),
      priceSell: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}price_sell'],
      ),
      priceRent: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}price_rent'],
      ),
    );
  }

  @override
  $ShopInventoryTable createAlias(String alias) {
    return $ShopInventoryTable(attachedDatabase, alias);
  }
}

class ShopInventoryData extends DataClass
    implements Insertable<ShopInventoryData> {
  final String shopId;

  /// The priced entity: an item, a commodity or a ship (`corpus_integrity`
  /// requires it to name exactly one).
  final String itemId;

  /// What the pilot pays ([priceBuy]), is paid ([priceSell]) or pays to rent
  /// ([priceRent], ships only). A terminal usually does one of them for a
  /// given entity — all nullable, never all null.
  final double? priceBuy;
  final double? priceSell;
  final double? priceRent;
  const ShopInventoryData({
    required this.shopId,
    required this.itemId,
    this.priceBuy,
    this.priceSell,
    this.priceRent,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['shop_id'] = Variable<String>(shopId);
    map['item_id'] = Variable<String>(itemId);
    if (!nullToAbsent || priceBuy != null) {
      map['price_buy'] = Variable<double>(priceBuy);
    }
    if (!nullToAbsent || priceSell != null) {
      map['price_sell'] = Variable<double>(priceSell);
    }
    if (!nullToAbsent || priceRent != null) {
      map['price_rent'] = Variable<double>(priceRent);
    }
    return map;
  }

  ShopInventoryCompanion toCompanion(bool nullToAbsent) {
    return ShopInventoryCompanion(
      shopId: Value(shopId),
      itemId: Value(itemId),
      priceBuy: priceBuy == null && nullToAbsent
          ? const Value.absent()
          : Value(priceBuy),
      priceSell: priceSell == null && nullToAbsent
          ? const Value.absent()
          : Value(priceSell),
      priceRent: priceRent == null && nullToAbsent
          ? const Value.absent()
          : Value(priceRent),
    );
  }

  factory ShopInventoryData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShopInventoryData(
      shopId: serializer.fromJson<String>(json['shopId']),
      itemId: serializer.fromJson<String>(json['itemId']),
      priceBuy: serializer.fromJson<double?>(json['priceBuy']),
      priceSell: serializer.fromJson<double?>(json['priceSell']),
      priceRent: serializer.fromJson<double?>(json['priceRent']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'shopId': serializer.toJson<String>(shopId),
      'itemId': serializer.toJson<String>(itemId),
      'priceBuy': serializer.toJson<double?>(priceBuy),
      'priceSell': serializer.toJson<double?>(priceSell),
      'priceRent': serializer.toJson<double?>(priceRent),
    };
  }

  ShopInventoryData copyWith({
    String? shopId,
    String? itemId,
    Value<double?> priceBuy = const Value.absent(),
    Value<double?> priceSell = const Value.absent(),
    Value<double?> priceRent = const Value.absent(),
  }) => ShopInventoryData(
    shopId: shopId ?? this.shopId,
    itemId: itemId ?? this.itemId,
    priceBuy: priceBuy.present ? priceBuy.value : this.priceBuy,
    priceSell: priceSell.present ? priceSell.value : this.priceSell,
    priceRent: priceRent.present ? priceRent.value : this.priceRent,
  );
  ShopInventoryData copyWithCompanion(ShopInventoryCompanion data) {
    return ShopInventoryData(
      shopId: data.shopId.present ? data.shopId.value : this.shopId,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      priceBuy: data.priceBuy.present ? data.priceBuy.value : this.priceBuy,
      priceSell: data.priceSell.present ? data.priceSell.value : this.priceSell,
      priceRent: data.priceRent.present ? data.priceRent.value : this.priceRent,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShopInventoryData(')
          ..write('shopId: $shopId, ')
          ..write('itemId: $itemId, ')
          ..write('priceBuy: $priceBuy, ')
          ..write('priceSell: $priceSell, ')
          ..write('priceRent: $priceRent')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(shopId, itemId, priceBuy, priceSell, priceRent);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShopInventoryData &&
          other.shopId == this.shopId &&
          other.itemId == this.itemId &&
          other.priceBuy == this.priceBuy &&
          other.priceSell == this.priceSell &&
          other.priceRent == this.priceRent);
}

class ShopInventoryCompanion extends UpdateCompanion<ShopInventoryData> {
  final Value<String> shopId;
  final Value<String> itemId;
  final Value<double?> priceBuy;
  final Value<double?> priceSell;
  final Value<double?> priceRent;
  final Value<int> rowid;
  const ShopInventoryCompanion({
    this.shopId = const Value.absent(),
    this.itemId = const Value.absent(),
    this.priceBuy = const Value.absent(),
    this.priceSell = const Value.absent(),
    this.priceRent = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ShopInventoryCompanion.insert({
    required String shopId,
    required String itemId,
    this.priceBuy = const Value.absent(),
    this.priceSell = const Value.absent(),
    this.priceRent = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : shopId = Value(shopId),
       itemId = Value(itemId);
  static Insertable<ShopInventoryData> custom({
    Expression<String>? shopId,
    Expression<String>? itemId,
    Expression<double>? priceBuy,
    Expression<double>? priceSell,
    Expression<double>? priceRent,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (shopId != null) 'shop_id': shopId,
      if (itemId != null) 'item_id': itemId,
      if (priceBuy != null) 'price_buy': priceBuy,
      if (priceSell != null) 'price_sell': priceSell,
      if (priceRent != null) 'price_rent': priceRent,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ShopInventoryCompanion copyWith({
    Value<String>? shopId,
    Value<String>? itemId,
    Value<double?>? priceBuy,
    Value<double?>? priceSell,
    Value<double?>? priceRent,
    Value<int>? rowid,
  }) {
    return ShopInventoryCompanion(
      shopId: shopId ?? this.shopId,
      itemId: itemId ?? this.itemId,
      priceBuy: priceBuy ?? this.priceBuy,
      priceSell: priceSell ?? this.priceSell,
      priceRent: priceRent ?? this.priceRent,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (shopId.present) {
      map['shop_id'] = Variable<String>(shopId.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (priceBuy.present) {
      map['price_buy'] = Variable<double>(priceBuy.value);
    }
    if (priceSell.present) {
      map['price_sell'] = Variable<double>(priceSell.value);
    }
    if (priceRent.present) {
      map['price_rent'] = Variable<double>(priceRent.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShopInventoryCompanion(')
          ..write('shopId: $shopId, ')
          ..write('itemId: $itemId, ')
          ..write('priceBuy: $priceBuy, ')
          ..write('priceSell: $priceSell, ')
          ..write('priceRent: $priceRent, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CommoditiesTable extends Commodities
    with TableInfo<$CommoditiesTable, Commodity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CommoditiesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nameNormMeta = const VerificationMeta(
    'nameNorm',
  );
  @override
  late final GeneratedColumn<String> nameNorm = GeneratedColumn<String>(
    'name_norm',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  @override
  List<GeneratedColumn> get $columns => [id, name, nameNorm, kind];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'commodities';
  @override
  VerificationContext validateIntegrity(
    Insertable<Commodity> instance, {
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
    if (data.containsKey('name_norm')) {
      context.handle(
        _nameNormMeta,
        nameNorm.isAcceptableOrUnknown(data['name_norm']!, _nameNormMeta),
      );
    } else if (isInserting) {
      context.missing(_nameNormMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Commodity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Commodity(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      nameNorm: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_norm'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
    );
  }

  @override
  $CommoditiesTable createAlias(String alias) {
    return $CommoditiesTable(attachedDatabase, alias);
  }
}

class Commodity extends DataClass implements Insertable<Commodity> {
  final String id;
  final String name;
  final String nameNorm;

  /// `mineral|gas|harvestable|trade`.
  final String kind;
  const Commodity({
    required this.id,
    required this.name,
    required this.nameNorm,
    required this.kind,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['name_norm'] = Variable<String>(nameNorm);
    map['kind'] = Variable<String>(kind);
    return map;
  }

  CommoditiesCompanion toCompanion(bool nullToAbsent) {
    return CommoditiesCompanion(
      id: Value(id),
      name: Value(name),
      nameNorm: Value(nameNorm),
      kind: Value(kind),
    );
  }

  factory Commodity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Commodity(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      nameNorm: serializer.fromJson<String>(json['nameNorm']),
      kind: serializer.fromJson<String>(json['kind']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'nameNorm': serializer.toJson<String>(nameNorm),
      'kind': serializer.toJson<String>(kind),
    };
  }

  Commodity copyWith({
    String? id,
    String? name,
    String? nameNorm,
    String? kind,
  }) => Commodity(
    id: id ?? this.id,
    name: name ?? this.name,
    nameNorm: nameNorm ?? this.nameNorm,
    kind: kind ?? this.kind,
  );
  Commodity copyWithCompanion(CommoditiesCompanion data) {
    return Commodity(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      nameNorm: data.nameNorm.present ? data.nameNorm.value : this.nameNorm,
      kind: data.kind.present ? data.kind.value : this.kind,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Commodity(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('nameNorm: $nameNorm, ')
          ..write('kind: $kind')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, nameNorm, kind);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Commodity &&
          other.id == this.id &&
          other.name == this.name &&
          other.nameNorm == this.nameNorm &&
          other.kind == this.kind);
}

class CommoditiesCompanion extends UpdateCompanion<Commodity> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> nameNorm;
  final Value<String> kind;
  final Value<int> rowid;
  const CommoditiesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.nameNorm = const Value.absent(),
    this.kind = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CommoditiesCompanion.insert({
    required String id,
    required String name,
    required String nameNorm,
    required String kind,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       nameNorm = Value(nameNorm),
       kind = Value(kind);
  static Insertable<Commodity> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? nameNorm,
    Expression<String>? kind,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (nameNorm != null) 'name_norm': nameNorm,
      if (kind != null) 'kind': kind,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CommoditiesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? nameNorm,
    Value<String>? kind,
    Value<int>? rowid,
  }) {
    return CommoditiesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      nameNorm: nameNorm ?? this.nameNorm,
      kind: kind ?? this.kind,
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
    if (nameNorm.present) {
      map['name_norm'] = Variable<String>(nameNorm.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CommoditiesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('nameNorm: $nameNorm, ')
          ..write('kind: $kind, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EntityAttributesTable extends EntityAttributes
    with TableInfo<$EntityAttributesTable, EntityAttribute> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EntityAttributesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _entityKindMeta = const VerificationMeta(
    'entityKind',
  );
  @override
  late final GeneratedColumn<String> entityKind = GeneratedColumn<String>(
    'entity_kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _measureMeta = const VerificationMeta(
    'measure',
  );
  @override
  late final GeneratedColumn<String> measure = GeneratedColumn<String>(
    'measure',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _numValueMeta = const VerificationMeta(
    'numValue',
  );
  @override
  late final GeneratedColumn<double> numValue = GeneratedColumn<double>(
    'num_value',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _textValueMeta = const VerificationMeta(
    'textValue',
  );
  @override
  late final GeneratedColumn<String> textValue = GeneratedColumn<String>(
    'text_value',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    entityKind,
    entityId,
    measure,
    numValue,
    textValue,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'entity_attributes';
  @override
  VerificationContext validateIntegrity(
    Insertable<EntityAttribute> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('entity_kind')) {
      context.handle(
        _entityKindMeta,
        entityKind.isAcceptableOrUnknown(data['entity_kind']!, _entityKindMeta),
      );
    } else if (isInserting) {
      context.missing(_entityKindMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('measure')) {
      context.handle(
        _measureMeta,
        measure.isAcceptableOrUnknown(data['measure']!, _measureMeta),
      );
    } else if (isInserting) {
      context.missing(_measureMeta);
    }
    if (data.containsKey('num_value')) {
      context.handle(
        _numValueMeta,
        numValue.isAcceptableOrUnknown(data['num_value']!, _numValueMeta),
      );
    }
    if (data.containsKey('text_value')) {
      context.handle(
        _textValueMeta,
        textValue.isAcceptableOrUnknown(data['text_value']!, _textValueMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {entityKind, entityId, measure};
  @override
  EntityAttribute map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EntityAttribute(
      entityKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_kind'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      measure: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}measure'],
      )!,
      numValue: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}num_value'],
      ),
      textValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text_value'],
      ),
    );
  }

  @override
  $EntityAttributesTable createAlias(String alias) {
    return $EntityAttributesTable(attachedDatabase, alias);
  }
}

class EntityAttribute extends DataClass implements Insertable<EntityAttribute> {
  /// [EntityKind.name] — `item|ship|commodity|location`.
  final String entityKind;
  final String entityId;

  /// [Measure.name].
  final String measure;
  final double? numValue;
  final String? textValue;
  const EntityAttribute({
    required this.entityKind,
    required this.entityId,
    required this.measure,
    this.numValue,
    this.textValue,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['entity_kind'] = Variable<String>(entityKind);
    map['entity_id'] = Variable<String>(entityId);
    map['measure'] = Variable<String>(measure);
    if (!nullToAbsent || numValue != null) {
      map['num_value'] = Variable<double>(numValue);
    }
    if (!nullToAbsent || textValue != null) {
      map['text_value'] = Variable<String>(textValue);
    }
    return map;
  }

  EntityAttributesCompanion toCompanion(bool nullToAbsent) {
    return EntityAttributesCompanion(
      entityKind: Value(entityKind),
      entityId: Value(entityId),
      measure: Value(measure),
      numValue: numValue == null && nullToAbsent
          ? const Value.absent()
          : Value(numValue),
      textValue: textValue == null && nullToAbsent
          ? const Value.absent()
          : Value(textValue),
    );
  }

  factory EntityAttribute.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EntityAttribute(
      entityKind: serializer.fromJson<String>(json['entityKind']),
      entityId: serializer.fromJson<String>(json['entityId']),
      measure: serializer.fromJson<String>(json['measure']),
      numValue: serializer.fromJson<double?>(json['numValue']),
      textValue: serializer.fromJson<String?>(json['textValue']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'entityKind': serializer.toJson<String>(entityKind),
      'entityId': serializer.toJson<String>(entityId),
      'measure': serializer.toJson<String>(measure),
      'numValue': serializer.toJson<double?>(numValue),
      'textValue': serializer.toJson<String?>(textValue),
    };
  }

  EntityAttribute copyWith({
    String? entityKind,
    String? entityId,
    String? measure,
    Value<double?> numValue = const Value.absent(),
    Value<String?> textValue = const Value.absent(),
  }) => EntityAttribute(
    entityKind: entityKind ?? this.entityKind,
    entityId: entityId ?? this.entityId,
    measure: measure ?? this.measure,
    numValue: numValue.present ? numValue.value : this.numValue,
    textValue: textValue.present ? textValue.value : this.textValue,
  );
  EntityAttribute copyWithCompanion(EntityAttributesCompanion data) {
    return EntityAttribute(
      entityKind: data.entityKind.present
          ? data.entityKind.value
          : this.entityKind,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      measure: data.measure.present ? data.measure.value : this.measure,
      numValue: data.numValue.present ? data.numValue.value : this.numValue,
      textValue: data.textValue.present ? data.textValue.value : this.textValue,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EntityAttribute(')
          ..write('entityKind: $entityKind, ')
          ..write('entityId: $entityId, ')
          ..write('measure: $measure, ')
          ..write('numValue: $numValue, ')
          ..write('textValue: $textValue')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(entityKind, entityId, measure, numValue, textValue);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EntityAttribute &&
          other.entityKind == this.entityKind &&
          other.entityId == this.entityId &&
          other.measure == this.measure &&
          other.numValue == this.numValue &&
          other.textValue == this.textValue);
}

class EntityAttributesCompanion extends UpdateCompanion<EntityAttribute> {
  final Value<String> entityKind;
  final Value<String> entityId;
  final Value<String> measure;
  final Value<double?> numValue;
  final Value<String?> textValue;
  final Value<int> rowid;
  const EntityAttributesCompanion({
    this.entityKind = const Value.absent(),
    this.entityId = const Value.absent(),
    this.measure = const Value.absent(),
    this.numValue = const Value.absent(),
    this.textValue = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EntityAttributesCompanion.insert({
    required String entityKind,
    required String entityId,
    required String measure,
    this.numValue = const Value.absent(),
    this.textValue = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : entityKind = Value(entityKind),
       entityId = Value(entityId),
       measure = Value(measure);
  static Insertable<EntityAttribute> custom({
    Expression<String>? entityKind,
    Expression<String>? entityId,
    Expression<String>? measure,
    Expression<double>? numValue,
    Expression<String>? textValue,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (entityKind != null) 'entity_kind': entityKind,
      if (entityId != null) 'entity_id': entityId,
      if (measure != null) 'measure': measure,
      if (numValue != null) 'num_value': numValue,
      if (textValue != null) 'text_value': textValue,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EntityAttributesCompanion copyWith({
    Value<String>? entityKind,
    Value<String>? entityId,
    Value<String>? measure,
    Value<double?>? numValue,
    Value<String?>? textValue,
    Value<int>? rowid,
  }) {
    return EntityAttributesCompanion(
      entityKind: entityKind ?? this.entityKind,
      entityId: entityId ?? this.entityId,
      measure: measure ?? this.measure,
      numValue: numValue ?? this.numValue,
      textValue: textValue ?? this.textValue,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (entityKind.present) {
      map['entity_kind'] = Variable<String>(entityKind.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (measure.present) {
      map['measure'] = Variable<String>(measure.value);
    }
    if (numValue.present) {
      map['num_value'] = Variable<double>(numValue.value);
    }
    if (textValue.present) {
      map['text_value'] = Variable<String>(textValue.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EntityAttributesCompanion(')
          ..write('entityKind: $entityKind, ')
          ..write('entityId: $entityId, ')
          ..write('measure: $measure, ')
          ..write('numValue: $numValue, ')
          ..write('textValue: $textValue, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MineableSitesTable extends MineableSites
    with TableInfo<$MineableSitesTable, MineableSite> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MineableSitesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [commodityId, locationId, note];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'mineable_sites';
  @override
  VerificationContext validateIntegrity(
    Insertable<MineableSite> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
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
    if (data.containsKey('location_id')) {
      context.handle(
        _locationIdMeta,
        locationId.isAcceptableOrUnknown(data['location_id']!, _locationIdMeta),
      );
    } else if (isInserting) {
      context.missing(_locationIdMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    } else if (isInserting) {
      context.missing(_noteMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {commodityId, locationId};
  @override
  MineableSite map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MineableSite(
      commodityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}commodity_id'],
      )!,
      locationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location_id'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
    );
  }

  @override
  $MineableSitesTable createAlias(String alias) {
    return $MineableSitesTable(attachedDatabase, alias);
  }
}

class MineableSite extends DataClass implements Insertable<MineableSite> {
  final String commodityId;
  final String locationId;
  final String note;
  const MineableSite({
    required this.commodityId,
    required this.locationId,
    required this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['commodity_id'] = Variable<String>(commodityId);
    map['location_id'] = Variable<String>(locationId);
    map['note'] = Variable<String>(note);
    return map;
  }

  MineableSitesCompanion toCompanion(bool nullToAbsent) {
    return MineableSitesCompanion(
      commodityId: Value(commodityId),
      locationId: Value(locationId),
      note: Value(note),
    );
  }

  factory MineableSite.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MineableSite(
      commodityId: serializer.fromJson<String>(json['commodityId']),
      locationId: serializer.fromJson<String>(json['locationId']),
      note: serializer.fromJson<String>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'commodityId': serializer.toJson<String>(commodityId),
      'locationId': serializer.toJson<String>(locationId),
      'note': serializer.toJson<String>(note),
    };
  }

  MineableSite copyWith({
    String? commodityId,
    String? locationId,
    String? note,
  }) => MineableSite(
    commodityId: commodityId ?? this.commodityId,
    locationId: locationId ?? this.locationId,
    note: note ?? this.note,
  );
  MineableSite copyWithCompanion(MineableSitesCompanion data) {
    return MineableSite(
      commodityId: data.commodityId.present
          ? data.commodityId.value
          : this.commodityId,
      locationId: data.locationId.present
          ? data.locationId.value
          : this.locationId,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MineableSite(')
          ..write('commodityId: $commodityId, ')
          ..write('locationId: $locationId, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(commodityId, locationId, note);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MineableSite &&
          other.commodityId == this.commodityId &&
          other.locationId == this.locationId &&
          other.note == this.note);
}

class MineableSitesCompanion extends UpdateCompanion<MineableSite> {
  final Value<String> commodityId;
  final Value<String> locationId;
  final Value<String> note;
  final Value<int> rowid;
  const MineableSitesCompanion({
    this.commodityId = const Value.absent(),
    this.locationId = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MineableSitesCompanion.insert({
    required String commodityId,
    required String locationId,
    required String note,
    this.rowid = const Value.absent(),
  }) : commodityId = Value(commodityId),
       locationId = Value(locationId),
       note = Value(note);
  static Insertable<MineableSite> custom({
    Expression<String>? commodityId,
    Expression<String>? locationId,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (commodityId != null) 'commodity_id': commodityId,
      if (locationId != null) 'location_id': locationId,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MineableSitesCompanion copyWith({
    Value<String>? commodityId,
    Value<String>? locationId,
    Value<String>? note,
    Value<int>? rowid,
  }) {
    return MineableSitesCompanion(
      commodityId: commodityId ?? this.commodityId,
      locationId: locationId ?? this.locationId,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (commodityId.present) {
      map['commodity_id'] = Variable<String>(commodityId.value);
    }
    if (locationId.present) {
      map['location_id'] = Variable<String>(locationId.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MineableSitesCompanion(')
          ..write('commodityId: $commodityId, ')
          ..write('locationId: $locationId, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LoreChunksTable extends LoreChunks
    with TableInfo<$LoreChunksTable, LoreChunk> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LoreChunksTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityRefMeta = const VerificationMeta(
    'entityRef',
  );
  @override
  late final GeneratedColumn<String> entityRef = GeneratedColumn<String>(
    'entity_ref',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceRefMeta = const VerificationMeta(
    'sourceRef',
  );
  @override
  late final GeneratedColumn<String> sourceRef = GeneratedColumn<String>(
    'source_ref',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _licenseMeta = const VerificationMeta(
    'license',
  );
  @override
  late final GeneratedColumn<String> license = GeneratedColumn<String>(
    'license',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _embeddingMeta = const VerificationMeta(
    'embedding',
  );
  @override
  late final GeneratedColumn<Uint8List> embedding = GeneratedColumn<Uint8List>(
    'embedding',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    entityRef,
    title,
    body,
    sourceRef,
    license,
    embedding,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'lore_chunks';
  @override
  VerificationContext validateIntegrity(
    Insertable<LoreChunk> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('entity_ref')) {
      context.handle(
        _entityRefMeta,
        entityRef.isAcceptableOrUnknown(data['entity_ref']!, _entityRefMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('source_ref')) {
      context.handle(
        _sourceRefMeta,
        sourceRef.isAcceptableOrUnknown(data['source_ref']!, _sourceRefMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceRefMeta);
    }
    if (data.containsKey('license')) {
      context.handle(
        _licenseMeta,
        license.isAcceptableOrUnknown(data['license']!, _licenseMeta),
      );
    } else if (isInserting) {
      context.missing(_licenseMeta);
    }
    if (data.containsKey('embedding')) {
      context.handle(
        _embeddingMeta,
        embedding.isAcceptableOrUnknown(data['embedding']!, _embeddingMeta),
      );
    } else if (isInserting) {
      context.missing(_embeddingMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LoreChunk map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LoreChunk(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      entityRef: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_ref'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      sourceRef: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_ref'],
      )!,
      license: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}license'],
      )!,
      embedding: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}embedding'],
      )!,
    );
  }

  @override
  $LoreChunksTable createAlias(String alias) {
    return $LoreChunksTable(attachedDatabase, alias);
  }
}

class LoreChunk extends DataClass implements Insertable<LoreChunk> {
  final int id;

  /// `item|ship|location|commodity|prose`.
  final String kind;
  final String? entityRef;
  final String title;
  final String body;
  final String sourceRef;

  /// `game-data|CC-BY-SA-4.0`.
  final String license;

  /// 384 × float32, little-endian.
  final Uint8List embedding;
  const LoreChunk({
    required this.id,
    required this.kind,
    this.entityRef,
    required this.title,
    required this.body,
    required this.sourceRef,
    required this.license,
    required this.embedding,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || entityRef != null) {
      map['entity_ref'] = Variable<String>(entityRef);
    }
    map['title'] = Variable<String>(title);
    map['body'] = Variable<String>(body);
    map['source_ref'] = Variable<String>(sourceRef);
    map['license'] = Variable<String>(license);
    map['embedding'] = Variable<Uint8List>(embedding);
    return map;
  }

  LoreChunksCompanion toCompanion(bool nullToAbsent) {
    return LoreChunksCompanion(
      id: Value(id),
      kind: Value(kind),
      entityRef: entityRef == null && nullToAbsent
          ? const Value.absent()
          : Value(entityRef),
      title: Value(title),
      body: Value(body),
      sourceRef: Value(sourceRef),
      license: Value(license),
      embedding: Value(embedding),
    );
  }

  factory LoreChunk.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LoreChunk(
      id: serializer.fromJson<int>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      entityRef: serializer.fromJson<String?>(json['entityRef']),
      title: serializer.fromJson<String>(json['title']),
      body: serializer.fromJson<String>(json['body']),
      sourceRef: serializer.fromJson<String>(json['sourceRef']),
      license: serializer.fromJson<String>(json['license']),
      embedding: serializer.fromJson<Uint8List>(json['embedding']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'kind': serializer.toJson<String>(kind),
      'entityRef': serializer.toJson<String?>(entityRef),
      'title': serializer.toJson<String>(title),
      'body': serializer.toJson<String>(body),
      'sourceRef': serializer.toJson<String>(sourceRef),
      'license': serializer.toJson<String>(license),
      'embedding': serializer.toJson<Uint8List>(embedding),
    };
  }

  LoreChunk copyWith({
    int? id,
    String? kind,
    Value<String?> entityRef = const Value.absent(),
    String? title,
    String? body,
    String? sourceRef,
    String? license,
    Uint8List? embedding,
  }) => LoreChunk(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    entityRef: entityRef.present ? entityRef.value : this.entityRef,
    title: title ?? this.title,
    body: body ?? this.body,
    sourceRef: sourceRef ?? this.sourceRef,
    license: license ?? this.license,
    embedding: embedding ?? this.embedding,
  );
  LoreChunk copyWithCompanion(LoreChunksCompanion data) {
    return LoreChunk(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      entityRef: data.entityRef.present ? data.entityRef.value : this.entityRef,
      title: data.title.present ? data.title.value : this.title,
      body: data.body.present ? data.body.value : this.body,
      sourceRef: data.sourceRef.present ? data.sourceRef.value : this.sourceRef,
      license: data.license.present ? data.license.value : this.license,
      embedding: data.embedding.present ? data.embedding.value : this.embedding,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LoreChunk(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('entityRef: $entityRef, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('sourceRef: $sourceRef, ')
          ..write('license: $license, ')
          ..write('embedding: $embedding')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    entityRef,
    title,
    body,
    sourceRef,
    license,
    $driftBlobEquality.hash(embedding),
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LoreChunk &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.entityRef == this.entityRef &&
          other.title == this.title &&
          other.body == this.body &&
          other.sourceRef == this.sourceRef &&
          other.license == this.license &&
          $driftBlobEquality.equals(other.embedding, this.embedding));
}

class LoreChunksCompanion extends UpdateCompanion<LoreChunk> {
  final Value<int> id;
  final Value<String> kind;
  final Value<String?> entityRef;
  final Value<String> title;
  final Value<String> body;
  final Value<String> sourceRef;
  final Value<String> license;
  final Value<Uint8List> embedding;
  const LoreChunksCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.entityRef = const Value.absent(),
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.sourceRef = const Value.absent(),
    this.license = const Value.absent(),
    this.embedding = const Value.absent(),
  });
  LoreChunksCompanion.insert({
    this.id = const Value.absent(),
    required String kind,
    this.entityRef = const Value.absent(),
    required String title,
    required String body,
    required String sourceRef,
    required String license,
    required Uint8List embedding,
  }) : kind = Value(kind),
       title = Value(title),
       body = Value(body),
       sourceRef = Value(sourceRef),
       license = Value(license),
       embedding = Value(embedding);
  static Insertable<LoreChunk> custom({
    Expression<int>? id,
    Expression<String>? kind,
    Expression<String>? entityRef,
    Expression<String>? title,
    Expression<String>? body,
    Expression<String>? sourceRef,
    Expression<String>? license,
    Expression<Uint8List>? embedding,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (entityRef != null) 'entity_ref': entityRef,
      if (title != null) 'title': title,
      if (body != null) 'body': body,
      if (sourceRef != null) 'source_ref': sourceRef,
      if (license != null) 'license': license,
      if (embedding != null) 'embedding': embedding,
    });
  }

  LoreChunksCompanion copyWith({
    Value<int>? id,
    Value<String>? kind,
    Value<String?>? entityRef,
    Value<String>? title,
    Value<String>? body,
    Value<String>? sourceRef,
    Value<String>? license,
    Value<Uint8List>? embedding,
  }) {
    return LoreChunksCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      entityRef: entityRef ?? this.entityRef,
      title: title ?? this.title,
      body: body ?? this.body,
      sourceRef: sourceRef ?? this.sourceRef,
      license: license ?? this.license,
      embedding: embedding ?? this.embedding,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (entityRef.present) {
      map['entity_ref'] = Variable<String>(entityRef.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (sourceRef.present) {
      map['source_ref'] = Variable<String>(sourceRef.value);
    }
    if (license.present) {
      map['license'] = Variable<String>(license.value);
    }
    if (embedding.present) {
      map['embedding'] = Variable<Uint8List>(embedding.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LoreChunksCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('entityRef: $entityRef, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('sourceRef: $sourceRef, ')
          ..write('license: $license, ')
          ..write('embedding: $embedding')
          ..write(')'))
        .toString();
  }
}

class $CorpusMetaTableTable extends CorpusMetaTable
    with TableInfo<$CorpusMetaTableTable, CorpusMetaEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CorpusMetaTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'corpus_meta_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<CorpusMetaEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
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
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  CorpusMetaEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CorpusMetaEntry(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $CorpusMetaTableTable createAlias(String alias) {
    return $CorpusMetaTableTable(attachedDatabase, alias);
  }
}

class CorpusMetaEntry extends DataClass implements Insertable<CorpusMetaEntry> {
  final String key;
  final String value;
  const CorpusMetaEntry({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  CorpusMetaTableCompanion toCompanion(bool nullToAbsent) {
    return CorpusMetaTableCompanion(key: Value(key), value: Value(value));
  }

  factory CorpusMetaEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CorpusMetaEntry(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  CorpusMetaEntry copyWith({String? key, String? value}) =>
      CorpusMetaEntry(key: key ?? this.key, value: value ?? this.value);
  CorpusMetaEntry copyWithCompanion(CorpusMetaTableCompanion data) {
    return CorpusMetaEntry(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CorpusMetaEntry(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CorpusMetaEntry &&
          other.key == this.key &&
          other.value == this.value);
}

class CorpusMetaTableCompanion extends UpdateCompanion<CorpusMetaEntry> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const CorpusMetaTableCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CorpusMetaTableCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<CorpusMetaEntry> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CorpusMetaTableCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return CorpusMetaTableCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CorpusMetaTableCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$UniverseDatabase extends GeneratedDatabase {
  _$UniverseDatabase(QueryExecutor e) : super(e);
  $UniverseDatabaseManager get managers => $UniverseDatabaseManager(this);
  late final $ManufacturersTable manufacturers = $ManufacturersTable(this);
  late final $ItemsTable items = $ItemsTable(this);
  late final $ShipsTable ships = $ShipsTable(this);
  late final $ShipLoadoutsTable shipLoadouts = $ShipLoadoutsTable(this);
  late final $LocationsTable locations = $LocationsTable(this);
  late final $ShopsTable shops = $ShopsTable(this);
  late final $ShopInventoryTable shopInventory = $ShopInventoryTable(this);
  late final $CommoditiesTable commodities = $CommoditiesTable(this);
  late final $EntityAttributesTable entityAttributes = $EntityAttributesTable(
    this,
  );
  late final $MineableSitesTable mineableSites = $MineableSitesTable(this);
  late final $LoreChunksTable loreChunks = $LoreChunksTable(this);
  late final $CorpusMetaTableTable corpusMetaTable = $CorpusMetaTableTable(
    this,
  );
  late final Index idxItemsNameNorm = Index(
    'idx_items_name_norm',
    'CREATE INDEX idx_items_name_norm ON items (name_norm)',
  );
  late final Index idxItemsFamily = Index(
    'idx_items_family',
    'CREATE INDEX idx_items_family ON items (family)',
  );
  late final Index idxShipsNameNorm = Index(
    'idx_ships_name_norm',
    'CREATE INDEX idx_ships_name_norm ON ships (name_norm)',
  );
  late final Index idxLocationsNameNorm = Index(
    'idx_locations_name_norm',
    'CREATE INDEX idx_locations_name_norm ON locations (name_norm)',
  );
  late final Index idxShopInventoryItem = Index(
    'idx_shop_inventory_item',
    'CREATE INDEX idx_shop_inventory_item ON shop_inventory (item_id)',
  );
  late final Index idxCommoditiesNameNorm = Index(
    'idx_commodities_name_norm',
    'CREATE INDEX idx_commodities_name_norm ON commodities (name_norm)',
  );
  late final Index idxEntityAttributesRank = Index(
    'idx_entity_attributes_rank',
    'CREATE INDEX idx_entity_attributes_rank ON entity_attributes (measure, entity_kind, num_value)',
  );
  late final Index idxLoreChunksEntityRef = Index(
    'idx_lore_chunks_entity_ref',
    'CREATE INDEX idx_lore_chunks_entity_ref ON lore_chunks (entity_ref)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    manufacturers,
    items,
    ships,
    shipLoadouts,
    locations,
    shops,
    shopInventory,
    commodities,
    entityAttributes,
    mineableSites,
    loreChunks,
    corpusMetaTable,
    idxItemsNameNorm,
    idxItemsFamily,
    idxShipsNameNorm,
    idxLocationsNameNorm,
    idxShopInventoryItem,
    idxCommoditiesNameNorm,
    idxEntityAttributesRank,
    idxLoreChunksEntityRef,
  ];
}

typedef $$ManufacturersTableCreateCompanionBuilder =
    ManufacturersCompanion Function({
      required String id,
      required String name,
      Value<int> rowid,
    });
typedef $$ManufacturersTableUpdateCompanionBuilder =
    ManufacturersCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<int> rowid,
    });

class $$ManufacturersTableFilterComposer
    extends Composer<_$UniverseDatabase, $ManufacturersTable> {
  $$ManufacturersTableFilterComposer({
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
}

class $$ManufacturersTableOrderingComposer
    extends Composer<_$UniverseDatabase, $ManufacturersTable> {
  $$ManufacturersTableOrderingComposer({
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
}

class $$ManufacturersTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $ManufacturersTable> {
  $$ManufacturersTableAnnotationComposer({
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
}

class $$ManufacturersTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $ManufacturersTable,
          Manufacturer,
          $$ManufacturersTableFilterComposer,
          $$ManufacturersTableOrderingComposer,
          $$ManufacturersTableAnnotationComposer,
          $$ManufacturersTableCreateCompanionBuilder,
          $$ManufacturersTableUpdateCompanionBuilder,
          (
            Manufacturer,
            BaseReferences<
              _$UniverseDatabase,
              $ManufacturersTable,
              Manufacturer
            >,
          ),
          Manufacturer,
          PrefetchHooks Function()
        > {
  $$ManufacturersTableTableManager(
    _$UniverseDatabase db,
    $ManufacturersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ManufacturersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ManufacturersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ManufacturersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ManufacturersCompanion(id: id, name: name, rowid: rowid),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<int> rowid = const Value.absent(),
              }) => ManufacturersCompanion.insert(
                id: id,
                name: name,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ManufacturersTable, Manufacturer>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $ManufacturersTable,
                    Manufacturer
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ManufacturersTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $ManufacturersTable,
      Manufacturer,
      $$ManufacturersTableFilterComposer,
      $$ManufacturersTableOrderingComposer,
      $$ManufacturersTableAnnotationComposer,
      $$ManufacturersTableCreateCompanionBuilder,
      $$ManufacturersTableUpdateCompanionBuilder,
      (
        Manufacturer,
        BaseReferences<_$UniverseDatabase, $ManufacturersTable, Manufacturer>,
      ),
      Manufacturer,
      PrefetchHooks Function()
    >;
typedef $$ItemsTableCreateCompanionBuilder =
    ItemsCompanion Function({
      required String id,
      required String name,
      required String nameNorm,
      required String family,
      required String kind,
      required String type,
      Value<String?> subType,
      Value<int?> size,
      Value<String?> grade,
      Value<String?> manufacturerId,
      required String description,
      Value<int> rowid,
    });
typedef $$ItemsTableUpdateCompanionBuilder =
    ItemsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> nameNorm,
      Value<String> family,
      Value<String> kind,
      Value<String> type,
      Value<String?> subType,
      Value<int?> size,
      Value<String?> grade,
      Value<String?> manufacturerId,
      Value<String> description,
      Value<int> rowid,
    });

class $$ItemsTableFilterComposer
    extends Composer<_$UniverseDatabase, $ItemsTable> {
  $$ItemsTableFilterComposer({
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

  ColumnFilters<String> get nameNorm => $composableBuilder(
    column: $table.nameNorm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get family => $composableBuilder(
    column: $table.family,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subType => $composableBuilder(
    column: $table.subType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get grade => $composableBuilder(
    column: $table.grade,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get manufacturerId => $composableBuilder(
    column: $table.manufacturerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ItemsTableOrderingComposer
    extends Composer<_$UniverseDatabase, $ItemsTable> {
  $$ItemsTableOrderingComposer({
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

  ColumnOrderings<String> get nameNorm => $composableBuilder(
    column: $table.nameNorm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get family => $composableBuilder(
    column: $table.family,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subType => $composableBuilder(
    column: $table.subType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get grade => $composableBuilder(
    column: $table.grade,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get manufacturerId => $composableBuilder(
    column: $table.manufacturerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ItemsTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $ItemsTable> {
  $$ItemsTableAnnotationComposer({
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

  GeneratedColumn<String> get nameNorm =>
      $composableBuilder(column: $table.nameNorm, builder: (column) => column);

  GeneratedColumn<String> get family =>
      $composableBuilder(column: $table.family, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get subType =>
      $composableBuilder(column: $table.subType, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<String> get grade =>
      $composableBuilder(column: $table.grade, builder: (column) => column);

  GeneratedColumn<String> get manufacturerId => $composableBuilder(
    column: $table.manufacturerId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );
}

class $$ItemsTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $ItemsTable,
          Item,
          $$ItemsTableFilterComposer,
          $$ItemsTableOrderingComposer,
          $$ItemsTableAnnotationComposer,
          $$ItemsTableCreateCompanionBuilder,
          $$ItemsTableUpdateCompanionBuilder,
          (Item, BaseReferences<_$UniverseDatabase, $ItemsTable, Item>),
          Item,
          PrefetchHooks Function()
        > {
  $$ItemsTableTableManager(_$UniverseDatabase db, $ItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> nameNorm = const Value.absent(),
                Value<String> family = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String?> subType = const Value.absent(),
                Value<int?> size = const Value.absent(),
                Value<String?> grade = const Value.absent(),
                Value<String?> manufacturerId = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ItemsCompanion(
                id: id,
                name: name,
                nameNorm: nameNorm,
                family: family,
                kind: kind,
                type: type,
                subType: subType,
                size: size,
                grade: grade,
                manufacturerId: manufacturerId,
                description: description,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String nameNorm,
                required String family,
                required String kind,
                required String type,
                Value<String?> subType = const Value.absent(),
                Value<int?> size = const Value.absent(),
                Value<String?> grade = const Value.absent(),
                Value<String?> manufacturerId = const Value.absent(),
                required String description,
                Value<int> rowid = const Value.absent(),
              }) => ItemsCompanion.insert(
                id: id,
                name: name,
                nameNorm: nameNorm,
                family: family,
                kind: kind,
                type: type,
                subType: subType,
                size: size,
                grade: grade,
                manufacturerId: manufacturerId,
                description: description,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ItemsTable, Item>(table),
                  BaseReferences<_$UniverseDatabase, $ItemsTable, Item>(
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

typedef $$ItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $ItemsTable,
      Item,
      $$ItemsTableFilterComposer,
      $$ItemsTableOrderingComposer,
      $$ItemsTableAnnotationComposer,
      $$ItemsTableCreateCompanionBuilder,
      $$ItemsTableUpdateCompanionBuilder,
      (Item, BaseReferences<_$UniverseDatabase, $ItemsTable, Item>),
      Item,
      PrefetchHooks Function()
    >;
typedef $$ShipsTableCreateCompanionBuilder =
    ShipsCompanion Function({
      required String id,
      required String name,
      required String nameNorm,
      Value<String?> manufacturerId,
      required String role,
      Value<String?> career,
      Value<String?> sizeClass,
      required String description,
      required String hardpointSummary,
      Value<int> rowid,
    });
typedef $$ShipsTableUpdateCompanionBuilder =
    ShipsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> nameNorm,
      Value<String?> manufacturerId,
      Value<String> role,
      Value<String?> career,
      Value<String?> sizeClass,
      Value<String> description,
      Value<String> hardpointSummary,
      Value<int> rowid,
    });

class $$ShipsTableFilterComposer
    extends Composer<_$UniverseDatabase, $ShipsTable> {
  $$ShipsTableFilterComposer({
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

  ColumnFilters<String> get nameNorm => $composableBuilder(
    column: $table.nameNorm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get manufacturerId => $composableBuilder(
    column: $table.manufacturerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get career => $composableBuilder(
    column: $table.career,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sizeClass => $composableBuilder(
    column: $table.sizeClass,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hardpointSummary => $composableBuilder(
    column: $table.hardpointSummary,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ShipsTableOrderingComposer
    extends Composer<_$UniverseDatabase, $ShipsTable> {
  $$ShipsTableOrderingComposer({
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

  ColumnOrderings<String> get nameNorm => $composableBuilder(
    column: $table.nameNorm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get manufacturerId => $composableBuilder(
    column: $table.manufacturerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get career => $composableBuilder(
    column: $table.career,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sizeClass => $composableBuilder(
    column: $table.sizeClass,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hardpointSummary => $composableBuilder(
    column: $table.hardpointSummary,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ShipsTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $ShipsTable> {
  $$ShipsTableAnnotationComposer({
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

  GeneratedColumn<String> get nameNorm =>
      $composableBuilder(column: $table.nameNorm, builder: (column) => column);

  GeneratedColumn<String> get manufacturerId => $composableBuilder(
    column: $table.manufacturerId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get career =>
      $composableBuilder(column: $table.career, builder: (column) => column);

  GeneratedColumn<String> get sizeClass =>
      $composableBuilder(column: $table.sizeClass, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get hardpointSummary => $composableBuilder(
    column: $table.hardpointSummary,
    builder: (column) => column,
  );
}

class $$ShipsTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $ShipsTable,
          Ship,
          $$ShipsTableFilterComposer,
          $$ShipsTableOrderingComposer,
          $$ShipsTableAnnotationComposer,
          $$ShipsTableCreateCompanionBuilder,
          $$ShipsTableUpdateCompanionBuilder,
          (Ship, BaseReferences<_$UniverseDatabase, $ShipsTable, Ship>),
          Ship,
          PrefetchHooks Function()
        > {
  $$ShipsTableTableManager(_$UniverseDatabase db, $ShipsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShipsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShipsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShipsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> nameNorm = const Value.absent(),
                Value<String?> manufacturerId = const Value.absent(),
                Value<String> role = const Value.absent(),
                Value<String?> career = const Value.absent(),
                Value<String?> sizeClass = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<String> hardpointSummary = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ShipsCompanion(
                id: id,
                name: name,
                nameNorm: nameNorm,
                manufacturerId: manufacturerId,
                role: role,
                career: career,
                sizeClass: sizeClass,
                description: description,
                hardpointSummary: hardpointSummary,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String nameNorm,
                Value<String?> manufacturerId = const Value.absent(),
                required String role,
                Value<String?> career = const Value.absent(),
                Value<String?> sizeClass = const Value.absent(),
                required String description,
                required String hardpointSummary,
                Value<int> rowid = const Value.absent(),
              }) => ShipsCompanion.insert(
                id: id,
                name: name,
                nameNorm: nameNorm,
                manufacturerId: manufacturerId,
                role: role,
                career: career,
                sizeClass: sizeClass,
                description: description,
                hardpointSummary: hardpointSummary,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ShipsTable, Ship>(table),
                  BaseReferences<_$UniverseDatabase, $ShipsTable, Ship>(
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

typedef $$ShipsTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $ShipsTable,
      Ship,
      $$ShipsTableFilterComposer,
      $$ShipsTableOrderingComposer,
      $$ShipsTableAnnotationComposer,
      $$ShipsTableCreateCompanionBuilder,
      $$ShipsTableUpdateCompanionBuilder,
      (Ship, BaseReferences<_$UniverseDatabase, $ShipsTable, Ship>),
      Ship,
      PrefetchHooks Function()
    >;
typedef $$ShipLoadoutsTableCreateCompanionBuilder =
    ShipLoadoutsCompanion Function({
      required String shipId,
      required String itemId,
      required String port,
      Value<int> rowid,
    });
typedef $$ShipLoadoutsTableUpdateCompanionBuilder =
    ShipLoadoutsCompanion Function({
      Value<String> shipId,
      Value<String> itemId,
      Value<String> port,
      Value<int> rowid,
    });

class $$ShipLoadoutsTableFilterComposer
    extends Composer<_$UniverseDatabase, $ShipLoadoutsTable> {
  $$ShipLoadoutsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get shipId => $composableBuilder(
    column: $table.shipId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get port => $composableBuilder(
    column: $table.port,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ShipLoadoutsTableOrderingComposer
    extends Composer<_$UniverseDatabase, $ShipLoadoutsTable> {
  $$ShipLoadoutsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get shipId => $composableBuilder(
    column: $table.shipId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get port => $composableBuilder(
    column: $table.port,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ShipLoadoutsTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $ShipLoadoutsTable> {
  $$ShipLoadoutsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get shipId =>
      $composableBuilder(column: $table.shipId, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get port =>
      $composableBuilder(column: $table.port, builder: (column) => column);
}

class $$ShipLoadoutsTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $ShipLoadoutsTable,
          ShipLoadout,
          $$ShipLoadoutsTableFilterComposer,
          $$ShipLoadoutsTableOrderingComposer,
          $$ShipLoadoutsTableAnnotationComposer,
          $$ShipLoadoutsTableCreateCompanionBuilder,
          $$ShipLoadoutsTableUpdateCompanionBuilder,
          (
            ShipLoadout,
            BaseReferences<_$UniverseDatabase, $ShipLoadoutsTable, ShipLoadout>,
          ),
          ShipLoadout,
          PrefetchHooks Function()
        > {
  $$ShipLoadoutsTableTableManager(
    _$UniverseDatabase db,
    $ShipLoadoutsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShipLoadoutsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShipLoadoutsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShipLoadoutsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> shipId = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<String> port = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ShipLoadoutsCompanion(
                shipId: shipId,
                itemId: itemId,
                port: port,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String shipId,
                required String itemId,
                required String port,
                Value<int> rowid = const Value.absent(),
              }) => ShipLoadoutsCompanion.insert(
                shipId: shipId,
                itemId: itemId,
                port: port,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ShipLoadoutsTable, ShipLoadout>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $ShipLoadoutsTable,
                    ShipLoadout
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ShipLoadoutsTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $ShipLoadoutsTable,
      ShipLoadout,
      $$ShipLoadoutsTableFilterComposer,
      $$ShipLoadoutsTableOrderingComposer,
      $$ShipLoadoutsTableAnnotationComposer,
      $$ShipLoadoutsTableCreateCompanionBuilder,
      $$ShipLoadoutsTableUpdateCompanionBuilder,
      (
        ShipLoadout,
        BaseReferences<_$UniverseDatabase, $ShipLoadoutsTable, ShipLoadout>,
      ),
      ShipLoadout,
      PrefetchHooks Function()
    >;
typedef $$LocationsTableCreateCompanionBuilder =
    LocationsCompanion Function({
      required String id,
      required String name,
      required String nameNorm,
      required String kind,
      Value<String?> parentId,
      Value<int> rowid,
    });
typedef $$LocationsTableUpdateCompanionBuilder =
    LocationsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> nameNorm,
      Value<String> kind,
      Value<String?> parentId,
      Value<int> rowid,
    });

class $$LocationsTableFilterComposer
    extends Composer<_$UniverseDatabase, $LocationsTable> {
  $$LocationsTableFilterComposer({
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

  ColumnFilters<String> get nameNorm => $composableBuilder(
    column: $table.nameNorm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocationsTableOrderingComposer
    extends Composer<_$UniverseDatabase, $LocationsTable> {
  $$LocationsTableOrderingComposer({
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

  ColumnOrderings<String> get nameNorm => $composableBuilder(
    column: $table.nameNorm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocationsTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $LocationsTable> {
  $$LocationsTableAnnotationComposer({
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

  GeneratedColumn<String> get nameNorm =>
      $composableBuilder(column: $table.nameNorm, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);
}

class $$LocationsTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $LocationsTable,
          Location,
          $$LocationsTableFilterComposer,
          $$LocationsTableOrderingComposer,
          $$LocationsTableAnnotationComposer,
          $$LocationsTableCreateCompanionBuilder,
          $$LocationsTableUpdateCompanionBuilder,
          (
            Location,
            BaseReferences<_$UniverseDatabase, $LocationsTable, Location>,
          ),
          Location,
          PrefetchHooks Function()
        > {
  $$LocationsTableTableManager(_$UniverseDatabase db, $LocationsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> nameNorm = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocationsCompanion(
                id: id,
                name: name,
                nameNorm: nameNorm,
                kind: kind,
                parentId: parentId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String nameNorm,
                required String kind,
                Value<String?> parentId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocationsCompanion.insert(
                id: id,
                name: name,
                nameNorm: nameNorm,
                kind: kind,
                parentId: parentId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocationsTable, Location>(table),
                  BaseReferences<_$UniverseDatabase, $LocationsTable, Location>(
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

typedef $$LocationsTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $LocationsTable,
      Location,
      $$LocationsTableFilterComposer,
      $$LocationsTableOrderingComposer,
      $$LocationsTableAnnotationComposer,
      $$LocationsTableCreateCompanionBuilder,
      $$LocationsTableUpdateCompanionBuilder,
      (Location, BaseReferences<_$UniverseDatabase, $LocationsTable, Location>),
      Location,
      PrefetchHooks Function()
    >;
typedef $$ShopsTableCreateCompanionBuilder =
    ShopsCompanion Function({
      required String id,
      required String name,
      Value<String?> locationId,
      Value<int> rowid,
    });
typedef $$ShopsTableUpdateCompanionBuilder =
    ShopsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String?> locationId,
      Value<int> rowid,
    });

class $$ShopsTableFilterComposer
    extends Composer<_$UniverseDatabase, $ShopsTable> {
  $$ShopsTableFilterComposer({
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

  ColumnFilters<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ShopsTableOrderingComposer
    extends Composer<_$UniverseDatabase, $ShopsTable> {
  $$ShopsTableOrderingComposer({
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

  ColumnOrderings<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ShopsTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $ShopsTable> {
  $$ShopsTableAnnotationComposer({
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

  GeneratedColumn<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => column,
  );
}

class $$ShopsTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $ShopsTable,
          Shop,
          $$ShopsTableFilterComposer,
          $$ShopsTableOrderingComposer,
          $$ShopsTableAnnotationComposer,
          $$ShopsTableCreateCompanionBuilder,
          $$ShopsTableUpdateCompanionBuilder,
          (Shop, BaseReferences<_$UniverseDatabase, $ShopsTable, Shop>),
          Shop,
          PrefetchHooks Function()
        > {
  $$ShopsTableTableManager(_$UniverseDatabase db, $ShopsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShopsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShopsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShopsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> locationId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ShopsCompanion(
                id: id,
                name: name,
                locationId: locationId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String?> locationId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ShopsCompanion.insert(
                id: id,
                name: name,
                locationId: locationId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ShopsTable, Shop>(table),
                  BaseReferences<_$UniverseDatabase, $ShopsTable, Shop>(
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

typedef $$ShopsTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $ShopsTable,
      Shop,
      $$ShopsTableFilterComposer,
      $$ShopsTableOrderingComposer,
      $$ShopsTableAnnotationComposer,
      $$ShopsTableCreateCompanionBuilder,
      $$ShopsTableUpdateCompanionBuilder,
      (Shop, BaseReferences<_$UniverseDatabase, $ShopsTable, Shop>),
      Shop,
      PrefetchHooks Function()
    >;
typedef $$ShopInventoryTableCreateCompanionBuilder =
    ShopInventoryCompanion Function({
      required String shopId,
      required String itemId,
      Value<double?> priceBuy,
      Value<double?> priceSell,
      Value<double?> priceRent,
      Value<int> rowid,
    });
typedef $$ShopInventoryTableUpdateCompanionBuilder =
    ShopInventoryCompanion Function({
      Value<String> shopId,
      Value<String> itemId,
      Value<double?> priceBuy,
      Value<double?> priceSell,
      Value<double?> priceRent,
      Value<int> rowid,
    });

class $$ShopInventoryTableFilterComposer
    extends Composer<_$UniverseDatabase, $ShopInventoryTable> {
  $$ShopInventoryTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get shopId => $composableBuilder(
    column: $table.shopId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get priceBuy => $composableBuilder(
    column: $table.priceBuy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get priceSell => $composableBuilder(
    column: $table.priceSell,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get priceRent => $composableBuilder(
    column: $table.priceRent,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ShopInventoryTableOrderingComposer
    extends Composer<_$UniverseDatabase, $ShopInventoryTable> {
  $$ShopInventoryTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get shopId => $composableBuilder(
    column: $table.shopId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get priceBuy => $composableBuilder(
    column: $table.priceBuy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get priceSell => $composableBuilder(
    column: $table.priceSell,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get priceRent => $composableBuilder(
    column: $table.priceRent,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ShopInventoryTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $ShopInventoryTable> {
  $$ShopInventoryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get shopId =>
      $composableBuilder(column: $table.shopId, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<double> get priceBuy =>
      $composableBuilder(column: $table.priceBuy, builder: (column) => column);

  GeneratedColumn<double> get priceSell =>
      $composableBuilder(column: $table.priceSell, builder: (column) => column);

  GeneratedColumn<double> get priceRent =>
      $composableBuilder(column: $table.priceRent, builder: (column) => column);
}

class $$ShopInventoryTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $ShopInventoryTable,
          ShopInventoryData,
          $$ShopInventoryTableFilterComposer,
          $$ShopInventoryTableOrderingComposer,
          $$ShopInventoryTableAnnotationComposer,
          $$ShopInventoryTableCreateCompanionBuilder,
          $$ShopInventoryTableUpdateCompanionBuilder,
          (
            ShopInventoryData,
            BaseReferences<
              _$UniverseDatabase,
              $ShopInventoryTable,
              ShopInventoryData
            >,
          ),
          ShopInventoryData,
          PrefetchHooks Function()
        > {
  $$ShopInventoryTableTableManager(
    _$UniverseDatabase db,
    $ShopInventoryTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShopInventoryTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShopInventoryTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShopInventoryTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> shopId = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<double?> priceBuy = const Value.absent(),
                Value<double?> priceSell = const Value.absent(),
                Value<double?> priceRent = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ShopInventoryCompanion(
                shopId: shopId,
                itemId: itemId,
                priceBuy: priceBuy,
                priceSell: priceSell,
                priceRent: priceRent,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String shopId,
                required String itemId,
                Value<double?> priceBuy = const Value.absent(),
                Value<double?> priceSell = const Value.absent(),
                Value<double?> priceRent = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ShopInventoryCompanion.insert(
                shopId: shopId,
                itemId: itemId,
                priceBuy: priceBuy,
                priceSell: priceSell,
                priceRent: priceRent,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ShopInventoryTable, ShopInventoryData>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $ShopInventoryTable,
                    ShopInventoryData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ShopInventoryTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $ShopInventoryTable,
      ShopInventoryData,
      $$ShopInventoryTableFilterComposer,
      $$ShopInventoryTableOrderingComposer,
      $$ShopInventoryTableAnnotationComposer,
      $$ShopInventoryTableCreateCompanionBuilder,
      $$ShopInventoryTableUpdateCompanionBuilder,
      (
        ShopInventoryData,
        BaseReferences<
          _$UniverseDatabase,
          $ShopInventoryTable,
          ShopInventoryData
        >,
      ),
      ShopInventoryData,
      PrefetchHooks Function()
    >;
typedef $$CommoditiesTableCreateCompanionBuilder =
    CommoditiesCompanion Function({
      required String id,
      required String name,
      required String nameNorm,
      required String kind,
      Value<int> rowid,
    });
typedef $$CommoditiesTableUpdateCompanionBuilder =
    CommoditiesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> nameNorm,
      Value<String> kind,
      Value<int> rowid,
    });

class $$CommoditiesTableFilterComposer
    extends Composer<_$UniverseDatabase, $CommoditiesTable> {
  $$CommoditiesTableFilterComposer({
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

  ColumnFilters<String> get nameNorm => $composableBuilder(
    column: $table.nameNorm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CommoditiesTableOrderingComposer
    extends Composer<_$UniverseDatabase, $CommoditiesTable> {
  $$CommoditiesTableOrderingComposer({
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

  ColumnOrderings<String> get nameNorm => $composableBuilder(
    column: $table.nameNorm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CommoditiesTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $CommoditiesTable> {
  $$CommoditiesTableAnnotationComposer({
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

  GeneratedColumn<String> get nameNorm =>
      $composableBuilder(column: $table.nameNorm, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);
}

class $$CommoditiesTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $CommoditiesTable,
          Commodity,
          $$CommoditiesTableFilterComposer,
          $$CommoditiesTableOrderingComposer,
          $$CommoditiesTableAnnotationComposer,
          $$CommoditiesTableCreateCompanionBuilder,
          $$CommoditiesTableUpdateCompanionBuilder,
          (
            Commodity,
            BaseReferences<_$UniverseDatabase, $CommoditiesTable, Commodity>,
          ),
          Commodity,
          PrefetchHooks Function()
        > {
  $$CommoditiesTableTableManager(_$UniverseDatabase db, $CommoditiesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CommoditiesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CommoditiesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CommoditiesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> nameNorm = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CommoditiesCompanion(
                id: id,
                name: name,
                nameNorm: nameNorm,
                kind: kind,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String nameNorm,
                required String kind,
                Value<int> rowid = const Value.absent(),
              }) => CommoditiesCompanion.insert(
                id: id,
                name: name,
                nameNorm: nameNorm,
                kind: kind,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CommoditiesTable, Commodity>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $CommoditiesTable,
                    Commodity
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CommoditiesTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $CommoditiesTable,
      Commodity,
      $$CommoditiesTableFilterComposer,
      $$CommoditiesTableOrderingComposer,
      $$CommoditiesTableAnnotationComposer,
      $$CommoditiesTableCreateCompanionBuilder,
      $$CommoditiesTableUpdateCompanionBuilder,
      (
        Commodity,
        BaseReferences<_$UniverseDatabase, $CommoditiesTable, Commodity>,
      ),
      Commodity,
      PrefetchHooks Function()
    >;
typedef $$EntityAttributesTableCreateCompanionBuilder =
    EntityAttributesCompanion Function({
      required String entityKind,
      required String entityId,
      required String measure,
      Value<double?> numValue,
      Value<String?> textValue,
      Value<int> rowid,
    });
typedef $$EntityAttributesTableUpdateCompanionBuilder =
    EntityAttributesCompanion Function({
      Value<String> entityKind,
      Value<String> entityId,
      Value<String> measure,
      Value<double?> numValue,
      Value<String?> textValue,
      Value<int> rowid,
    });

class $$EntityAttributesTableFilterComposer
    extends Composer<_$UniverseDatabase, $EntityAttributesTable> {
  $$EntityAttributesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get entityKind => $composableBuilder(
    column: $table.entityKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get measure => $composableBuilder(
    column: $table.measure,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get numValue => $composableBuilder(
    column: $table.numValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get textValue => $composableBuilder(
    column: $table.textValue,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EntityAttributesTableOrderingComposer
    extends Composer<_$UniverseDatabase, $EntityAttributesTable> {
  $$EntityAttributesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get entityKind => $composableBuilder(
    column: $table.entityKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get measure => $composableBuilder(
    column: $table.measure,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get numValue => $composableBuilder(
    column: $table.numValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get textValue => $composableBuilder(
    column: $table.textValue,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EntityAttributesTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $EntityAttributesTable> {
  $$EntityAttributesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get entityKind => $composableBuilder(
    column: $table.entityKind,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get measure =>
      $composableBuilder(column: $table.measure, builder: (column) => column);

  GeneratedColumn<double> get numValue =>
      $composableBuilder(column: $table.numValue, builder: (column) => column);

  GeneratedColumn<String> get textValue =>
      $composableBuilder(column: $table.textValue, builder: (column) => column);
}

class $$EntityAttributesTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $EntityAttributesTable,
          EntityAttribute,
          $$EntityAttributesTableFilterComposer,
          $$EntityAttributesTableOrderingComposer,
          $$EntityAttributesTableAnnotationComposer,
          $$EntityAttributesTableCreateCompanionBuilder,
          $$EntityAttributesTableUpdateCompanionBuilder,
          (
            EntityAttribute,
            BaseReferences<
              _$UniverseDatabase,
              $EntityAttributesTable,
              EntityAttribute
            >,
          ),
          EntityAttribute,
          PrefetchHooks Function()
        > {
  $$EntityAttributesTableTableManager(
    _$UniverseDatabase db,
    $EntityAttributesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EntityAttributesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EntityAttributesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EntityAttributesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> entityKind = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> measure = const Value.absent(),
                Value<double?> numValue = const Value.absent(),
                Value<String?> textValue = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EntityAttributesCompanion(
                entityKind: entityKind,
                entityId: entityId,
                measure: measure,
                numValue: numValue,
                textValue: textValue,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String entityKind,
                required String entityId,
                required String measure,
                Value<double?> numValue = const Value.absent(),
                Value<String?> textValue = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EntityAttributesCompanion.insert(
                entityKind: entityKind,
                entityId: entityId,
                measure: measure,
                numValue: numValue,
                textValue: textValue,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EntityAttributesTable, EntityAttribute>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $EntityAttributesTable,
                    EntityAttribute
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EntityAttributesTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $EntityAttributesTable,
      EntityAttribute,
      $$EntityAttributesTableFilterComposer,
      $$EntityAttributesTableOrderingComposer,
      $$EntityAttributesTableAnnotationComposer,
      $$EntityAttributesTableCreateCompanionBuilder,
      $$EntityAttributesTableUpdateCompanionBuilder,
      (
        EntityAttribute,
        BaseReferences<
          _$UniverseDatabase,
          $EntityAttributesTable,
          EntityAttribute
        >,
      ),
      EntityAttribute,
      PrefetchHooks Function()
    >;
typedef $$MineableSitesTableCreateCompanionBuilder =
    MineableSitesCompanion Function({
      required String commodityId,
      required String locationId,
      required String note,
      Value<int> rowid,
    });
typedef $$MineableSitesTableUpdateCompanionBuilder =
    MineableSitesCompanion Function({
      Value<String> commodityId,
      Value<String> locationId,
      Value<String> note,
      Value<int> rowid,
    });

class $$MineableSitesTableFilterComposer
    extends Composer<_$UniverseDatabase, $MineableSitesTable> {
  $$MineableSitesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get commodityId => $composableBuilder(
    column: $table.commodityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MineableSitesTableOrderingComposer
    extends Composer<_$UniverseDatabase, $MineableSitesTable> {
  $$MineableSitesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get commodityId => $composableBuilder(
    column: $table.commodityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MineableSitesTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $MineableSitesTable> {
  $$MineableSitesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get commodityId => $composableBuilder(
    column: $table.commodityId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$MineableSitesTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $MineableSitesTable,
          MineableSite,
          $$MineableSitesTableFilterComposer,
          $$MineableSitesTableOrderingComposer,
          $$MineableSitesTableAnnotationComposer,
          $$MineableSitesTableCreateCompanionBuilder,
          $$MineableSitesTableUpdateCompanionBuilder,
          (
            MineableSite,
            BaseReferences<
              _$UniverseDatabase,
              $MineableSitesTable,
              MineableSite
            >,
          ),
          MineableSite,
          PrefetchHooks Function()
        > {
  $$MineableSitesTableTableManager(
    _$UniverseDatabase db,
    $MineableSitesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MineableSitesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MineableSitesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MineableSitesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> commodityId = const Value.absent(),
                Value<String> locationId = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MineableSitesCompanion(
                commodityId: commodityId,
                locationId: locationId,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String commodityId,
                required String locationId,
                required String note,
                Value<int> rowid = const Value.absent(),
              }) => MineableSitesCompanion.insert(
                commodityId: commodityId,
                locationId: locationId,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MineableSitesTable, MineableSite>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $MineableSitesTable,
                    MineableSite
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MineableSitesTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $MineableSitesTable,
      MineableSite,
      $$MineableSitesTableFilterComposer,
      $$MineableSitesTableOrderingComposer,
      $$MineableSitesTableAnnotationComposer,
      $$MineableSitesTableCreateCompanionBuilder,
      $$MineableSitesTableUpdateCompanionBuilder,
      (
        MineableSite,
        BaseReferences<_$UniverseDatabase, $MineableSitesTable, MineableSite>,
      ),
      MineableSite,
      PrefetchHooks Function()
    >;
typedef $$LoreChunksTableCreateCompanionBuilder =
    LoreChunksCompanion Function({
      Value<int> id,
      required String kind,
      Value<String?> entityRef,
      required String title,
      required String body,
      required String sourceRef,
      required String license,
      required Uint8List embedding,
    });
typedef $$LoreChunksTableUpdateCompanionBuilder =
    LoreChunksCompanion Function({
      Value<int> id,
      Value<String> kind,
      Value<String?> entityRef,
      Value<String> title,
      Value<String> body,
      Value<String> sourceRef,
      Value<String> license,
      Value<Uint8List> embedding,
    });

class $$LoreChunksTableFilterComposer
    extends Composer<_$UniverseDatabase, $LoreChunksTable> {
  $$LoreChunksTableFilterComposer({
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

  ColumnFilters<String> get entityRef => $composableBuilder(
    column: $table.entityRef,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceRef => $composableBuilder(
    column: $table.sourceRef,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get license => $composableBuilder(
    column: $table.license,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get embedding => $composableBuilder(
    column: $table.embedding,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LoreChunksTableOrderingComposer
    extends Composer<_$UniverseDatabase, $LoreChunksTable> {
  $$LoreChunksTableOrderingComposer({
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

  ColumnOrderings<String> get entityRef => $composableBuilder(
    column: $table.entityRef,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceRef => $composableBuilder(
    column: $table.sourceRef,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get license => $composableBuilder(
    column: $table.license,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get embedding => $composableBuilder(
    column: $table.embedding,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LoreChunksTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $LoreChunksTable> {
  $$LoreChunksTableAnnotationComposer({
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

  GeneratedColumn<String> get entityRef =>
      $composableBuilder(column: $table.entityRef, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get sourceRef =>
      $composableBuilder(column: $table.sourceRef, builder: (column) => column);

  GeneratedColumn<String> get license =>
      $composableBuilder(column: $table.license, builder: (column) => column);

  GeneratedColumn<Uint8List> get embedding =>
      $composableBuilder(column: $table.embedding, builder: (column) => column);
}

class $$LoreChunksTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $LoreChunksTable,
          LoreChunk,
          $$LoreChunksTableFilterComposer,
          $$LoreChunksTableOrderingComposer,
          $$LoreChunksTableAnnotationComposer,
          $$LoreChunksTableCreateCompanionBuilder,
          $$LoreChunksTableUpdateCompanionBuilder,
          (
            LoreChunk,
            BaseReferences<_$UniverseDatabase, $LoreChunksTable, LoreChunk>,
          ),
          LoreChunk,
          PrefetchHooks Function()
        > {
  $$LoreChunksTableTableManager(_$UniverseDatabase db, $LoreChunksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LoreChunksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LoreChunksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LoreChunksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> entityRef = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String> sourceRef = const Value.absent(),
                Value<String> license = const Value.absent(),
                Value<Uint8List> embedding = const Value.absent(),
              }) => LoreChunksCompanion(
                id: id,
                kind: kind,
                entityRef: entityRef,
                title: title,
                body: body,
                sourceRef: sourceRef,
                license: license,
                embedding: embedding,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String kind,
                Value<String?> entityRef = const Value.absent(),
                required String title,
                required String body,
                required String sourceRef,
                required String license,
                required Uint8List embedding,
              }) => LoreChunksCompanion.insert(
                id: id,
                kind: kind,
                entityRef: entityRef,
                title: title,
                body: body,
                sourceRef: sourceRef,
                license: license,
                embedding: embedding,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LoreChunksTable, LoreChunk>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $LoreChunksTable,
                    LoreChunk
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LoreChunksTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $LoreChunksTable,
      LoreChunk,
      $$LoreChunksTableFilterComposer,
      $$LoreChunksTableOrderingComposer,
      $$LoreChunksTableAnnotationComposer,
      $$LoreChunksTableCreateCompanionBuilder,
      $$LoreChunksTableUpdateCompanionBuilder,
      (
        LoreChunk,
        BaseReferences<_$UniverseDatabase, $LoreChunksTable, LoreChunk>,
      ),
      LoreChunk,
      PrefetchHooks Function()
    >;
typedef $$CorpusMetaTableTableCreateCompanionBuilder =
    CorpusMetaTableCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$CorpusMetaTableTableUpdateCompanionBuilder =
    CorpusMetaTableCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$CorpusMetaTableTableFilterComposer
    extends Composer<_$UniverseDatabase, $CorpusMetaTableTable> {
  $$CorpusMetaTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CorpusMetaTableTableOrderingComposer
    extends Composer<_$UniverseDatabase, $CorpusMetaTableTable> {
  $$CorpusMetaTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CorpusMetaTableTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $CorpusMetaTableTable> {
  $$CorpusMetaTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$CorpusMetaTableTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $CorpusMetaTableTable,
          CorpusMetaEntry,
          $$CorpusMetaTableTableFilterComposer,
          $$CorpusMetaTableTableOrderingComposer,
          $$CorpusMetaTableTableAnnotationComposer,
          $$CorpusMetaTableTableCreateCompanionBuilder,
          $$CorpusMetaTableTableUpdateCompanionBuilder,
          (
            CorpusMetaEntry,
            BaseReferences<
              _$UniverseDatabase,
              $CorpusMetaTableTable,
              CorpusMetaEntry
            >,
          ),
          CorpusMetaEntry,
          PrefetchHooks Function()
        > {
  $$CorpusMetaTableTableTableManager(
    _$UniverseDatabase db,
    $CorpusMetaTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CorpusMetaTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CorpusMetaTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CorpusMetaTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CorpusMetaTableCompanion(
                key: key,
                value: value,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => CorpusMetaTableCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CorpusMetaTableTable, CorpusMetaEntry>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $CorpusMetaTableTable,
                    CorpusMetaEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CorpusMetaTableTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $CorpusMetaTableTable,
      CorpusMetaEntry,
      $$CorpusMetaTableTableFilterComposer,
      $$CorpusMetaTableTableOrderingComposer,
      $$CorpusMetaTableTableAnnotationComposer,
      $$CorpusMetaTableTableCreateCompanionBuilder,
      $$CorpusMetaTableTableUpdateCompanionBuilder,
      (
        CorpusMetaEntry,
        BaseReferences<
          _$UniverseDatabase,
          $CorpusMetaTableTable,
          CorpusMetaEntry
        >,
      ),
      CorpusMetaEntry,
      PrefetchHooks Function()
    >;

class $UniverseDatabaseManager {
  final _$UniverseDatabase _db;
  $UniverseDatabaseManager(this._db);
  $$ManufacturersTableTableManager get manufacturers =>
      $$ManufacturersTableTableManager(_db, _db.manufacturers);
  $$ItemsTableTableManager get items =>
      $$ItemsTableTableManager(_db, _db.items);
  $$ShipsTableTableManager get ships =>
      $$ShipsTableTableManager(_db, _db.ships);
  $$ShipLoadoutsTableTableManager get shipLoadouts =>
      $$ShipLoadoutsTableTableManager(_db, _db.shipLoadouts);
  $$LocationsTableTableManager get locations =>
      $$LocationsTableTableManager(_db, _db.locations);
  $$ShopsTableTableManager get shops =>
      $$ShopsTableTableManager(_db, _db.shops);
  $$ShopInventoryTableTableManager get shopInventory =>
      $$ShopInventoryTableTableManager(_db, _db.shopInventory);
  $$CommoditiesTableTableManager get commodities =>
      $$CommoditiesTableTableManager(_db, _db.commodities);
  $$EntityAttributesTableTableManager get entityAttributes =>
      $$EntityAttributesTableTableManager(_db, _db.entityAttributes);
  $$MineableSitesTableTableManager get mineableSites =>
      $$MineableSitesTableTableManager(_db, _db.mineableSites);
  $$LoreChunksTableTableManager get loreChunks =>
      $$LoreChunksTableTableManager(_db, _db.loreChunks);
  $$CorpusMetaTableTableTableManager get corpusMetaTable =>
      $$CorpusMetaTableTableTableManager(_db, _db.corpusMetaTable);
}
