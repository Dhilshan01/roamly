// Small key/value settings and the conflict notices shown to the user.

import 'package:drift/drift.dart';

import '../../sync/outbox.dart';
import '../app_database.dart';
import '../tables.dart';

part 'meta_dao.g.dart';

/// Keys used in the meta table.
class MetaKeys {
  MetaKeys._();

  /// The server's clock at the last successful pull (sent as ?since=).
  static const lastServerTime = 'last_server_time';

  /// When this phone last finished a sync (shown on the Profile screen).
  static const lastSyncedAt = 'last_synced_at';
}

@DriftAccessor(tables: [Meta, ConflictNotices])
class MetaDao extends DatabaseAccessor<AppDatabase> with _$MetaDaoMixin {
  MetaDao(super.attachedDatabase);

  Future<String?> getValue(String key) async =>
      (await (select(meta)..where((m) => m.key.equals(key))).getSingleOrNull())
          ?.value;

  Future<void> setValue(String key, String value) => into(
    meta,
  ).insertOnConflictUpdate(MetaCompanion.insert(key: key, value: value));

  Future<void> removeValue(String key) =>
      (delete(meta)..where((m) => m.key.equals(key))).go();

  // ---- Conflict notices ----

  Future<void> addNotice({
    required EntityType entity,
    required String recordId,
    required String title,
    required String message,
  }) => into(conflictNotices).insert(
    ConflictNoticesCompanion.insert(
      entity: entity,
      recordId: recordId,
      title: title,
      message: message,
      createdAt: DateTime.now().toUtc(),
    ),
  );

  /// Newest first.
  Stream<List<ConflictNotice>> watchNotices() =>
      (select(conflictNotices)
            ..orderBy([(n) => OrderingTerm.desc(n.createdAt)]))
          .watch();

  Future<void> clearNotices() => delete(conflictNotices).go();
}
