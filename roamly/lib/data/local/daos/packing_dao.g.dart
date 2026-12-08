// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'packing_dao.dart';

// ignore_for_file: type=lint
mixin _$PackingDaoMixin on DatabaseAccessor<AppDatabase> {
  $PackingItemsTable get packingItems => attachedDatabase.packingItems;
  PackingDaoManager get managers => PackingDaoManager(this);
}

class PackingDaoManager {
  final _$PackingDaoMixin _db;
  PackingDaoManager(this._db);
  $$PackingItemsTableTableManager get packingItems =>
      $$PackingItemsTableTableManager(_db.attachedDatabase, _db.packingItems);
}
