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
  static const VerificationMeta _listedMeta = const VerificationMeta('listed');
  @override
  late final GeneratedColumn<bool> listed = GeneratedColumn<bool>(
    'listed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("listed" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _baseVariantMeta = const VerificationMeta(
    'baseVariant',
  );
  @override
  late final GeneratedColumn<bool> baseVariant = GeneratedColumn<bool>(
    'base_variant',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("base_variant" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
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
    listed,
    baseVariant,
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
    if (data.containsKey('listed')) {
      context.handle(
        _listedMeta,
        listed.isAcceptableOrUnknown(data['listed']!, _listedMeta),
      );
    }
    if (data.containsKey('base_variant')) {
      context.handle(
        _baseVariantMeta,
        baseVariant.isAcceptableOrUnknown(
          data['base_variant']!,
          _baseVariantMeta,
        ),
      );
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
      listed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}listed'],
      )!,
      baseVariant: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}base_variant'],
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

  /// False for a ship part the API sends without a description (a flight
  /// controller, a fuel tank): kept only because a ship's stock ports hold
  /// it and the loadout simulator needs what it draws. Never a name a pilot
  /// can ask about, never a chunk.
  final bool listed;

  /// False for a colour/edition variant of another item (the API's
  /// `is_base_variant`).
  final bool baseVariant;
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
    required this.listed,
    required this.baseVariant,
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
    map['listed'] = Variable<bool>(listed);
    map['base_variant'] = Variable<bool>(baseVariant);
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
      listed: Value(listed),
      baseVariant: Value(baseVariant),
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
      listed: serializer.fromJson<bool>(json['listed']),
      baseVariant: serializer.fromJson<bool>(json['baseVariant']),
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
      'listed': serializer.toJson<bool>(listed),
      'baseVariant': serializer.toJson<bool>(baseVariant),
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
    bool? listed,
    bool? baseVariant,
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
    listed: listed ?? this.listed,
    baseVariant: baseVariant ?? this.baseVariant,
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
      listed: data.listed.present ? data.listed.value : this.listed,
      baseVariant: data.baseVariant.present
          ? data.baseVariant.value
          : this.baseVariant,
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
          ..write('description: $description, ')
          ..write('listed: $listed, ')
          ..write('baseVariant: $baseVariant')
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
    listed,
    baseVariant,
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
          other.description == this.description &&
          other.listed == this.listed &&
          other.baseVariant == this.baseVariant);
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
  final Value<bool> listed;
  final Value<bool> baseVariant;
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
    this.listed = const Value.absent(),
    this.baseVariant = const Value.absent(),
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
    this.listed = const Value.absent(),
    this.baseVariant = const Value.absent(),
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
    Expression<bool>? listed,
    Expression<bool>? baseVariant,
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
      if (listed != null) 'listed': listed,
      if (baseVariant != null) 'base_variant': baseVariant,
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
    Value<bool>? listed,
    Value<bool>? baseVariant,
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
      listed: listed ?? this.listed,
      baseVariant: baseVariant ?? this.baseVariant,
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
    if (listed.present) {
      map['listed'] = Variable<bool>(listed.value);
    }
    if (baseVariant.present) {
      map['base_variant'] = Variable<bool>(baseVariant.value);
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
          ..write('listed: $listed, ')
          ..write('baseVariant: $baseVariant, ')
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

class $PortsTable extends Ports with TableInfo<$PortsTable, PortRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PortsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ownerKindMeta = const VerificationMeta(
    'ownerKind',
  );
  @override
  late final GeneratedColumn<String> ownerKind = GeneratedColumn<String>(
    'owner_kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
    'path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _parentPathMeta = const VerificationMeta(
    'parentPath',
  );
  @override
  late final GeneratedColumn<String> parentPath = GeneratedColumn<String>(
    'parent_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _minSizeMeta = const VerificationMeta(
    'minSize',
  );
  @override
  late final GeneratedColumn<int> minSize = GeneratedColumn<int>(
    'min_size',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maxSizeMeta = const VerificationMeta(
    'maxSize',
  );
  @override
  late final GeneratedColumn<int> maxSize = GeneratedColumn<int>(
    'max_size',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _editableMeta = const VerificationMeta(
    'editable',
  );
  @override
  late final GeneratedColumn<bool> editable = GeneratedColumn<bool>(
    'editable',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("editable" IN (0, 1))',
    ),
  );
  static const VerificationMeta _stockItemIdMeta = const VerificationMeta(
    'stockItemId',
  );
  @override
  late final GeneratedColumn<String> stockItemId = GeneratedColumn<String>(
    'stock_item_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    ownerKind,
    ownerId,
    path,
    parentPath,
    name,
    category,
    minSize,
    maxSize,
    editable,
    stockItemId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ports';
  @override
  VerificationContext validateIntegrity(
    Insertable<PortRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('owner_kind')) {
      context.handle(
        _ownerKindMeta,
        ownerKind.isAcceptableOrUnknown(data['owner_kind']!, _ownerKindMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerKindMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('path')) {
      context.handle(
        _pathMeta,
        path.isAcceptableOrUnknown(data['path']!, _pathMeta),
      );
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    if (data.containsKey('parent_path')) {
      context.handle(
        _parentPathMeta,
        parentPath.isAcceptableOrUnknown(data['parent_path']!, _parentPathMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    }
    if (data.containsKey('min_size')) {
      context.handle(
        _minSizeMeta,
        minSize.isAcceptableOrUnknown(data['min_size']!, _minSizeMeta),
      );
    }
    if (data.containsKey('max_size')) {
      context.handle(
        _maxSizeMeta,
        maxSize.isAcceptableOrUnknown(data['max_size']!, _maxSizeMeta),
      );
    }
    if (data.containsKey('editable')) {
      context.handle(
        _editableMeta,
        editable.isAcceptableOrUnknown(data['editable']!, _editableMeta),
      );
    } else if (isInserting) {
      context.missing(_editableMeta);
    }
    if (data.containsKey('stock_item_id')) {
      context.handle(
        _stockItemIdMeta,
        stockItemId.isAcceptableOrUnknown(
          data['stock_item_id']!,
          _stockItemIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ownerKind, ownerId, path};
  @override
  PortRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PortRow(
      ownerKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_kind'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      path: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path'],
      )!,
      parentPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_path'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      ),
      minSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}min_size'],
      ),
      maxSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_size'],
      ),
      editable: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}editable'],
      )!,
      stockItemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stock_item_id'],
      ),
    );
  }

  @override
  $PortsTable createAlias(String alias) {
    return $PortsTable(attachedDatabase, alias);
  }
}

class PortRow extends DataClass implements Insertable<PortRow> {
  /// `ship|item` ([EntityKind.name]).
  final String ownerKind;
  final String ownerId;

  /// Port names from the owner down, `/`-joined
  /// (`hardpoint_gun_left_wing/hardpoint_class_2`).
  final String path;
  final String? parentPath;
  final String name;

  /// The API's `category_label` ("Turrets", "Shield Generators"), ships only.
  final String? category;
  final int? minSize;
  final int? maxSize;
  final bool editable;

  /// The item it holds out of the store — null when empty, or when the API
  /// names an item the corpus doesn't have (counted at build time).
  final String? stockItemId;
  const PortRow({
    required this.ownerKind,
    required this.ownerId,
    required this.path,
    this.parentPath,
    required this.name,
    this.category,
    this.minSize,
    this.maxSize,
    required this.editable,
    this.stockItemId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['owner_kind'] = Variable<String>(ownerKind);
    map['owner_id'] = Variable<String>(ownerId);
    map['path'] = Variable<String>(path);
    if (!nullToAbsent || parentPath != null) {
      map['parent_path'] = Variable<String>(parentPath);
    }
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || category != null) {
      map['category'] = Variable<String>(category);
    }
    if (!nullToAbsent || minSize != null) {
      map['min_size'] = Variable<int>(minSize);
    }
    if (!nullToAbsent || maxSize != null) {
      map['max_size'] = Variable<int>(maxSize);
    }
    map['editable'] = Variable<bool>(editable);
    if (!nullToAbsent || stockItemId != null) {
      map['stock_item_id'] = Variable<String>(stockItemId);
    }
    return map;
  }

  PortsCompanion toCompanion(bool nullToAbsent) {
    return PortsCompanion(
      ownerKind: Value(ownerKind),
      ownerId: Value(ownerId),
      path: Value(path),
      parentPath: parentPath == null && nullToAbsent
          ? const Value.absent()
          : Value(parentPath),
      name: Value(name),
      category: category == null && nullToAbsent
          ? const Value.absent()
          : Value(category),
      minSize: minSize == null && nullToAbsent
          ? const Value.absent()
          : Value(minSize),
      maxSize: maxSize == null && nullToAbsent
          ? const Value.absent()
          : Value(maxSize),
      editable: Value(editable),
      stockItemId: stockItemId == null && nullToAbsent
          ? const Value.absent()
          : Value(stockItemId),
    );
  }

  factory PortRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PortRow(
      ownerKind: serializer.fromJson<String>(json['ownerKind']),
      ownerId: serializer.fromJson<String>(json['ownerId']),
      path: serializer.fromJson<String>(json['path']),
      parentPath: serializer.fromJson<String?>(json['parentPath']),
      name: serializer.fromJson<String>(json['name']),
      category: serializer.fromJson<String?>(json['category']),
      minSize: serializer.fromJson<int?>(json['minSize']),
      maxSize: serializer.fromJson<int?>(json['maxSize']),
      editable: serializer.fromJson<bool>(json['editable']),
      stockItemId: serializer.fromJson<String?>(json['stockItemId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ownerKind': serializer.toJson<String>(ownerKind),
      'ownerId': serializer.toJson<String>(ownerId),
      'path': serializer.toJson<String>(path),
      'parentPath': serializer.toJson<String?>(parentPath),
      'name': serializer.toJson<String>(name),
      'category': serializer.toJson<String?>(category),
      'minSize': serializer.toJson<int?>(minSize),
      'maxSize': serializer.toJson<int?>(maxSize),
      'editable': serializer.toJson<bool>(editable),
      'stockItemId': serializer.toJson<String?>(stockItemId),
    };
  }

  PortRow copyWith({
    String? ownerKind,
    String? ownerId,
    String? path,
    Value<String?> parentPath = const Value.absent(),
    String? name,
    Value<String?> category = const Value.absent(),
    Value<int?> minSize = const Value.absent(),
    Value<int?> maxSize = const Value.absent(),
    bool? editable,
    Value<String?> stockItemId = const Value.absent(),
  }) => PortRow(
    ownerKind: ownerKind ?? this.ownerKind,
    ownerId: ownerId ?? this.ownerId,
    path: path ?? this.path,
    parentPath: parentPath.present ? parentPath.value : this.parentPath,
    name: name ?? this.name,
    category: category.present ? category.value : this.category,
    minSize: minSize.present ? minSize.value : this.minSize,
    maxSize: maxSize.present ? maxSize.value : this.maxSize,
    editable: editable ?? this.editable,
    stockItemId: stockItemId.present ? stockItemId.value : this.stockItemId,
  );
  PortRow copyWithCompanion(PortsCompanion data) {
    return PortRow(
      ownerKind: data.ownerKind.present ? data.ownerKind.value : this.ownerKind,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      path: data.path.present ? data.path.value : this.path,
      parentPath: data.parentPath.present
          ? data.parentPath.value
          : this.parentPath,
      name: data.name.present ? data.name.value : this.name,
      category: data.category.present ? data.category.value : this.category,
      minSize: data.minSize.present ? data.minSize.value : this.minSize,
      maxSize: data.maxSize.present ? data.maxSize.value : this.maxSize,
      editable: data.editable.present ? data.editable.value : this.editable,
      stockItemId: data.stockItemId.present
          ? data.stockItemId.value
          : this.stockItemId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PortRow(')
          ..write('ownerKind: $ownerKind, ')
          ..write('ownerId: $ownerId, ')
          ..write('path: $path, ')
          ..write('parentPath: $parentPath, ')
          ..write('name: $name, ')
          ..write('category: $category, ')
          ..write('minSize: $minSize, ')
          ..write('maxSize: $maxSize, ')
          ..write('editable: $editable, ')
          ..write('stockItemId: $stockItemId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    ownerKind,
    ownerId,
    path,
    parentPath,
    name,
    category,
    minSize,
    maxSize,
    editable,
    stockItemId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PortRow &&
          other.ownerKind == this.ownerKind &&
          other.ownerId == this.ownerId &&
          other.path == this.path &&
          other.parentPath == this.parentPath &&
          other.name == this.name &&
          other.category == this.category &&
          other.minSize == this.minSize &&
          other.maxSize == this.maxSize &&
          other.editable == this.editable &&
          other.stockItemId == this.stockItemId);
}

class PortsCompanion extends UpdateCompanion<PortRow> {
  final Value<String> ownerKind;
  final Value<String> ownerId;
  final Value<String> path;
  final Value<String?> parentPath;
  final Value<String> name;
  final Value<String?> category;
  final Value<int?> minSize;
  final Value<int?> maxSize;
  final Value<bool> editable;
  final Value<String?> stockItemId;
  final Value<int> rowid;
  const PortsCompanion({
    this.ownerKind = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.path = const Value.absent(),
    this.parentPath = const Value.absent(),
    this.name = const Value.absent(),
    this.category = const Value.absent(),
    this.minSize = const Value.absent(),
    this.maxSize = const Value.absent(),
    this.editable = const Value.absent(),
    this.stockItemId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PortsCompanion.insert({
    required String ownerKind,
    required String ownerId,
    required String path,
    this.parentPath = const Value.absent(),
    required String name,
    this.category = const Value.absent(),
    this.minSize = const Value.absent(),
    this.maxSize = const Value.absent(),
    required bool editable,
    this.stockItemId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : ownerKind = Value(ownerKind),
       ownerId = Value(ownerId),
       path = Value(path),
       name = Value(name),
       editable = Value(editable);
  static Insertable<PortRow> custom({
    Expression<String>? ownerKind,
    Expression<String>? ownerId,
    Expression<String>? path,
    Expression<String>? parentPath,
    Expression<String>? name,
    Expression<String>? category,
    Expression<int>? minSize,
    Expression<int>? maxSize,
    Expression<bool>? editable,
    Expression<String>? stockItemId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ownerKind != null) 'owner_kind': ownerKind,
      if (ownerId != null) 'owner_id': ownerId,
      if (path != null) 'path': path,
      if (parentPath != null) 'parent_path': parentPath,
      if (name != null) 'name': name,
      if (category != null) 'category': category,
      if (minSize != null) 'min_size': minSize,
      if (maxSize != null) 'max_size': maxSize,
      if (editable != null) 'editable': editable,
      if (stockItemId != null) 'stock_item_id': stockItemId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PortsCompanion copyWith({
    Value<String>? ownerKind,
    Value<String>? ownerId,
    Value<String>? path,
    Value<String?>? parentPath,
    Value<String>? name,
    Value<String?>? category,
    Value<int?>? minSize,
    Value<int?>? maxSize,
    Value<bool>? editable,
    Value<String?>? stockItemId,
    Value<int>? rowid,
  }) {
    return PortsCompanion(
      ownerKind: ownerKind ?? this.ownerKind,
      ownerId: ownerId ?? this.ownerId,
      path: path ?? this.path,
      parentPath: parentPath ?? this.parentPath,
      name: name ?? this.name,
      category: category ?? this.category,
      minSize: minSize ?? this.minSize,
      maxSize: maxSize ?? this.maxSize,
      editable: editable ?? this.editable,
      stockItemId: stockItemId ?? this.stockItemId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ownerKind.present) {
      map['owner_kind'] = Variable<String>(ownerKind.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (parentPath.present) {
      map['parent_path'] = Variable<String>(parentPath.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (minSize.present) {
      map['min_size'] = Variable<int>(minSize.value);
    }
    if (maxSize.present) {
      map['max_size'] = Variable<int>(maxSize.value);
    }
    if (editable.present) {
      map['editable'] = Variable<bool>(editable.value);
    }
    if (stockItemId.present) {
      map['stock_item_id'] = Variable<String>(stockItemId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PortsCompanion(')
          ..write('ownerKind: $ownerKind, ')
          ..write('ownerId: $ownerId, ')
          ..write('path: $path, ')
          ..write('parentPath: $parentPath, ')
          ..write('name: $name, ')
          ..write('category: $category, ')
          ..write('minSize: $minSize, ')
          ..write('maxSize: $maxSize, ')
          ..write('editable: $editable, ')
          ..write('stockItemId: $stockItemId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PortTypesTable extends PortTypes
    with TableInfo<$PortTypesTable, PortTypeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PortTypesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ownerKindMeta = const VerificationMeta(
    'ownerKind',
  );
  @override
  late final GeneratedColumn<String> ownerKind = GeneratedColumn<String>(
    'owner_kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
    'path',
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
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    ownerKind,
    ownerId,
    path,
    type,
    subType,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'port_types';
  @override
  VerificationContext validateIntegrity(
    Insertable<PortTypeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('owner_kind')) {
      context.handle(
        _ownerKindMeta,
        ownerKind.isAcceptableOrUnknown(data['owner_kind']!, _ownerKindMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerKindMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('path')) {
      context.handle(
        _pathMeta,
        path.isAcceptableOrUnknown(data['path']!, _pathMeta),
      );
    } else if (isInserting) {
      context.missing(_pathMeta);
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
    } else if (isInserting) {
      context.missing(_subTypeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {
    ownerKind,
    ownerId,
    path,
    type,
    subType,
  };
  @override
  PortTypeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PortTypeRow(
      ownerKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_kind'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      path: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      subType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sub_type'],
      )!,
    );
  }

  @override
  $PortTypesTable createAlias(String alias) {
    return $PortTypesTable(attachedDatabase, alias);
  }
}

class PortTypeRow extends DataClass implements Insertable<PortTypeRow> {
  final String ownerKind;
  final String ownerId;
  final String path;
  final String type;

  /// `''` when any sub type fits (a primary key column can't be null).
  final String subType;
  const PortTypeRow({
    required this.ownerKind,
    required this.ownerId,
    required this.path,
    required this.type,
    required this.subType,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['owner_kind'] = Variable<String>(ownerKind);
    map['owner_id'] = Variable<String>(ownerId);
    map['path'] = Variable<String>(path);
    map['type'] = Variable<String>(type);
    map['sub_type'] = Variable<String>(subType);
    return map;
  }

  PortTypesCompanion toCompanion(bool nullToAbsent) {
    return PortTypesCompanion(
      ownerKind: Value(ownerKind),
      ownerId: Value(ownerId),
      path: Value(path),
      type: Value(type),
      subType: Value(subType),
    );
  }

  factory PortTypeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PortTypeRow(
      ownerKind: serializer.fromJson<String>(json['ownerKind']),
      ownerId: serializer.fromJson<String>(json['ownerId']),
      path: serializer.fromJson<String>(json['path']),
      type: serializer.fromJson<String>(json['type']),
      subType: serializer.fromJson<String>(json['subType']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ownerKind': serializer.toJson<String>(ownerKind),
      'ownerId': serializer.toJson<String>(ownerId),
      'path': serializer.toJson<String>(path),
      'type': serializer.toJson<String>(type),
      'subType': serializer.toJson<String>(subType),
    };
  }

  PortTypeRow copyWith({
    String? ownerKind,
    String? ownerId,
    String? path,
    String? type,
    String? subType,
  }) => PortTypeRow(
    ownerKind: ownerKind ?? this.ownerKind,
    ownerId: ownerId ?? this.ownerId,
    path: path ?? this.path,
    type: type ?? this.type,
    subType: subType ?? this.subType,
  );
  PortTypeRow copyWithCompanion(PortTypesCompanion data) {
    return PortTypeRow(
      ownerKind: data.ownerKind.present ? data.ownerKind.value : this.ownerKind,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      path: data.path.present ? data.path.value : this.path,
      type: data.type.present ? data.type.value : this.type,
      subType: data.subType.present ? data.subType.value : this.subType,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PortTypeRow(')
          ..write('ownerKind: $ownerKind, ')
          ..write('ownerId: $ownerId, ')
          ..write('path: $path, ')
          ..write('type: $type, ')
          ..write('subType: $subType')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(ownerKind, ownerId, path, type, subType);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PortTypeRow &&
          other.ownerKind == this.ownerKind &&
          other.ownerId == this.ownerId &&
          other.path == this.path &&
          other.type == this.type &&
          other.subType == this.subType);
}

class PortTypesCompanion extends UpdateCompanion<PortTypeRow> {
  final Value<String> ownerKind;
  final Value<String> ownerId;
  final Value<String> path;
  final Value<String> type;
  final Value<String> subType;
  final Value<int> rowid;
  const PortTypesCompanion({
    this.ownerKind = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.path = const Value.absent(),
    this.type = const Value.absent(),
    this.subType = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PortTypesCompanion.insert({
    required String ownerKind,
    required String ownerId,
    required String path,
    required String type,
    required String subType,
    this.rowid = const Value.absent(),
  }) : ownerKind = Value(ownerKind),
       ownerId = Value(ownerId),
       path = Value(path),
       type = Value(type),
       subType = Value(subType);
  static Insertable<PortTypeRow> custom({
    Expression<String>? ownerKind,
    Expression<String>? ownerId,
    Expression<String>? path,
    Expression<String>? type,
    Expression<String>? subType,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ownerKind != null) 'owner_kind': ownerKind,
      if (ownerId != null) 'owner_id': ownerId,
      if (path != null) 'path': path,
      if (type != null) 'type': type,
      if (subType != null) 'sub_type': subType,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PortTypesCompanion copyWith({
    Value<String>? ownerKind,
    Value<String>? ownerId,
    Value<String>? path,
    Value<String>? type,
    Value<String>? subType,
    Value<int>? rowid,
  }) {
    return PortTypesCompanion(
      ownerKind: ownerKind ?? this.ownerKind,
      ownerId: ownerId ?? this.ownerId,
      path: path ?? this.path,
      type: type ?? this.type,
      subType: subType ?? this.subType,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ownerKind.present) {
      map['owner_kind'] = Variable<String>(ownerKind.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (subType.present) {
      map['sub_type'] = Variable<String>(subType.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PortTypesCompanion(')
          ..write('ownerKind: $ownerKind, ')
          ..write('ownerId: $ownerId, ')
          ..write('path: $path, ')
          ..write('type: $type, ')
          ..write('subType: $subType, ')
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

  /// `mineral|gas|harvestable|remains|trade`.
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

class $EntityImagesTable extends EntityImages
    with TableInfo<$EntityImagesTable, EntityImage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EntityImagesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _thumbnailUrlMeta = const VerificationMeta(
    'thumbnailUrl',
  );
  @override
  late final GeneratedColumn<String> thumbnailUrl = GeneratedColumn<String>(
    'thumbnail_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<int> width = GeneratedColumn<int>(
    'width',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<int> height = GeneratedColumn<int>(
    'height',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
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
  @override
  List<GeneratedColumn> get $columns => [
    entityKind,
    entityId,
    url,
    thumbnailUrl,
    width,
    height,
    source,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'entity_images';
  @override
  VerificationContext validateIntegrity(
    Insertable<EntityImage> instance, {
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
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('thumbnail_url')) {
      context.handle(
        _thumbnailUrlMeta,
        thumbnailUrl.isAcceptableOrUnknown(
          data['thumbnail_url']!,
          _thumbnailUrlMeta,
        ),
      );
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {entityKind, entityId};
  @override
  EntityImage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EntityImage(
      entityKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_kind'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      thumbnailUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}thumbnail_url'],
      ),
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}width'],
      ),
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}height'],
      ),
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
    );
  }

  @override
  $EntityImagesTable createAlias(String alias) {
    return $EntityImagesTable(attachedDatabase, alias);
  }
}

class EntityImage extends DataClass implements Insertable<EntityImage> {
  /// [EntityKind.name] — `item|ship|commodity`.
  final String entityKind;
  final String entityId;

  /// The full-size picture (https).
  final String url;

  /// A smaller rendition of it (https), when the source has one.
  final String? thumbnailUrl;
  final int? width;
  final int? height;

  /// Who hosts it ("starcitizen.tools").
  final String source;
  const EntityImage({
    required this.entityKind,
    required this.entityId,
    required this.url,
    this.thumbnailUrl,
    this.width,
    this.height,
    required this.source,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['entity_kind'] = Variable<String>(entityKind);
    map['entity_id'] = Variable<String>(entityId);
    map['url'] = Variable<String>(url);
    if (!nullToAbsent || thumbnailUrl != null) {
      map['thumbnail_url'] = Variable<String>(thumbnailUrl);
    }
    if (!nullToAbsent || width != null) {
      map['width'] = Variable<int>(width);
    }
    if (!nullToAbsent || height != null) {
      map['height'] = Variable<int>(height);
    }
    map['source'] = Variable<String>(source);
    return map;
  }

  EntityImagesCompanion toCompanion(bool nullToAbsent) {
    return EntityImagesCompanion(
      entityKind: Value(entityKind),
      entityId: Value(entityId),
      url: Value(url),
      thumbnailUrl: thumbnailUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(thumbnailUrl),
      width: width == null && nullToAbsent
          ? const Value.absent()
          : Value(width),
      height: height == null && nullToAbsent
          ? const Value.absent()
          : Value(height),
      source: Value(source),
    );
  }

  factory EntityImage.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EntityImage(
      entityKind: serializer.fromJson<String>(json['entityKind']),
      entityId: serializer.fromJson<String>(json['entityId']),
      url: serializer.fromJson<String>(json['url']),
      thumbnailUrl: serializer.fromJson<String?>(json['thumbnailUrl']),
      width: serializer.fromJson<int?>(json['width']),
      height: serializer.fromJson<int?>(json['height']),
      source: serializer.fromJson<String>(json['source']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'entityKind': serializer.toJson<String>(entityKind),
      'entityId': serializer.toJson<String>(entityId),
      'url': serializer.toJson<String>(url),
      'thumbnailUrl': serializer.toJson<String?>(thumbnailUrl),
      'width': serializer.toJson<int?>(width),
      'height': serializer.toJson<int?>(height),
      'source': serializer.toJson<String>(source),
    };
  }

  EntityImage copyWith({
    String? entityKind,
    String? entityId,
    String? url,
    Value<String?> thumbnailUrl = const Value.absent(),
    Value<int?> width = const Value.absent(),
    Value<int?> height = const Value.absent(),
    String? source,
  }) => EntityImage(
    entityKind: entityKind ?? this.entityKind,
    entityId: entityId ?? this.entityId,
    url: url ?? this.url,
    thumbnailUrl: thumbnailUrl.present ? thumbnailUrl.value : this.thumbnailUrl,
    width: width.present ? width.value : this.width,
    height: height.present ? height.value : this.height,
    source: source ?? this.source,
  );
  EntityImage copyWithCompanion(EntityImagesCompanion data) {
    return EntityImage(
      entityKind: data.entityKind.present
          ? data.entityKind.value
          : this.entityKind,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      url: data.url.present ? data.url.value : this.url,
      thumbnailUrl: data.thumbnailUrl.present
          ? data.thumbnailUrl.value
          : this.thumbnailUrl,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      source: data.source.present ? data.source.value : this.source,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EntityImage(')
          ..write('entityKind: $entityKind, ')
          ..write('entityId: $entityId, ')
          ..write('url: $url, ')
          ..write('thumbnailUrl: $thumbnailUrl, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    entityKind,
    entityId,
    url,
    thumbnailUrl,
    width,
    height,
    source,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EntityImage &&
          other.entityKind == this.entityKind &&
          other.entityId == this.entityId &&
          other.url == this.url &&
          other.thumbnailUrl == this.thumbnailUrl &&
          other.width == this.width &&
          other.height == this.height &&
          other.source == this.source);
}

class EntityImagesCompanion extends UpdateCompanion<EntityImage> {
  final Value<String> entityKind;
  final Value<String> entityId;
  final Value<String> url;
  final Value<String?> thumbnailUrl;
  final Value<int?> width;
  final Value<int?> height;
  final Value<String> source;
  final Value<int> rowid;
  const EntityImagesCompanion({
    this.entityKind = const Value.absent(),
    this.entityId = const Value.absent(),
    this.url = const Value.absent(),
    this.thumbnailUrl = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.source = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EntityImagesCompanion.insert({
    required String entityKind,
    required String entityId,
    required String url,
    this.thumbnailUrl = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    required String source,
    this.rowid = const Value.absent(),
  }) : entityKind = Value(entityKind),
       entityId = Value(entityId),
       url = Value(url),
       source = Value(source);
  static Insertable<EntityImage> custom({
    Expression<String>? entityKind,
    Expression<String>? entityId,
    Expression<String>? url,
    Expression<String>? thumbnailUrl,
    Expression<int>? width,
    Expression<int>? height,
    Expression<String>? source,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (entityKind != null) 'entity_kind': entityKind,
      if (entityId != null) 'entity_id': entityId,
      if (url != null) 'url': url,
      if (thumbnailUrl != null) 'thumbnail_url': thumbnailUrl,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (source != null) 'source': source,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EntityImagesCompanion copyWith({
    Value<String>? entityKind,
    Value<String>? entityId,
    Value<String>? url,
    Value<String?>? thumbnailUrl,
    Value<int?>? width,
    Value<int?>? height,
    Value<String>? source,
    Value<int>? rowid,
  }) {
    return EntityImagesCompanion(
      entityKind: entityKind ?? this.entityKind,
      entityId: entityId ?? this.entityId,
      url: url ?? this.url,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      width: width ?? this.width,
      height: height ?? this.height,
      source: source ?? this.source,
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
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (thumbnailUrl.present) {
      map['thumbnail_url'] = Variable<String>(thumbnailUrl.value);
    }
    if (width.present) {
      map['width'] = Variable<int>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<int>(height.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EntityImagesCompanion(')
          ..write('entityKind: $entityKind, ')
          ..write('entityId: $entityId, ')
          ..write('url: $url, ')
          ..write('thumbnailUrl: $thumbnailUrl, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('source: $source, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BlueprintsTable extends Blueprints
    with TableInfo<$BlueprintsTable, BlueprintRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BlueprintsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _outputItemIdMeta = const VerificationMeta(
    'outputItemId',
  );
  @override
  late final GeneratedColumn<String> outputItemId = GeneratedColumn<String>(
    'output_item_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _outputTypeMeta = const VerificationMeta(
    'outputType',
  );
  @override
  late final GeneratedColumn<String> outputType = GeneratedColumn<String>(
    'output_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _craftSecondsMeta = const VerificationMeta(
    'craftSeconds',
  );
  @override
  late final GeneratedColumn<int> craftSeconds = GeneratedColumn<int>(
    'craft_seconds',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _defaultAvailableMeta = const VerificationMeta(
    'defaultAvailable',
  );
  @override
  late final GeneratedColumn<bool> defaultAvailable = GeneratedColumn<bool>(
    'default_available',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("default_available" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    nameNorm,
    outputItemId,
    outputType,
    grade,
    craftSeconds,
    defaultAvailable,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'blueprints';
  @override
  VerificationContext validateIntegrity(
    Insertable<BlueprintRow> instance, {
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
    if (data.containsKey('output_item_id')) {
      context.handle(
        _outputItemIdMeta,
        outputItemId.isAcceptableOrUnknown(
          data['output_item_id']!,
          _outputItemIdMeta,
        ),
      );
    }
    if (data.containsKey('output_type')) {
      context.handle(
        _outputTypeMeta,
        outputType.isAcceptableOrUnknown(data['output_type']!, _outputTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_outputTypeMeta);
    }
    if (data.containsKey('grade')) {
      context.handle(
        _gradeMeta,
        grade.isAcceptableOrUnknown(data['grade']!, _gradeMeta),
      );
    }
    if (data.containsKey('craft_seconds')) {
      context.handle(
        _craftSecondsMeta,
        craftSeconds.isAcceptableOrUnknown(
          data['craft_seconds']!,
          _craftSecondsMeta,
        ),
      );
    }
    if (data.containsKey('default_available')) {
      context.handle(
        _defaultAvailableMeta,
        defaultAvailable.isAcceptableOrUnknown(
          data['default_available']!,
          _defaultAvailableMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_defaultAvailableMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BlueprintRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BlueprintRow(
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
      outputItemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}output_item_id'],
      ),
      outputType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}output_type'],
      )!,
      grade: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}grade'],
      ),
      craftSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}craft_seconds'],
      ),
      defaultAvailable: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}default_available'],
      )!,
    );
  }

  @override
  $BlueprintsTable createAlias(String alias) {
    return $BlueprintsTable(attachedDatabase, alias);
  }
}

class BlueprintRow extends DataClass implements Insertable<BlueprintRow> {
  final String id;

  /// What it makes ("Killshot Rifle").
  final String name;
  final String nameNorm;
  final String? outputItemId;

  /// The made item's type, as the API labels it ("Weapon Gun").
  final String outputType;
  final String? grade;
  final int? craftSeconds;
  final bool defaultAvailable;
  const BlueprintRow({
    required this.id,
    required this.name,
    required this.nameNorm,
    this.outputItemId,
    required this.outputType,
    this.grade,
    this.craftSeconds,
    required this.defaultAvailable,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['name_norm'] = Variable<String>(nameNorm);
    if (!nullToAbsent || outputItemId != null) {
      map['output_item_id'] = Variable<String>(outputItemId);
    }
    map['output_type'] = Variable<String>(outputType);
    if (!nullToAbsent || grade != null) {
      map['grade'] = Variable<String>(grade);
    }
    if (!nullToAbsent || craftSeconds != null) {
      map['craft_seconds'] = Variable<int>(craftSeconds);
    }
    map['default_available'] = Variable<bool>(defaultAvailable);
    return map;
  }

  BlueprintsCompanion toCompanion(bool nullToAbsent) {
    return BlueprintsCompanion(
      id: Value(id),
      name: Value(name),
      nameNorm: Value(nameNorm),
      outputItemId: outputItemId == null && nullToAbsent
          ? const Value.absent()
          : Value(outputItemId),
      outputType: Value(outputType),
      grade: grade == null && nullToAbsent
          ? const Value.absent()
          : Value(grade),
      craftSeconds: craftSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(craftSeconds),
      defaultAvailable: Value(defaultAvailable),
    );
  }

  factory BlueprintRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BlueprintRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      nameNorm: serializer.fromJson<String>(json['nameNorm']),
      outputItemId: serializer.fromJson<String?>(json['outputItemId']),
      outputType: serializer.fromJson<String>(json['outputType']),
      grade: serializer.fromJson<String?>(json['grade']),
      craftSeconds: serializer.fromJson<int?>(json['craftSeconds']),
      defaultAvailable: serializer.fromJson<bool>(json['defaultAvailable']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'nameNorm': serializer.toJson<String>(nameNorm),
      'outputItemId': serializer.toJson<String?>(outputItemId),
      'outputType': serializer.toJson<String>(outputType),
      'grade': serializer.toJson<String?>(grade),
      'craftSeconds': serializer.toJson<int?>(craftSeconds),
      'defaultAvailable': serializer.toJson<bool>(defaultAvailable),
    };
  }

  BlueprintRow copyWith({
    String? id,
    String? name,
    String? nameNorm,
    Value<String?> outputItemId = const Value.absent(),
    String? outputType,
    Value<String?> grade = const Value.absent(),
    Value<int?> craftSeconds = const Value.absent(),
    bool? defaultAvailable,
  }) => BlueprintRow(
    id: id ?? this.id,
    name: name ?? this.name,
    nameNorm: nameNorm ?? this.nameNorm,
    outputItemId: outputItemId.present ? outputItemId.value : this.outputItemId,
    outputType: outputType ?? this.outputType,
    grade: grade.present ? grade.value : this.grade,
    craftSeconds: craftSeconds.present ? craftSeconds.value : this.craftSeconds,
    defaultAvailable: defaultAvailable ?? this.defaultAvailable,
  );
  BlueprintRow copyWithCompanion(BlueprintsCompanion data) {
    return BlueprintRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      nameNorm: data.nameNorm.present ? data.nameNorm.value : this.nameNorm,
      outputItemId: data.outputItemId.present
          ? data.outputItemId.value
          : this.outputItemId,
      outputType: data.outputType.present
          ? data.outputType.value
          : this.outputType,
      grade: data.grade.present ? data.grade.value : this.grade,
      craftSeconds: data.craftSeconds.present
          ? data.craftSeconds.value
          : this.craftSeconds,
      defaultAvailable: data.defaultAvailable.present
          ? data.defaultAvailable.value
          : this.defaultAvailable,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BlueprintRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('nameNorm: $nameNorm, ')
          ..write('outputItemId: $outputItemId, ')
          ..write('outputType: $outputType, ')
          ..write('grade: $grade, ')
          ..write('craftSeconds: $craftSeconds, ')
          ..write('defaultAvailable: $defaultAvailable')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    nameNorm,
    outputItemId,
    outputType,
    grade,
    craftSeconds,
    defaultAvailable,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BlueprintRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.nameNorm == this.nameNorm &&
          other.outputItemId == this.outputItemId &&
          other.outputType == this.outputType &&
          other.grade == this.grade &&
          other.craftSeconds == this.craftSeconds &&
          other.defaultAvailable == this.defaultAvailable);
}

class BlueprintsCompanion extends UpdateCompanion<BlueprintRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> nameNorm;
  final Value<String?> outputItemId;
  final Value<String> outputType;
  final Value<String?> grade;
  final Value<int?> craftSeconds;
  final Value<bool> defaultAvailable;
  final Value<int> rowid;
  const BlueprintsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.nameNorm = const Value.absent(),
    this.outputItemId = const Value.absent(),
    this.outputType = const Value.absent(),
    this.grade = const Value.absent(),
    this.craftSeconds = const Value.absent(),
    this.defaultAvailable = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BlueprintsCompanion.insert({
    required String id,
    required String name,
    required String nameNorm,
    this.outputItemId = const Value.absent(),
    required String outputType,
    this.grade = const Value.absent(),
    this.craftSeconds = const Value.absent(),
    required bool defaultAvailable,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       nameNorm = Value(nameNorm),
       outputType = Value(outputType),
       defaultAvailable = Value(defaultAvailable);
  static Insertable<BlueprintRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? nameNorm,
    Expression<String>? outputItemId,
    Expression<String>? outputType,
    Expression<String>? grade,
    Expression<int>? craftSeconds,
    Expression<bool>? defaultAvailable,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (nameNorm != null) 'name_norm': nameNorm,
      if (outputItemId != null) 'output_item_id': outputItemId,
      if (outputType != null) 'output_type': outputType,
      if (grade != null) 'grade': grade,
      if (craftSeconds != null) 'craft_seconds': craftSeconds,
      if (defaultAvailable != null) 'default_available': defaultAvailable,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BlueprintsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? nameNorm,
    Value<String?>? outputItemId,
    Value<String>? outputType,
    Value<String?>? grade,
    Value<int?>? craftSeconds,
    Value<bool>? defaultAvailable,
    Value<int>? rowid,
  }) {
    return BlueprintsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      nameNorm: nameNorm ?? this.nameNorm,
      outputItemId: outputItemId ?? this.outputItemId,
      outputType: outputType ?? this.outputType,
      grade: grade ?? this.grade,
      craftSeconds: craftSeconds ?? this.craftSeconds,
      defaultAvailable: defaultAvailable ?? this.defaultAvailable,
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
    if (outputItemId.present) {
      map['output_item_id'] = Variable<String>(outputItemId.value);
    }
    if (outputType.present) {
      map['output_type'] = Variable<String>(outputType.value);
    }
    if (grade.present) {
      map['grade'] = Variable<String>(grade.value);
    }
    if (craftSeconds.present) {
      map['craft_seconds'] = Variable<int>(craftSeconds.value);
    }
    if (defaultAvailable.present) {
      map['default_available'] = Variable<bool>(defaultAvailable.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BlueprintsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('nameNorm: $nameNorm, ')
          ..write('outputItemId: $outputItemId, ')
          ..write('outputType: $outputType, ')
          ..write('grade: $grade, ')
          ..write('craftSeconds: $craftSeconds, ')
          ..write('defaultAvailable: $defaultAvailable, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BlueprintIngredientsTable extends BlueprintIngredients
    with TableInfo<$BlueprintIngredientsTable, BlueprintIngredientRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BlueprintIngredientsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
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
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _quantityScuMeta = const VerificationMeta(
    'quantityScu',
  );
  @override
  late final GeneratedColumn<double> quantityScu = GeneratedColumn<double>(
    'quantity_scu',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    blueprintId,
    name,
    kind,
    quantity,
    quantityScu,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'blueprint_ingredients';
  @override
  VerificationContext validateIntegrity(
    Insertable<BlueprintIngredientRow> instance, {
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
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    }
    if (data.containsKey('quantity_scu')) {
      context.handle(
        _quantityScuMeta,
        quantityScu.isAcceptableOrUnknown(
          data['quantity_scu']!,
          _quantityScuMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {blueprintId, name};
  @override
  BlueprintIngredientRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BlueprintIngredientRow(
      blueprintId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}blueprint_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}quantity'],
      ),
      quantityScu: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}quantity_scu'],
      ),
    );
  }

  @override
  $BlueprintIngredientsTable createAlias(String alias) {
    return $BlueprintIngredientsTable(attachedDatabase, alias);
  }
}

class BlueprintIngredientRow extends DataClass
    implements Insertable<BlueprintIngredientRow> {
  final String blueprintId;
  final String name;

  /// `resource|item`.
  final String kind;
  final int? quantity;
  final double? quantityScu;
  const BlueprintIngredientRow({
    required this.blueprintId,
    required this.name,
    required this.kind,
    this.quantity,
    this.quantityScu,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['blueprint_id'] = Variable<String>(blueprintId);
    map['name'] = Variable<String>(name);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || quantity != null) {
      map['quantity'] = Variable<int>(quantity);
    }
    if (!nullToAbsent || quantityScu != null) {
      map['quantity_scu'] = Variable<double>(quantityScu);
    }
    return map;
  }

  BlueprintIngredientsCompanion toCompanion(bool nullToAbsent) {
    return BlueprintIngredientsCompanion(
      blueprintId: Value(blueprintId),
      name: Value(name),
      kind: Value(kind),
      quantity: quantity == null && nullToAbsent
          ? const Value.absent()
          : Value(quantity),
      quantityScu: quantityScu == null && nullToAbsent
          ? const Value.absent()
          : Value(quantityScu),
    );
  }

  factory BlueprintIngredientRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BlueprintIngredientRow(
      blueprintId: serializer.fromJson<String>(json['blueprintId']),
      name: serializer.fromJson<String>(json['name']),
      kind: serializer.fromJson<String>(json['kind']),
      quantity: serializer.fromJson<int?>(json['quantity']),
      quantityScu: serializer.fromJson<double?>(json['quantityScu']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'blueprintId': serializer.toJson<String>(blueprintId),
      'name': serializer.toJson<String>(name),
      'kind': serializer.toJson<String>(kind),
      'quantity': serializer.toJson<int?>(quantity),
      'quantityScu': serializer.toJson<double?>(quantityScu),
    };
  }

  BlueprintIngredientRow copyWith({
    String? blueprintId,
    String? name,
    String? kind,
    Value<int?> quantity = const Value.absent(),
    Value<double?> quantityScu = const Value.absent(),
  }) => BlueprintIngredientRow(
    blueprintId: blueprintId ?? this.blueprintId,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    quantity: quantity.present ? quantity.value : this.quantity,
    quantityScu: quantityScu.present ? quantityScu.value : this.quantityScu,
  );
  BlueprintIngredientRow copyWithCompanion(BlueprintIngredientsCompanion data) {
    return BlueprintIngredientRow(
      blueprintId: data.blueprintId.present
          ? data.blueprintId.value
          : this.blueprintId,
      name: data.name.present ? data.name.value : this.name,
      kind: data.kind.present ? data.kind.value : this.kind,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      quantityScu: data.quantityScu.present
          ? data.quantityScu.value
          : this.quantityScu,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BlueprintIngredientRow(')
          ..write('blueprintId: $blueprintId, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('quantity: $quantity, ')
          ..write('quantityScu: $quantityScu')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(blueprintId, name, kind, quantity, quantityScu);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BlueprintIngredientRow &&
          other.blueprintId == this.blueprintId &&
          other.name == this.name &&
          other.kind == this.kind &&
          other.quantity == this.quantity &&
          other.quantityScu == this.quantityScu);
}

class BlueprintIngredientsCompanion
    extends UpdateCompanion<BlueprintIngredientRow> {
  final Value<String> blueprintId;
  final Value<String> name;
  final Value<String> kind;
  final Value<int?> quantity;
  final Value<double?> quantityScu;
  final Value<int> rowid;
  const BlueprintIngredientsCompanion({
    this.blueprintId = const Value.absent(),
    this.name = const Value.absent(),
    this.kind = const Value.absent(),
    this.quantity = const Value.absent(),
    this.quantityScu = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BlueprintIngredientsCompanion.insert({
    required String blueprintId,
    required String name,
    required String kind,
    this.quantity = const Value.absent(),
    this.quantityScu = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : blueprintId = Value(blueprintId),
       name = Value(name),
       kind = Value(kind);
  static Insertable<BlueprintIngredientRow> custom({
    Expression<String>? blueprintId,
    Expression<String>? name,
    Expression<String>? kind,
    Expression<int>? quantity,
    Expression<double>? quantityScu,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (blueprintId != null) 'blueprint_id': blueprintId,
      if (name != null) 'name': name,
      if (kind != null) 'kind': kind,
      if (quantity != null) 'quantity': quantity,
      if (quantityScu != null) 'quantity_scu': quantityScu,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BlueprintIngredientsCompanion copyWith({
    Value<String>? blueprintId,
    Value<String>? name,
    Value<String>? kind,
    Value<int?>? quantity,
    Value<double?>? quantityScu,
    Value<int>? rowid,
  }) {
    return BlueprintIngredientsCompanion(
      blueprintId: blueprintId ?? this.blueprintId,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      quantity: quantity ?? this.quantity,
      quantityScu: quantityScu ?? this.quantityScu,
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
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<int>(quantity.value);
    }
    if (quantityScu.present) {
      map['quantity_scu'] = Variable<double>(quantityScu.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BlueprintIngredientsCompanion(')
          ..write('blueprintId: $blueprintId, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('quantity: $quantity, ')
          ..write('quantityScu: $quantityScu, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MissionsTable extends Missions
    with TableInfo<$MissionsTable, MissionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MissionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _giverMeta = const VerificationMeta('giver');
  @override
  late final GeneratedColumn<String> giver = GeneratedColumn<String>(
    'giver',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _illegalMeta = const VerificationMeta(
    'illegal',
  );
  @override
  late final GeneratedColumn<bool> illegal = GeneratedColumn<bool>(
    'illegal',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("illegal" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [id, title, giver, illegal];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'missions';
  @override
  VerificationContext validateIntegrity(
    Insertable<MissionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('giver')) {
      context.handle(
        _giverMeta,
        giver.isAcceptableOrUnknown(data['giver']!, _giverMeta),
      );
    }
    if (data.containsKey('illegal')) {
      context.handle(
        _illegalMeta,
        illegal.isAcceptableOrUnknown(data['illegal']!, _illegalMeta),
      );
    } else if (isInserting) {
      context.missing(_illegalMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MissionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MissionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      giver: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}giver'],
      ),
      illegal: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}illegal'],
      )!,
    );
  }

  @override
  $MissionsTable createAlias(String alias) {
    return $MissionsTable(attachedDatabase, alias);
  }
}

class MissionRow extends DataClass implements Insertable<MissionRow> {
  final String id;
  final String title;
  final String? giver;
  final bool illegal;
  const MissionRow({
    required this.id,
    required this.title,
    this.giver,
    required this.illegal,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || giver != null) {
      map['giver'] = Variable<String>(giver);
    }
    map['illegal'] = Variable<bool>(illegal);
    return map;
  }

  MissionsCompanion toCompanion(bool nullToAbsent) {
    return MissionsCompanion(
      id: Value(id),
      title: Value(title),
      giver: giver == null && nullToAbsent
          ? const Value.absent()
          : Value(giver),
      illegal: Value(illegal),
    );
  }

  factory MissionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MissionRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      giver: serializer.fromJson<String?>(json['giver']),
      illegal: serializer.fromJson<bool>(json['illegal']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'giver': serializer.toJson<String?>(giver),
      'illegal': serializer.toJson<bool>(illegal),
    };
  }

  MissionRow copyWith({
    String? id,
    String? title,
    Value<String?> giver = const Value.absent(),
    bool? illegal,
  }) => MissionRow(
    id: id ?? this.id,
    title: title ?? this.title,
    giver: giver.present ? giver.value : this.giver,
    illegal: illegal ?? this.illegal,
  );
  MissionRow copyWithCompanion(MissionsCompanion data) {
    return MissionRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      giver: data.giver.present ? data.giver.value : this.giver,
      illegal: data.illegal.present ? data.illegal.value : this.illegal,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MissionRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('giver: $giver, ')
          ..write('illegal: $illegal')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, title, giver, illegal);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MissionRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.giver == this.giver &&
          other.illegal == this.illegal);
}

class MissionsCompanion extends UpdateCompanion<MissionRow> {
  final Value<String> id;
  final Value<String> title;
  final Value<String?> giver;
  final Value<bool> illegal;
  final Value<int> rowid;
  const MissionsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.giver = const Value.absent(),
    this.illegal = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MissionsCompanion.insert({
    required String id,
    required String title,
    this.giver = const Value.absent(),
    required bool illegal,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       illegal = Value(illegal);
  static Insertable<MissionRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? giver,
    Expression<bool>? illegal,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (giver != null) 'giver': giver,
      if (illegal != null) 'illegal': illegal,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MissionsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String?>? giver,
    Value<bool>? illegal,
    Value<int>? rowid,
  }) {
    return MissionsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      giver: giver ?? this.giver,
      illegal: illegal ?? this.illegal,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (giver.present) {
      map['giver'] = Variable<String>(giver.value);
    }
    if (illegal.present) {
      map['illegal'] = Variable<bool>(illegal.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MissionsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('giver: $giver, ')
          ..write('illegal: $illegal, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BlueprintDropsTable extends BlueprintDrops
    with TableInfo<$BlueprintDropsTable, BlueprintDropRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BlueprintDropsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _missionIdMeta = const VerificationMeta(
    'missionId',
  );
  @override
  late final GeneratedColumn<String> missionId = GeneratedColumn<String>(
    'mission_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _poolIdMeta = const VerificationMeta('poolId');
  @override
  late final GeneratedColumn<String> poolId = GeneratedColumn<String>(
    'pool_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dropChanceMeta = const VerificationMeta(
    'dropChance',
  );
  @override
  late final GeneratedColumn<double> dropChance = GeneratedColumn<double>(
    'drop_chance',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _poolSizeMeta = const VerificationMeta(
    'poolSize',
  );
  @override
  late final GeneratedColumn<int> poolSize = GeneratedColumn<int>(
    'pool_size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    blueprintId,
    missionId,
    poolId,
    dropChance,
    poolSize,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'blueprint_drops';
  @override
  VerificationContext validateIntegrity(
    Insertable<BlueprintDropRow> instance, {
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
    if (data.containsKey('mission_id')) {
      context.handle(
        _missionIdMeta,
        missionId.isAcceptableOrUnknown(data['mission_id']!, _missionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_missionIdMeta);
    }
    if (data.containsKey('pool_id')) {
      context.handle(
        _poolIdMeta,
        poolId.isAcceptableOrUnknown(data['pool_id']!, _poolIdMeta),
      );
    } else if (isInserting) {
      context.missing(_poolIdMeta);
    }
    if (data.containsKey('drop_chance')) {
      context.handle(
        _dropChanceMeta,
        dropChance.isAcceptableOrUnknown(data['drop_chance']!, _dropChanceMeta),
      );
    } else if (isInserting) {
      context.missing(_dropChanceMeta);
    }
    if (data.containsKey('pool_size')) {
      context.handle(
        _poolSizeMeta,
        poolSize.isAcceptableOrUnknown(data['pool_size']!, _poolSizeMeta),
      );
    } else if (isInserting) {
      context.missing(_poolSizeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {blueprintId, missionId, poolId};
  @override
  BlueprintDropRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BlueprintDropRow(
      blueprintId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}blueprint_id'],
      )!,
      missionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mission_id'],
      )!,
      poolId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pool_id'],
      )!,
      dropChance: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}drop_chance'],
      )!,
      poolSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pool_size'],
      )!,
    );
  }

  @override
  $BlueprintDropsTable createAlias(String alias) {
    return $BlueprintDropsTable(attachedDatabase, alias);
  }
}

class BlueprintDropRow extends DataClass
    implements Insertable<BlueprintDropRow> {
  final String blueprintId;
  final String missionId;
  final String poolId;
  final double dropChance;
  final int poolSize;
  const BlueprintDropRow({
    required this.blueprintId,
    required this.missionId,
    required this.poolId,
    required this.dropChance,
    required this.poolSize,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['blueprint_id'] = Variable<String>(blueprintId);
    map['mission_id'] = Variable<String>(missionId);
    map['pool_id'] = Variable<String>(poolId);
    map['drop_chance'] = Variable<double>(dropChance);
    map['pool_size'] = Variable<int>(poolSize);
    return map;
  }

  BlueprintDropsCompanion toCompanion(bool nullToAbsent) {
    return BlueprintDropsCompanion(
      blueprintId: Value(blueprintId),
      missionId: Value(missionId),
      poolId: Value(poolId),
      dropChance: Value(dropChance),
      poolSize: Value(poolSize),
    );
  }

  factory BlueprintDropRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BlueprintDropRow(
      blueprintId: serializer.fromJson<String>(json['blueprintId']),
      missionId: serializer.fromJson<String>(json['missionId']),
      poolId: serializer.fromJson<String>(json['poolId']),
      dropChance: serializer.fromJson<double>(json['dropChance']),
      poolSize: serializer.fromJson<int>(json['poolSize']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'blueprintId': serializer.toJson<String>(blueprintId),
      'missionId': serializer.toJson<String>(missionId),
      'poolId': serializer.toJson<String>(poolId),
      'dropChance': serializer.toJson<double>(dropChance),
      'poolSize': serializer.toJson<int>(poolSize),
    };
  }

  BlueprintDropRow copyWith({
    String? blueprintId,
    String? missionId,
    String? poolId,
    double? dropChance,
    int? poolSize,
  }) => BlueprintDropRow(
    blueprintId: blueprintId ?? this.blueprintId,
    missionId: missionId ?? this.missionId,
    poolId: poolId ?? this.poolId,
    dropChance: dropChance ?? this.dropChance,
    poolSize: poolSize ?? this.poolSize,
  );
  BlueprintDropRow copyWithCompanion(BlueprintDropsCompanion data) {
    return BlueprintDropRow(
      blueprintId: data.blueprintId.present
          ? data.blueprintId.value
          : this.blueprintId,
      missionId: data.missionId.present ? data.missionId.value : this.missionId,
      poolId: data.poolId.present ? data.poolId.value : this.poolId,
      dropChance: data.dropChance.present
          ? data.dropChance.value
          : this.dropChance,
      poolSize: data.poolSize.present ? data.poolSize.value : this.poolSize,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BlueprintDropRow(')
          ..write('blueprintId: $blueprintId, ')
          ..write('missionId: $missionId, ')
          ..write('poolId: $poolId, ')
          ..write('dropChance: $dropChance, ')
          ..write('poolSize: $poolSize')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(blueprintId, missionId, poolId, dropChance, poolSize);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BlueprintDropRow &&
          other.blueprintId == this.blueprintId &&
          other.missionId == this.missionId &&
          other.poolId == this.poolId &&
          other.dropChance == this.dropChance &&
          other.poolSize == this.poolSize);
}

class BlueprintDropsCompanion extends UpdateCompanion<BlueprintDropRow> {
  final Value<String> blueprintId;
  final Value<String> missionId;
  final Value<String> poolId;
  final Value<double> dropChance;
  final Value<int> poolSize;
  final Value<int> rowid;
  const BlueprintDropsCompanion({
    this.blueprintId = const Value.absent(),
    this.missionId = const Value.absent(),
    this.poolId = const Value.absent(),
    this.dropChance = const Value.absent(),
    this.poolSize = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BlueprintDropsCompanion.insert({
    required String blueprintId,
    required String missionId,
    required String poolId,
    required double dropChance,
    required int poolSize,
    this.rowid = const Value.absent(),
  }) : blueprintId = Value(blueprintId),
       missionId = Value(missionId),
       poolId = Value(poolId),
       dropChance = Value(dropChance),
       poolSize = Value(poolSize);
  static Insertable<BlueprintDropRow> custom({
    Expression<String>? blueprintId,
    Expression<String>? missionId,
    Expression<String>? poolId,
    Expression<double>? dropChance,
    Expression<int>? poolSize,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (blueprintId != null) 'blueprint_id': blueprintId,
      if (missionId != null) 'mission_id': missionId,
      if (poolId != null) 'pool_id': poolId,
      if (dropChance != null) 'drop_chance': dropChance,
      if (poolSize != null) 'pool_size': poolSize,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BlueprintDropsCompanion copyWith({
    Value<String>? blueprintId,
    Value<String>? missionId,
    Value<String>? poolId,
    Value<double>? dropChance,
    Value<int>? poolSize,
    Value<int>? rowid,
  }) {
    return BlueprintDropsCompanion(
      blueprintId: blueprintId ?? this.blueprintId,
      missionId: missionId ?? this.missionId,
      poolId: poolId ?? this.poolId,
      dropChance: dropChance ?? this.dropChance,
      poolSize: poolSize ?? this.poolSize,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (blueprintId.present) {
      map['blueprint_id'] = Variable<String>(blueprintId.value);
    }
    if (missionId.present) {
      map['mission_id'] = Variable<String>(missionId.value);
    }
    if (poolId.present) {
      map['pool_id'] = Variable<String>(poolId.value);
    }
    if (dropChance.present) {
      map['drop_chance'] = Variable<double>(dropChance.value);
    }
    if (poolSize.present) {
      map['pool_size'] = Variable<int>(poolSize.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BlueprintDropsCompanion(')
          ..write('blueprintId: $blueprintId, ')
          ..write('missionId: $missionId, ')
          ..write('poolId: $poolId, ')
          ..write('dropChance: $dropChance, ')
          ..write('poolSize: $poolSize, ')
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
  static const VerificationMeta _methodMeta = const VerificationMeta('method');
  @override
  late final GeneratedColumn<String> method = GeneratedColumn<String>(
    'method',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _yieldPercentMeta = const VerificationMeta(
    'yieldPercent',
  );
  @override
  late final GeneratedColumn<double> yieldPercent = GeneratedColumn<double>(
    'yield_percent',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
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
  List<GeneratedColumn> get $columns => [
    commodityId,
    locationId,
    method,
    yieldPercent,
    note,
  ];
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
    if (data.containsKey('method')) {
      context.handle(
        _methodMeta,
        method.isAcceptableOrUnknown(data['method']!, _methodMeta),
      );
    } else if (isInserting) {
      context.missing(_methodMeta);
    }
    if (data.containsKey('yield_percent')) {
      context.handle(
        _yieldPercentMeta,
        yieldPercent.isAcceptableOrUnknown(
          data['yield_percent']!,
          _yieldPercentMeta,
        ),
      );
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
  Set<GeneratedColumn> get $primaryKey => {commodityId, locationId, method};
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
      method: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}method'],
      )!,
      yieldPercent: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}yield_percent'],
      ),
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

  /// [SiteMethod.name].
  final String method;

  /// This ore's share of the rocks there, in percent (Strata's relative
  /// yield); null when the source gives none.
  final double? yieldPercent;
  final String note;
  const MineableSite({
    required this.commodityId,
    required this.locationId,
    required this.method,
    this.yieldPercent,
    required this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['commodity_id'] = Variable<String>(commodityId);
    map['location_id'] = Variable<String>(locationId);
    map['method'] = Variable<String>(method);
    if (!nullToAbsent || yieldPercent != null) {
      map['yield_percent'] = Variable<double>(yieldPercent);
    }
    map['note'] = Variable<String>(note);
    return map;
  }

  MineableSitesCompanion toCompanion(bool nullToAbsent) {
    return MineableSitesCompanion(
      commodityId: Value(commodityId),
      locationId: Value(locationId),
      method: Value(method),
      yieldPercent: yieldPercent == null && nullToAbsent
          ? const Value.absent()
          : Value(yieldPercent),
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
      method: serializer.fromJson<String>(json['method']),
      yieldPercent: serializer.fromJson<double?>(json['yieldPercent']),
      note: serializer.fromJson<String>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'commodityId': serializer.toJson<String>(commodityId),
      'locationId': serializer.toJson<String>(locationId),
      'method': serializer.toJson<String>(method),
      'yieldPercent': serializer.toJson<double?>(yieldPercent),
      'note': serializer.toJson<String>(note),
    };
  }

  MineableSite copyWith({
    String? commodityId,
    String? locationId,
    String? method,
    Value<double?> yieldPercent = const Value.absent(),
    String? note,
  }) => MineableSite(
    commodityId: commodityId ?? this.commodityId,
    locationId: locationId ?? this.locationId,
    method: method ?? this.method,
    yieldPercent: yieldPercent.present ? yieldPercent.value : this.yieldPercent,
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
      method: data.method.present ? data.method.value : this.method,
      yieldPercent: data.yieldPercent.present
          ? data.yieldPercent.value
          : this.yieldPercent,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MineableSite(')
          ..write('commodityId: $commodityId, ')
          ..write('locationId: $locationId, ')
          ..write('method: $method, ')
          ..write('yieldPercent: $yieldPercent, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(commodityId, locationId, method, yieldPercent, note);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MineableSite &&
          other.commodityId == this.commodityId &&
          other.locationId == this.locationId &&
          other.method == this.method &&
          other.yieldPercent == this.yieldPercent &&
          other.note == this.note);
}

class MineableSitesCompanion extends UpdateCompanion<MineableSite> {
  final Value<String> commodityId;
  final Value<String> locationId;
  final Value<String> method;
  final Value<double?> yieldPercent;
  final Value<String> note;
  final Value<int> rowid;
  const MineableSitesCompanion({
    this.commodityId = const Value.absent(),
    this.locationId = const Value.absent(),
    this.method = const Value.absent(),
    this.yieldPercent = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MineableSitesCompanion.insert({
    required String commodityId,
    required String locationId,
    required String method,
    this.yieldPercent = const Value.absent(),
    required String note,
    this.rowid = const Value.absent(),
  }) : commodityId = Value(commodityId),
       locationId = Value(locationId),
       method = Value(method),
       note = Value(note);
  static Insertable<MineableSite> custom({
    Expression<String>? commodityId,
    Expression<String>? locationId,
    Expression<String>? method,
    Expression<double>? yieldPercent,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (commodityId != null) 'commodity_id': commodityId,
      if (locationId != null) 'location_id': locationId,
      if (method != null) 'method': method,
      if (yieldPercent != null) 'yield_percent': yieldPercent,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MineableSitesCompanion copyWith({
    Value<String>? commodityId,
    Value<String>? locationId,
    Value<String>? method,
    Value<double?>? yieldPercent,
    Value<String>? note,
    Value<int>? rowid,
  }) {
    return MineableSitesCompanion(
      commodityId: commodityId ?? this.commodityId,
      locationId: locationId ?? this.locationId,
      method: method ?? this.method,
      yieldPercent: yieldPercent ?? this.yieldPercent,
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
    if (method.present) {
      map['method'] = Variable<String>(method.value);
    }
    if (yieldPercent.present) {
      map['yield_percent'] = Variable<double>(yieldPercent.value);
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
          ..write('method: $method, ')
          ..write('yieldPercent: $yieldPercent, ')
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

  /// What the text is (`kLicenseGameData`: our lines from game data;
  /// `kLicenseCigText`: Cloud Imperium's own words, reused as fan content).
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

class $GameIdsTable extends GameIds with TableInfo<$GameIdsTable, GameIdRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GameIdsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _idTypeMeta = const VerificationMeta('idType');
  @override
  late final GeneratedColumn<String> idType = GeneratedColumn<String>(
    'id_type',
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
  List<GeneratedColumn> get $columns => [entityKind, entityId, idType, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'game_ids';
  @override
  VerificationContext validateIntegrity(
    Insertable<GameIdRow> instance, {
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
    if (data.containsKey('id_type')) {
      context.handle(
        _idTypeMeta,
        idType.isAcceptableOrUnknown(data['id_type']!, _idTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_idTypeMeta);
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
  Set<GeneratedColumn> get $primaryKey => {entityKind, entityId, idType, value};
  @override
  GameIdRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GameIdRow(
      entityKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_kind'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      idType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id_type'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $GameIdsTable createAlias(String alias) {
    return $GameIdsTable(attachedDatabase, alias);
  }
}

class GameIdRow extends DataClass implements Insertable<GameIdRow> {
  /// [EntityKind] name.
  final String entityKind;
  final String entityId;

  /// [GameIdType] name.
  final String idType;
  final String value;
  const GameIdRow({
    required this.entityKind,
    required this.entityId,
    required this.idType,
    required this.value,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['entity_kind'] = Variable<String>(entityKind);
    map['entity_id'] = Variable<String>(entityId);
    map['id_type'] = Variable<String>(idType);
    map['value'] = Variable<String>(value);
    return map;
  }

  GameIdsCompanion toCompanion(bool nullToAbsent) {
    return GameIdsCompanion(
      entityKind: Value(entityKind),
      entityId: Value(entityId),
      idType: Value(idType),
      value: Value(value),
    );
  }

  factory GameIdRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GameIdRow(
      entityKind: serializer.fromJson<String>(json['entityKind']),
      entityId: serializer.fromJson<String>(json['entityId']),
      idType: serializer.fromJson<String>(json['idType']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'entityKind': serializer.toJson<String>(entityKind),
      'entityId': serializer.toJson<String>(entityId),
      'idType': serializer.toJson<String>(idType),
      'value': serializer.toJson<String>(value),
    };
  }

  GameIdRow copyWith({
    String? entityKind,
    String? entityId,
    String? idType,
    String? value,
  }) => GameIdRow(
    entityKind: entityKind ?? this.entityKind,
    entityId: entityId ?? this.entityId,
    idType: idType ?? this.idType,
    value: value ?? this.value,
  );
  GameIdRow copyWithCompanion(GameIdsCompanion data) {
    return GameIdRow(
      entityKind: data.entityKind.present
          ? data.entityKind.value
          : this.entityKind,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      idType: data.idType.present ? data.idType.value : this.idType,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GameIdRow(')
          ..write('entityKind: $entityKind, ')
          ..write('entityId: $entityId, ')
          ..write('idType: $idType, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(entityKind, entityId, idType, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GameIdRow &&
          other.entityKind == this.entityKind &&
          other.entityId == this.entityId &&
          other.idType == this.idType &&
          other.value == this.value);
}

class GameIdsCompanion extends UpdateCompanion<GameIdRow> {
  final Value<String> entityKind;
  final Value<String> entityId;
  final Value<String> idType;
  final Value<String> value;
  final Value<int> rowid;
  const GameIdsCompanion({
    this.entityKind = const Value.absent(),
    this.entityId = const Value.absent(),
    this.idType = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GameIdsCompanion.insert({
    required String entityKind,
    required String entityId,
    required String idType,
    required String value,
    this.rowid = const Value.absent(),
  }) : entityKind = Value(entityKind),
       entityId = Value(entityId),
       idType = Value(idType),
       value = Value(value);
  static Insertable<GameIdRow> custom({
    Expression<String>? entityKind,
    Expression<String>? entityId,
    Expression<String>? idType,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (entityKind != null) 'entity_kind': entityKind,
      if (entityId != null) 'entity_id': entityId,
      if (idType != null) 'id_type': idType,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GameIdsCompanion copyWith({
    Value<String>? entityKind,
    Value<String>? entityId,
    Value<String>? idType,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return GameIdsCompanion(
      entityKind: entityKind ?? this.entityKind,
      entityId: entityId ?? this.entityId,
      idType: idType ?? this.idType,
      value: value ?? this.value,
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
    if (idType.present) {
      map['id_type'] = Variable<String>(idType.value);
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
    return (StringBuffer('GameIdsCompanion(')
          ..write('entityKind: $entityKind, ')
          ..write('entityId: $entityId, ')
          ..write('idType: $idType, ')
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
  late final $PortsTable ports = $PortsTable(this);
  late final $PortTypesTable portTypes = $PortTypesTable(this);
  late final $LocationsTable locations = $LocationsTable(this);
  late final $ShopsTable shops = $ShopsTable(this);
  late final $ShopInventoryTable shopInventory = $ShopInventoryTable(this);
  late final $CommoditiesTable commodities = $CommoditiesTable(this);
  late final $EntityAttributesTable entityAttributes = $EntityAttributesTable(
    this,
  );
  late final $EntityImagesTable entityImages = $EntityImagesTable(this);
  late final $BlueprintsTable blueprints = $BlueprintsTable(this);
  late final $BlueprintIngredientsTable blueprintIngredients =
      $BlueprintIngredientsTable(this);
  late final $MissionsTable missions = $MissionsTable(this);
  late final $BlueprintDropsTable blueprintDrops = $BlueprintDropsTable(this);
  late final $MineableSitesTable mineableSites = $MineableSitesTable(this);
  late final $LoreChunksTable loreChunks = $LoreChunksTable(this);
  late final $CorpusMetaTableTable corpusMetaTable = $CorpusMetaTableTable(
    this,
  );
  late final $GameIdsTable gameIds = $GameIdsTable(this);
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
  late final Index idxPortsStockItem = Index(
    'idx_ports_stock_item',
    'CREATE INDEX idx_ports_stock_item ON ports (stock_item_id)',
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
  late final Index idxBlueprintDropsBlueprint = Index(
    'idx_blueprint_drops_blueprint',
    'CREATE INDEX idx_blueprint_drops_blueprint ON blueprint_drops (blueprint_id)',
  );
  late final Index idxLoreChunksEntityRef = Index(
    'idx_lore_chunks_entity_ref',
    'CREATE INDEX idx_lore_chunks_entity_ref ON lore_chunks (entity_ref)',
  );
  late final Index idxGameIdsValue = Index(
    'idx_game_ids_value',
    'CREATE INDEX idx_game_ids_value ON game_ids (id_type, value)',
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
    ports,
    portTypes,
    locations,
    shops,
    shopInventory,
    commodities,
    entityAttributes,
    entityImages,
    blueprints,
    blueprintIngredients,
    missions,
    blueprintDrops,
    mineableSites,
    loreChunks,
    corpusMetaTable,
    gameIds,
    idxItemsNameNorm,
    idxItemsFamily,
    idxShipsNameNorm,
    idxPortsStockItem,
    idxLocationsNameNorm,
    idxShopInventoryItem,
    idxCommoditiesNameNorm,
    idxEntityAttributesRank,
    idxBlueprintDropsBlueprint,
    idxLoreChunksEntityRef,
    idxGameIdsValue,
  ];
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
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
      Value<bool> listed,
      Value<bool> baseVariant,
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
      Value<bool> listed,
      Value<bool> baseVariant,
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

  ColumnFilters<bool> get listed => $composableBuilder(
    column: $table.listed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get baseVariant => $composableBuilder(
    column: $table.baseVariant,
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

  ColumnOrderings<bool> get listed => $composableBuilder(
    column: $table.listed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get baseVariant => $composableBuilder(
    column: $table.baseVariant,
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

  GeneratedColumn<bool> get listed =>
      $composableBuilder(column: $table.listed, builder: (column) => column);

  GeneratedColumn<bool> get baseVariant => $composableBuilder(
    column: $table.baseVariant,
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
                Value<bool> listed = const Value.absent(),
                Value<bool> baseVariant = const Value.absent(),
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
                listed: listed,
                baseVariant: baseVariant,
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
                Value<bool> listed = const Value.absent(),
                Value<bool> baseVariant = const Value.absent(),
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
                listed: listed,
                baseVariant: baseVariant,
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
typedef $$PortsTableCreateCompanionBuilder =
    PortsCompanion Function({
      required String ownerKind,
      required String ownerId,
      required String path,
      Value<String?> parentPath,
      required String name,
      Value<String?> category,
      Value<int?> minSize,
      Value<int?> maxSize,
      required bool editable,
      Value<String?> stockItemId,
      Value<int> rowid,
    });
typedef $$PortsTableUpdateCompanionBuilder =
    PortsCompanion Function({
      Value<String> ownerKind,
      Value<String> ownerId,
      Value<String> path,
      Value<String?> parentPath,
      Value<String> name,
      Value<String?> category,
      Value<int?> minSize,
      Value<int?> maxSize,
      Value<bool> editable,
      Value<String?> stockItemId,
      Value<int> rowid,
    });

class $$PortsTableFilterComposer
    extends Composer<_$UniverseDatabase, $PortsTable> {
  $$PortsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ownerKind => $composableBuilder(
    column: $table.ownerKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentPath => $composableBuilder(
    column: $table.parentPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minSize => $composableBuilder(
    column: $table.minSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxSize => $composableBuilder(
    column: $table.maxSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get editable => $composableBuilder(
    column: $table.editable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stockItemId => $composableBuilder(
    column: $table.stockItemId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PortsTableOrderingComposer
    extends Composer<_$UniverseDatabase, $PortsTable> {
  $$PortsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ownerKind => $composableBuilder(
    column: $table.ownerKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentPath => $composableBuilder(
    column: $table.parentPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minSize => $composableBuilder(
    column: $table.minSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxSize => $composableBuilder(
    column: $table.maxSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get editable => $composableBuilder(
    column: $table.editable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stockItemId => $composableBuilder(
    column: $table.stockItemId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PortsTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $PortsTable> {
  $$PortsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ownerKind =>
      $composableBuilder(column: $table.ownerKind, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<String> get parentPath => $composableBuilder(
    column: $table.parentPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get minSize =>
      $composableBuilder(column: $table.minSize, builder: (column) => column);

  GeneratedColumn<int> get maxSize =>
      $composableBuilder(column: $table.maxSize, builder: (column) => column);

  GeneratedColumn<bool> get editable =>
      $composableBuilder(column: $table.editable, builder: (column) => column);

  GeneratedColumn<String> get stockItemId => $composableBuilder(
    column: $table.stockItemId,
    builder: (column) => column,
  );
}

class $$PortsTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $PortsTable,
          PortRow,
          $$PortsTableFilterComposer,
          $$PortsTableOrderingComposer,
          $$PortsTableAnnotationComposer,
          $$PortsTableCreateCompanionBuilder,
          $$PortsTableUpdateCompanionBuilder,
          (PortRow, BaseReferences<_$UniverseDatabase, $PortsTable, PortRow>),
          PortRow,
          PrefetchHooks Function()
        > {
  $$PortsTableTableManager(_$UniverseDatabase db, $PortsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PortsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PortsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PortsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ownerKind = const Value.absent(),
                Value<String> ownerId = const Value.absent(),
                Value<String> path = const Value.absent(),
                Value<String?> parentPath = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> category = const Value.absent(),
                Value<int?> minSize = const Value.absent(),
                Value<int?> maxSize = const Value.absent(),
                Value<bool> editable = const Value.absent(),
                Value<String?> stockItemId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PortsCompanion(
                ownerKind: ownerKind,
                ownerId: ownerId,
                path: path,
                parentPath: parentPath,
                name: name,
                category: category,
                minSize: minSize,
                maxSize: maxSize,
                editable: editable,
                stockItemId: stockItemId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ownerKind,
                required String ownerId,
                required String path,
                Value<String?> parentPath = const Value.absent(),
                required String name,
                Value<String?> category = const Value.absent(),
                Value<int?> minSize = const Value.absent(),
                Value<int?> maxSize = const Value.absent(),
                required bool editable,
                Value<String?> stockItemId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PortsCompanion.insert(
                ownerKind: ownerKind,
                ownerId: ownerId,
                path: path,
                parentPath: parentPath,
                name: name,
                category: category,
                minSize: minSize,
                maxSize: maxSize,
                editable: editable,
                stockItemId: stockItemId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PortsTable, PortRow>(table),
                  BaseReferences<_$UniverseDatabase, $PortsTable, PortRow>(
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

typedef $$PortsTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $PortsTable,
      PortRow,
      $$PortsTableFilterComposer,
      $$PortsTableOrderingComposer,
      $$PortsTableAnnotationComposer,
      $$PortsTableCreateCompanionBuilder,
      $$PortsTableUpdateCompanionBuilder,
      (PortRow, BaseReferences<_$UniverseDatabase, $PortsTable, PortRow>),
      PortRow,
      PrefetchHooks Function()
    >;
typedef $$PortTypesTableCreateCompanionBuilder =
    PortTypesCompanion Function({
      required String ownerKind,
      required String ownerId,
      required String path,
      required String type,
      required String subType,
      Value<int> rowid,
    });
typedef $$PortTypesTableUpdateCompanionBuilder =
    PortTypesCompanion Function({
      Value<String> ownerKind,
      Value<String> ownerId,
      Value<String> path,
      Value<String> type,
      Value<String> subType,
      Value<int> rowid,
    });

class $$PortTypesTableFilterComposer
    extends Composer<_$UniverseDatabase, $PortTypesTable> {
  $$PortTypesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ownerKind => $composableBuilder(
    column: $table.ownerKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get path => $composableBuilder(
    column: $table.path,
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
}

class $$PortTypesTableOrderingComposer
    extends Composer<_$UniverseDatabase, $PortTypesTable> {
  $$PortTypesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ownerKind => $composableBuilder(
    column: $table.ownerKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get path => $composableBuilder(
    column: $table.path,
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
}

class $$PortTypesTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $PortTypesTable> {
  $$PortTypesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ownerKind =>
      $composableBuilder(column: $table.ownerKind, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get subType =>
      $composableBuilder(column: $table.subType, builder: (column) => column);
}

class $$PortTypesTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $PortTypesTable,
          PortTypeRow,
          $$PortTypesTableFilterComposer,
          $$PortTypesTableOrderingComposer,
          $$PortTypesTableAnnotationComposer,
          $$PortTypesTableCreateCompanionBuilder,
          $$PortTypesTableUpdateCompanionBuilder,
          (
            PortTypeRow,
            BaseReferences<_$UniverseDatabase, $PortTypesTable, PortTypeRow>,
          ),
          PortTypeRow,
          PrefetchHooks Function()
        > {
  $$PortTypesTableTableManager(_$UniverseDatabase db, $PortTypesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PortTypesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PortTypesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PortTypesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ownerKind = const Value.absent(),
                Value<String> ownerId = const Value.absent(),
                Value<String> path = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> subType = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PortTypesCompanion(
                ownerKind: ownerKind,
                ownerId: ownerId,
                path: path,
                type: type,
                subType: subType,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ownerKind,
                required String ownerId,
                required String path,
                required String type,
                required String subType,
                Value<int> rowid = const Value.absent(),
              }) => PortTypesCompanion.insert(
                ownerKind: ownerKind,
                ownerId: ownerId,
                path: path,
                type: type,
                subType: subType,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PortTypesTable, PortTypeRow>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $PortTypesTable,
                    PortTypeRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PortTypesTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $PortTypesTable,
      PortTypeRow,
      $$PortTypesTableFilterComposer,
      $$PortTypesTableOrderingComposer,
      $$PortTypesTableAnnotationComposer,
      $$PortTypesTableCreateCompanionBuilder,
      $$PortTypesTableUpdateCompanionBuilder,
      (
        PortTypeRow,
        BaseReferences<_$UniverseDatabase, $PortTypesTable, PortTypeRow>,
      ),
      PortTypeRow,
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
typedef $$EntityImagesTableCreateCompanionBuilder =
    EntityImagesCompanion Function({
      required String entityKind,
      required String entityId,
      required String url,
      Value<String?> thumbnailUrl,
      Value<int?> width,
      Value<int?> height,
      required String source,
      Value<int> rowid,
    });
typedef $$EntityImagesTableUpdateCompanionBuilder =
    EntityImagesCompanion Function({
      Value<String> entityKind,
      Value<String> entityId,
      Value<String> url,
      Value<String?> thumbnailUrl,
      Value<int?> width,
      Value<int?> height,
      Value<String> source,
      Value<int> rowid,
    });

class $$EntityImagesTableFilterComposer
    extends Composer<_$UniverseDatabase, $EntityImagesTable> {
  $$EntityImagesTableFilterComposer({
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

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get thumbnailUrl => $composableBuilder(
    column: $table.thumbnailUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EntityImagesTableOrderingComposer
    extends Composer<_$UniverseDatabase, $EntityImagesTable> {
  $$EntityImagesTableOrderingComposer({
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

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get thumbnailUrl => $composableBuilder(
    column: $table.thumbnailUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EntityImagesTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $EntityImagesTable> {
  $$EntityImagesTableAnnotationComposer({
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

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get thumbnailUrl => $composableBuilder(
    column: $table.thumbnailUrl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);
}

class $$EntityImagesTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $EntityImagesTable,
          EntityImage,
          $$EntityImagesTableFilterComposer,
          $$EntityImagesTableOrderingComposer,
          $$EntityImagesTableAnnotationComposer,
          $$EntityImagesTableCreateCompanionBuilder,
          $$EntityImagesTableUpdateCompanionBuilder,
          (
            EntityImage,
            BaseReferences<_$UniverseDatabase, $EntityImagesTable, EntityImage>,
          ),
          EntityImage,
          PrefetchHooks Function()
        > {
  $$EntityImagesTableTableManager(
    _$UniverseDatabase db,
    $EntityImagesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EntityImagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EntityImagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EntityImagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> entityKind = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> url = const Value.absent(),
                Value<String?> thumbnailUrl = const Value.absent(),
                Value<int?> width = const Value.absent(),
                Value<int?> height = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EntityImagesCompanion(
                entityKind: entityKind,
                entityId: entityId,
                url: url,
                thumbnailUrl: thumbnailUrl,
                width: width,
                height: height,
                source: source,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String entityKind,
                required String entityId,
                required String url,
                Value<String?> thumbnailUrl = const Value.absent(),
                Value<int?> width = const Value.absent(),
                Value<int?> height = const Value.absent(),
                required String source,
                Value<int> rowid = const Value.absent(),
              }) => EntityImagesCompanion.insert(
                entityKind: entityKind,
                entityId: entityId,
                url: url,
                thumbnailUrl: thumbnailUrl,
                width: width,
                height: height,
                source: source,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EntityImagesTable, EntityImage>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $EntityImagesTable,
                    EntityImage
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EntityImagesTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $EntityImagesTable,
      EntityImage,
      $$EntityImagesTableFilterComposer,
      $$EntityImagesTableOrderingComposer,
      $$EntityImagesTableAnnotationComposer,
      $$EntityImagesTableCreateCompanionBuilder,
      $$EntityImagesTableUpdateCompanionBuilder,
      (
        EntityImage,
        BaseReferences<_$UniverseDatabase, $EntityImagesTable, EntityImage>,
      ),
      EntityImage,
      PrefetchHooks Function()
    >;
typedef $$BlueprintsTableCreateCompanionBuilder =
    BlueprintsCompanion Function({
      required String id,
      required String name,
      required String nameNorm,
      Value<String?> outputItemId,
      required String outputType,
      Value<String?> grade,
      Value<int?> craftSeconds,
      required bool defaultAvailable,
      Value<int> rowid,
    });
typedef $$BlueprintsTableUpdateCompanionBuilder =
    BlueprintsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> nameNorm,
      Value<String?> outputItemId,
      Value<String> outputType,
      Value<String?> grade,
      Value<int?> craftSeconds,
      Value<bool> defaultAvailable,
      Value<int> rowid,
    });

class $$BlueprintsTableFilterComposer
    extends Composer<_$UniverseDatabase, $BlueprintsTable> {
  $$BlueprintsTableFilterComposer({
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

  ColumnFilters<String> get outputItemId => $composableBuilder(
    column: $table.outputItemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get outputType => $composableBuilder(
    column: $table.outputType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get grade => $composableBuilder(
    column: $table.grade,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get craftSeconds => $composableBuilder(
    column: $table.craftSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get defaultAvailable => $composableBuilder(
    column: $table.defaultAvailable,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BlueprintsTableOrderingComposer
    extends Composer<_$UniverseDatabase, $BlueprintsTable> {
  $$BlueprintsTableOrderingComposer({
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

  ColumnOrderings<String> get outputItemId => $composableBuilder(
    column: $table.outputItemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get outputType => $composableBuilder(
    column: $table.outputType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get grade => $composableBuilder(
    column: $table.grade,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get craftSeconds => $composableBuilder(
    column: $table.craftSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get defaultAvailable => $composableBuilder(
    column: $table.defaultAvailable,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BlueprintsTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $BlueprintsTable> {
  $$BlueprintsTableAnnotationComposer({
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

  GeneratedColumn<String> get outputItemId => $composableBuilder(
    column: $table.outputItemId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get outputType => $composableBuilder(
    column: $table.outputType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get grade =>
      $composableBuilder(column: $table.grade, builder: (column) => column);

  GeneratedColumn<int> get craftSeconds => $composableBuilder(
    column: $table.craftSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get defaultAvailable => $composableBuilder(
    column: $table.defaultAvailable,
    builder: (column) => column,
  );
}

class $$BlueprintsTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $BlueprintsTable,
          BlueprintRow,
          $$BlueprintsTableFilterComposer,
          $$BlueprintsTableOrderingComposer,
          $$BlueprintsTableAnnotationComposer,
          $$BlueprintsTableCreateCompanionBuilder,
          $$BlueprintsTableUpdateCompanionBuilder,
          (
            BlueprintRow,
            BaseReferences<_$UniverseDatabase, $BlueprintsTable, BlueprintRow>,
          ),
          BlueprintRow,
          PrefetchHooks Function()
        > {
  $$BlueprintsTableTableManager(_$UniverseDatabase db, $BlueprintsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BlueprintsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BlueprintsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BlueprintsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> nameNorm = const Value.absent(),
                Value<String?> outputItemId = const Value.absent(),
                Value<String> outputType = const Value.absent(),
                Value<String?> grade = const Value.absent(),
                Value<int?> craftSeconds = const Value.absent(),
                Value<bool> defaultAvailable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BlueprintsCompanion(
                id: id,
                name: name,
                nameNorm: nameNorm,
                outputItemId: outputItemId,
                outputType: outputType,
                grade: grade,
                craftSeconds: craftSeconds,
                defaultAvailable: defaultAvailable,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String nameNorm,
                Value<String?> outputItemId = const Value.absent(),
                required String outputType,
                Value<String?> grade = const Value.absent(),
                Value<int?> craftSeconds = const Value.absent(),
                required bool defaultAvailable,
                Value<int> rowid = const Value.absent(),
              }) => BlueprintsCompanion.insert(
                id: id,
                name: name,
                nameNorm: nameNorm,
                outputItemId: outputItemId,
                outputType: outputType,
                grade: grade,
                craftSeconds: craftSeconds,
                defaultAvailable: defaultAvailable,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BlueprintsTable, BlueprintRow>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $BlueprintsTable,
                    BlueprintRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BlueprintsTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $BlueprintsTable,
      BlueprintRow,
      $$BlueprintsTableFilterComposer,
      $$BlueprintsTableOrderingComposer,
      $$BlueprintsTableAnnotationComposer,
      $$BlueprintsTableCreateCompanionBuilder,
      $$BlueprintsTableUpdateCompanionBuilder,
      (
        BlueprintRow,
        BaseReferences<_$UniverseDatabase, $BlueprintsTable, BlueprintRow>,
      ),
      BlueprintRow,
      PrefetchHooks Function()
    >;
typedef $$BlueprintIngredientsTableCreateCompanionBuilder =
    BlueprintIngredientsCompanion Function({
      required String blueprintId,
      required String name,
      required String kind,
      Value<int?> quantity,
      Value<double?> quantityScu,
      Value<int> rowid,
    });
typedef $$BlueprintIngredientsTableUpdateCompanionBuilder =
    BlueprintIngredientsCompanion Function({
      Value<String> blueprintId,
      Value<String> name,
      Value<String> kind,
      Value<int?> quantity,
      Value<double?> quantityScu,
      Value<int> rowid,
    });

class $$BlueprintIngredientsTableFilterComposer
    extends Composer<_$UniverseDatabase, $BlueprintIngredientsTable> {
  $$BlueprintIngredientsTableFilterComposer({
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

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get quantityScu => $composableBuilder(
    column: $table.quantityScu,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BlueprintIngredientsTableOrderingComposer
    extends Composer<_$UniverseDatabase, $BlueprintIngredientsTable> {
  $$BlueprintIngredientsTableOrderingComposer({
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

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get quantityScu => $composableBuilder(
    column: $table.quantityScu,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BlueprintIngredientsTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $BlueprintIngredientsTable> {
  $$BlueprintIngredientsTableAnnotationComposer({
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

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<double> get quantityScu => $composableBuilder(
    column: $table.quantityScu,
    builder: (column) => column,
  );
}

class $$BlueprintIngredientsTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $BlueprintIngredientsTable,
          BlueprintIngredientRow,
          $$BlueprintIngredientsTableFilterComposer,
          $$BlueprintIngredientsTableOrderingComposer,
          $$BlueprintIngredientsTableAnnotationComposer,
          $$BlueprintIngredientsTableCreateCompanionBuilder,
          $$BlueprintIngredientsTableUpdateCompanionBuilder,
          (
            BlueprintIngredientRow,
            BaseReferences<
              _$UniverseDatabase,
              $BlueprintIngredientsTable,
              BlueprintIngredientRow
            >,
          ),
          BlueprintIngredientRow,
          PrefetchHooks Function()
        > {
  $$BlueprintIngredientsTableTableManager(
    _$UniverseDatabase db,
    $BlueprintIngredientsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BlueprintIngredientsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BlueprintIngredientsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$BlueprintIngredientsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> blueprintId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int?> quantity = const Value.absent(),
                Value<double?> quantityScu = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BlueprintIngredientsCompanion(
                blueprintId: blueprintId,
                name: name,
                kind: kind,
                quantity: quantity,
                quantityScu: quantityScu,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String blueprintId,
                required String name,
                required String kind,
                Value<int?> quantity = const Value.absent(),
                Value<double?> quantityScu = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BlueprintIngredientsCompanion.insert(
                blueprintId: blueprintId,
                name: name,
                kind: kind,
                quantity: quantity,
                quantityScu: quantityScu,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $BlueprintIngredientsTable,
                    BlueprintIngredientRow
                  >(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $BlueprintIngredientsTable,
                    BlueprintIngredientRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BlueprintIngredientsTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $BlueprintIngredientsTable,
      BlueprintIngredientRow,
      $$BlueprintIngredientsTableFilterComposer,
      $$BlueprintIngredientsTableOrderingComposer,
      $$BlueprintIngredientsTableAnnotationComposer,
      $$BlueprintIngredientsTableCreateCompanionBuilder,
      $$BlueprintIngredientsTableUpdateCompanionBuilder,
      (
        BlueprintIngredientRow,
        BaseReferences<
          _$UniverseDatabase,
          $BlueprintIngredientsTable,
          BlueprintIngredientRow
        >,
      ),
      BlueprintIngredientRow,
      PrefetchHooks Function()
    >;
typedef $$MissionsTableCreateCompanionBuilder =
    MissionsCompanion Function({
      required String id,
      required String title,
      Value<String?> giver,
      required bool illegal,
      Value<int> rowid,
    });
typedef $$MissionsTableUpdateCompanionBuilder =
    MissionsCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<String?> giver,
      Value<bool> illegal,
      Value<int> rowid,
    });

class $$MissionsTableFilterComposer
    extends Composer<_$UniverseDatabase, $MissionsTable> {
  $$MissionsTableFilterComposer({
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

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get giver => $composableBuilder(
    column: $table.giver,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get illegal => $composableBuilder(
    column: $table.illegal,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MissionsTableOrderingComposer
    extends Composer<_$UniverseDatabase, $MissionsTable> {
  $$MissionsTableOrderingComposer({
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

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get giver => $composableBuilder(
    column: $table.giver,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get illegal => $composableBuilder(
    column: $table.illegal,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MissionsTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $MissionsTable> {
  $$MissionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get giver =>
      $composableBuilder(column: $table.giver, builder: (column) => column);

  GeneratedColumn<bool> get illegal =>
      $composableBuilder(column: $table.illegal, builder: (column) => column);
}

class $$MissionsTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $MissionsTable,
          MissionRow,
          $$MissionsTableFilterComposer,
          $$MissionsTableOrderingComposer,
          $$MissionsTableAnnotationComposer,
          $$MissionsTableCreateCompanionBuilder,
          $$MissionsTableUpdateCompanionBuilder,
          (
            MissionRow,
            BaseReferences<_$UniverseDatabase, $MissionsTable, MissionRow>,
          ),
          MissionRow,
          PrefetchHooks Function()
        > {
  $$MissionsTableTableManager(_$UniverseDatabase db, $MissionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MissionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MissionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MissionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> giver = const Value.absent(),
                Value<bool> illegal = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MissionsCompanion(
                id: id,
                title: title,
                giver: giver,
                illegal: illegal,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                Value<String?> giver = const Value.absent(),
                required bool illegal,
                Value<int> rowid = const Value.absent(),
              }) => MissionsCompanion.insert(
                id: id,
                title: title,
                giver: giver,
                illegal: illegal,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MissionsTable, MissionRow>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $MissionsTable,
                    MissionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MissionsTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $MissionsTable,
      MissionRow,
      $$MissionsTableFilterComposer,
      $$MissionsTableOrderingComposer,
      $$MissionsTableAnnotationComposer,
      $$MissionsTableCreateCompanionBuilder,
      $$MissionsTableUpdateCompanionBuilder,
      (
        MissionRow,
        BaseReferences<_$UniverseDatabase, $MissionsTable, MissionRow>,
      ),
      MissionRow,
      PrefetchHooks Function()
    >;
typedef $$BlueprintDropsTableCreateCompanionBuilder =
    BlueprintDropsCompanion Function({
      required String blueprintId,
      required String missionId,
      required String poolId,
      required double dropChance,
      required int poolSize,
      Value<int> rowid,
    });
typedef $$BlueprintDropsTableUpdateCompanionBuilder =
    BlueprintDropsCompanion Function({
      Value<String> blueprintId,
      Value<String> missionId,
      Value<String> poolId,
      Value<double> dropChance,
      Value<int> poolSize,
      Value<int> rowid,
    });

class $$BlueprintDropsTableFilterComposer
    extends Composer<_$UniverseDatabase, $BlueprintDropsTable> {
  $$BlueprintDropsTableFilterComposer({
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

  ColumnFilters<String> get missionId => $composableBuilder(
    column: $table.missionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get poolId => $composableBuilder(
    column: $table.poolId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get dropChance => $composableBuilder(
    column: $table.dropChance,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get poolSize => $composableBuilder(
    column: $table.poolSize,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BlueprintDropsTableOrderingComposer
    extends Composer<_$UniverseDatabase, $BlueprintDropsTable> {
  $$BlueprintDropsTableOrderingComposer({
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

  ColumnOrderings<String> get missionId => $composableBuilder(
    column: $table.missionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get poolId => $composableBuilder(
    column: $table.poolId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get dropChance => $composableBuilder(
    column: $table.dropChance,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get poolSize => $composableBuilder(
    column: $table.poolSize,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BlueprintDropsTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $BlueprintDropsTable> {
  $$BlueprintDropsTableAnnotationComposer({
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

  GeneratedColumn<String> get missionId =>
      $composableBuilder(column: $table.missionId, builder: (column) => column);

  GeneratedColumn<String> get poolId =>
      $composableBuilder(column: $table.poolId, builder: (column) => column);

  GeneratedColumn<double> get dropChance => $composableBuilder(
    column: $table.dropChance,
    builder: (column) => column,
  );

  GeneratedColumn<int> get poolSize =>
      $composableBuilder(column: $table.poolSize, builder: (column) => column);
}

class $$BlueprintDropsTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $BlueprintDropsTable,
          BlueprintDropRow,
          $$BlueprintDropsTableFilterComposer,
          $$BlueprintDropsTableOrderingComposer,
          $$BlueprintDropsTableAnnotationComposer,
          $$BlueprintDropsTableCreateCompanionBuilder,
          $$BlueprintDropsTableUpdateCompanionBuilder,
          (
            BlueprintDropRow,
            BaseReferences<
              _$UniverseDatabase,
              $BlueprintDropsTable,
              BlueprintDropRow
            >,
          ),
          BlueprintDropRow,
          PrefetchHooks Function()
        > {
  $$BlueprintDropsTableTableManager(
    _$UniverseDatabase db,
    $BlueprintDropsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BlueprintDropsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BlueprintDropsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BlueprintDropsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> blueprintId = const Value.absent(),
                Value<String> missionId = const Value.absent(),
                Value<String> poolId = const Value.absent(),
                Value<double> dropChance = const Value.absent(),
                Value<int> poolSize = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BlueprintDropsCompanion(
                blueprintId: blueprintId,
                missionId: missionId,
                poolId: poolId,
                dropChance: dropChance,
                poolSize: poolSize,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String blueprintId,
                required String missionId,
                required String poolId,
                required double dropChance,
                required int poolSize,
                Value<int> rowid = const Value.absent(),
              }) => BlueprintDropsCompanion.insert(
                blueprintId: blueprintId,
                missionId: missionId,
                poolId: poolId,
                dropChance: dropChance,
                poolSize: poolSize,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BlueprintDropsTable, BlueprintDropRow>(table),
                  BaseReferences<
                    _$UniverseDatabase,
                    $BlueprintDropsTable,
                    BlueprintDropRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BlueprintDropsTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $BlueprintDropsTable,
      BlueprintDropRow,
      $$BlueprintDropsTableFilterComposer,
      $$BlueprintDropsTableOrderingComposer,
      $$BlueprintDropsTableAnnotationComposer,
      $$BlueprintDropsTableCreateCompanionBuilder,
      $$BlueprintDropsTableUpdateCompanionBuilder,
      (
        BlueprintDropRow,
        BaseReferences<
          _$UniverseDatabase,
          $BlueprintDropsTable,
          BlueprintDropRow
        >,
      ),
      BlueprintDropRow,
      PrefetchHooks Function()
    >;
typedef $$MineableSitesTableCreateCompanionBuilder =
    MineableSitesCompanion Function({
      required String commodityId,
      required String locationId,
      required String method,
      Value<double?> yieldPercent,
      required String note,
      Value<int> rowid,
    });
typedef $$MineableSitesTableUpdateCompanionBuilder =
    MineableSitesCompanion Function({
      Value<String> commodityId,
      Value<String> locationId,
      Value<String> method,
      Value<double?> yieldPercent,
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

  ColumnFilters<String> get method => $composableBuilder(
    column: $table.method,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get yieldPercent => $composableBuilder(
    column: $table.yieldPercent,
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

  ColumnOrderings<String> get method => $composableBuilder(
    column: $table.method,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get yieldPercent => $composableBuilder(
    column: $table.yieldPercent,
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

  GeneratedColumn<String> get method =>
      $composableBuilder(column: $table.method, builder: (column) => column);

  GeneratedColumn<double> get yieldPercent => $composableBuilder(
    column: $table.yieldPercent,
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
                Value<String> method = const Value.absent(),
                Value<double?> yieldPercent = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MineableSitesCompanion(
                commodityId: commodityId,
                locationId: locationId,
                method: method,
                yieldPercent: yieldPercent,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String commodityId,
                required String locationId,
                required String method,
                Value<double?> yieldPercent = const Value.absent(),
                required String note,
                Value<int> rowid = const Value.absent(),
              }) => MineableSitesCompanion.insert(
                commodityId: commodityId,
                locationId: locationId,
                method: method,
                yieldPercent: yieldPercent,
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
typedef $$GameIdsTableCreateCompanionBuilder =
    GameIdsCompanion Function({
      required String entityKind,
      required String entityId,
      required String idType,
      required String value,
      Value<int> rowid,
    });
typedef $$GameIdsTableUpdateCompanionBuilder =
    GameIdsCompanion Function({
      Value<String> entityKind,
      Value<String> entityId,
      Value<String> idType,
      Value<String> value,
      Value<int> rowid,
    });

class $$GameIdsTableFilterComposer
    extends Composer<_$UniverseDatabase, $GameIdsTable> {
  $$GameIdsTableFilterComposer({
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

  ColumnFilters<String> get idType => $composableBuilder(
    column: $table.idType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$GameIdsTableOrderingComposer
    extends Composer<_$UniverseDatabase, $GameIdsTable> {
  $$GameIdsTableOrderingComposer({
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

  ColumnOrderings<String> get idType => $composableBuilder(
    column: $table.idType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$GameIdsTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $GameIdsTable> {
  $$GameIdsTableAnnotationComposer({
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

  GeneratedColumn<String> get idType =>
      $composableBuilder(column: $table.idType, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$GameIdsTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $GameIdsTable,
          GameIdRow,
          $$GameIdsTableFilterComposer,
          $$GameIdsTableOrderingComposer,
          $$GameIdsTableAnnotationComposer,
          $$GameIdsTableCreateCompanionBuilder,
          $$GameIdsTableUpdateCompanionBuilder,
          (
            GameIdRow,
            BaseReferences<_$UniverseDatabase, $GameIdsTable, GameIdRow>,
          ),
          GameIdRow,
          PrefetchHooks Function()
        > {
  $$GameIdsTableTableManager(_$UniverseDatabase db, $GameIdsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GameIdsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GameIdsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GameIdsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> entityKind = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> idType = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GameIdsCompanion(
                entityKind: entityKind,
                entityId: entityId,
                idType: idType,
                value: value,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String entityKind,
                required String entityId,
                required String idType,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => GameIdsCompanion.insert(
                entityKind: entityKind,
                entityId: entityId,
                idType: idType,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GameIdsTable, GameIdRow>(table),
                  BaseReferences<_$UniverseDatabase, $GameIdsTable, GameIdRow>(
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

typedef $$GameIdsTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $GameIdsTable,
      GameIdRow,
      $$GameIdsTableFilterComposer,
      $$GameIdsTableOrderingComposer,
      $$GameIdsTableAnnotationComposer,
      $$GameIdsTableCreateCompanionBuilder,
      $$GameIdsTableUpdateCompanionBuilder,
      (GameIdRow, BaseReferences<_$UniverseDatabase, $GameIdsTable, GameIdRow>),
      GameIdRow,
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
  $$PortsTableTableManager get ports =>
      $$PortsTableTableManager(_db, _db.ports);
  $$PortTypesTableTableManager get portTypes =>
      $$PortTypesTableTableManager(_db, _db.portTypes);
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
  $$EntityImagesTableTableManager get entityImages =>
      $$EntityImagesTableTableManager(_db, _db.entityImages);
  $$BlueprintsTableTableManager get blueprints =>
      $$BlueprintsTableTableManager(_db, _db.blueprints);
  $$BlueprintIngredientsTableTableManager get blueprintIngredients =>
      $$BlueprintIngredientsTableTableManager(_db, _db.blueprintIngredients);
  $$MissionsTableTableManager get missions =>
      $$MissionsTableTableManager(_db, _db.missions);
  $$BlueprintDropsTableTableManager get blueprintDrops =>
      $$BlueprintDropsTableTableManager(_db, _db.blueprintDrops);
  $$MineableSitesTableTableManager get mineableSites =>
      $$MineableSitesTableTableManager(_db, _db.mineableSites);
  $$LoreChunksTableTableManager get loreChunks =>
      $$LoreChunksTableTableManager(_db, _db.loreChunks);
  $$CorpusMetaTableTableTableManager get corpusMetaTable =>
      $$CorpusMetaTableTableTableManager(_db, _db.corpusMetaTable);
  $$GameIdsTableTableManager get gameIds =>
      $$GameIdsTableTableManager(_db, _db.gameIds);
}
