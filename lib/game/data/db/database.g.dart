// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $ShipItemsTable extends ShipItems
    with TableInfo<$ShipItemsTable, ShipItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShipItemsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _itemTypeMeta = const VerificationMeta(
    'itemType',
  );
  @override
  late final GeneratedColumn<String> itemType = GeneratedColumn<String>(
    'item_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _dpsMeta = const VerificationMeta('dps');
  @override
  late final GeneratedColumn<double> dps = GeneratedColumn<double>(
    'dps',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, itemType, size, dps];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ship_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<ShipItem> instance, {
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
    if (data.containsKey('item_type')) {
      context.handle(
        _itemTypeMeta,
        itemType.isAcceptableOrUnknown(data['item_type']!, _itemTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_itemTypeMeta);
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    }
    if (data.containsKey('dps')) {
      context.handle(
        _dpsMeta,
        dps.isAcceptableOrUnknown(data['dps']!, _dpsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ShipItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShipItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      itemType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_type'],
      )!,
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      )!,
      dps: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}dps'],
      ),
    );
  }

  @override
  $ShipItemsTable createAlias(String alias) {
    return $ShipItemsTable(attachedDatabase, alias);
  }
}

class ShipItem extends DataClass implements Insertable<ShipItem> {
  final String id;
  final String name;

  /// Free text: `PowerPlant`, `Shield`, `WeaponGun`, `QuantumDrive`, …
  final String itemType;
  final int size;

  /// Damage per second for weapons; null otherwise.
  final double? dps;
  const ShipItem({
    required this.id,
    required this.name,
    required this.itemType,
    required this.size,
    this.dps,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['item_type'] = Variable<String>(itemType);
    map['size'] = Variable<int>(size);
    if (!nullToAbsent || dps != null) {
      map['dps'] = Variable<double>(dps);
    }
    return map;
  }

  ShipItemsCompanion toCompanion(bool nullToAbsent) {
    return ShipItemsCompanion(
      id: Value(id),
      name: Value(name),
      itemType: Value(itemType),
      size: Value(size),
      dps: dps == null && nullToAbsent ? const Value.absent() : Value(dps),
    );
  }

  factory ShipItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShipItem(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      itemType: serializer.fromJson<String>(json['itemType']),
      size: serializer.fromJson<int>(json['size']),
      dps: serializer.fromJson<double?>(json['dps']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'itemType': serializer.toJson<String>(itemType),
      'size': serializer.toJson<int>(size),
      'dps': serializer.toJson<double?>(dps),
    };
  }

  ShipItem copyWith({
    String? id,
    String? name,
    String? itemType,
    int? size,
    Value<double?> dps = const Value.absent(),
  }) => ShipItem(
    id: id ?? this.id,
    name: name ?? this.name,
    itemType: itemType ?? this.itemType,
    size: size ?? this.size,
    dps: dps.present ? dps.value : this.dps,
  );
  ShipItem copyWithCompanion(ShipItemsCompanion data) {
    return ShipItem(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      itemType: data.itemType.present ? data.itemType.value : this.itemType,
      size: data.size.present ? data.size.value : this.size,
      dps: data.dps.present ? data.dps.value : this.dps,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShipItem(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('itemType: $itemType, ')
          ..write('size: $size, ')
          ..write('dps: $dps')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, itemType, size, dps);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShipItem &&
          other.id == this.id &&
          other.name == this.name &&
          other.itemType == this.itemType &&
          other.size == this.size &&
          other.dps == this.dps);
}

class ShipItemsCompanion extends UpdateCompanion<ShipItem> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> itemType;
  final Value<int> size;
  final Value<double?> dps;
  final Value<int> rowid;
  const ShipItemsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.itemType = const Value.absent(),
    this.size = const Value.absent(),
    this.dps = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ShipItemsCompanion.insert({
    required String id,
    required String name,
    required String itemType,
    this.size = const Value.absent(),
    this.dps = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       itemType = Value(itemType);
  static Insertable<ShipItem> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? itemType,
    Expression<int>? size,
    Expression<double>? dps,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (itemType != null) 'item_type': itemType,
      if (size != null) 'size': size,
      if (dps != null) 'dps': dps,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ShipItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? itemType,
    Value<int>? size,
    Value<double?>? dps,
    Value<int>? rowid,
  }) {
    return ShipItemsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      itemType: itemType ?? this.itemType,
      size: size ?? this.size,
      dps: dps ?? this.dps,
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
    if (itemType.present) {
      map['item_type'] = Variable<String>(itemType.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (dps.present) {
      map['dps'] = Variable<double>(dps.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShipItemsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('itemType: $itemType, ')
          ..write('size: $size, ')
          ..write('dps: $dps, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$UniverseDatabase extends GeneratedDatabase {
  _$UniverseDatabase(QueryExecutor e) : super(e);
  $UniverseDatabaseManager get managers => $UniverseDatabaseManager(this);
  late final $ShipItemsTable shipItems = $ShipItemsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [shipItems];
}

typedef $$ShipItemsTableCreateCompanionBuilder =
    ShipItemsCompanion Function({
      required String id,
      required String name,
      required String itemType,
      Value<int> size,
      Value<double?> dps,
      Value<int> rowid,
    });
typedef $$ShipItemsTableUpdateCompanionBuilder =
    ShipItemsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> itemType,
      Value<int> size,
      Value<double?> dps,
      Value<int> rowid,
    });

class $$ShipItemsTableFilterComposer
    extends Composer<_$UniverseDatabase, $ShipItemsTable> {
  $$ShipItemsTableFilterComposer({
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

  ColumnFilters<String> get itemType => $composableBuilder(
    column: $table.itemType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get dps => $composableBuilder(
    column: $table.dps,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ShipItemsTableOrderingComposer
    extends Composer<_$UniverseDatabase, $ShipItemsTable> {
  $$ShipItemsTableOrderingComposer({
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

  ColumnOrderings<String> get itemType => $composableBuilder(
    column: $table.itemType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get dps => $composableBuilder(
    column: $table.dps,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ShipItemsTableAnnotationComposer
    extends Composer<_$UniverseDatabase, $ShipItemsTable> {
  $$ShipItemsTableAnnotationComposer({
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

  GeneratedColumn<String> get itemType =>
      $composableBuilder(column: $table.itemType, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<double> get dps =>
      $composableBuilder(column: $table.dps, builder: (column) => column);
}

class $$ShipItemsTableTableManager
    extends
        RootTableManager<
          _$UniverseDatabase,
          $ShipItemsTable,
          ShipItem,
          $$ShipItemsTableFilterComposer,
          $$ShipItemsTableOrderingComposer,
          $$ShipItemsTableAnnotationComposer,
          $$ShipItemsTableCreateCompanionBuilder,
          $$ShipItemsTableUpdateCompanionBuilder,
          (
            ShipItem,
            BaseReferences<_$UniverseDatabase, $ShipItemsTable, ShipItem>,
          ),
          ShipItem,
          PrefetchHooks Function()
        > {
  $$ShipItemsTableTableManager(_$UniverseDatabase db, $ShipItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShipItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShipItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShipItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> itemType = const Value.absent(),
                Value<int> size = const Value.absent(),
                Value<double?> dps = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ShipItemsCompanion(
                id: id,
                name: name,
                itemType: itemType,
                size: size,
                dps: dps,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String itemType,
                Value<int> size = const Value.absent(),
                Value<double?> dps = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ShipItemsCompanion.insert(
                id: id,
                name: name,
                itemType: itemType,
                size: size,
                dps: dps,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ShipItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$UniverseDatabase,
      $ShipItemsTable,
      ShipItem,
      $$ShipItemsTableFilterComposer,
      $$ShipItemsTableOrderingComposer,
      $$ShipItemsTableAnnotationComposer,
      $$ShipItemsTableCreateCompanionBuilder,
      $$ShipItemsTableUpdateCompanionBuilder,
      (ShipItem, BaseReferences<_$UniverseDatabase, $ShipItemsTable, ShipItem>),
      ShipItem,
      PrefetchHooks Function()
    >;

class $UniverseDatabaseManager {
  final _$UniverseDatabase _db;
  $UniverseDatabaseManager(this._db);
  $$ShipItemsTableTableManager get shipItems =>
      $$ShipItemsTableTableManager(_db, _db.shipItems);
}
