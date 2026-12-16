import 'package:uuid/uuid.dart';

import '../local/app_database.dart';
import '../sync/outbox.dart';

abstract class LocalFirstRepository {
  LocalFirstRepository(this.db, {required this.onLocalChange});

  final AppDatabase db;
  final void Function() onLocalChange;

  static const _uuid = Uuid();
  String newId() => _uuid.v4();


  DateTime now() => DateTime.now().toUtc();

  Future<void> saveAndQueue({
    required Future<void> Function() writeLocal,
    required EntityType entity,
    required String recordId,
    String? parentId,
    required OutboxOperation operation,
    Map<String, dynamic> payload = const {},
    int? baseVersion,
    Future<void> Function()? onCancelledOut,
  }) async {
    await db.transaction(() async {
      await writeLocal();
      final stillQueued = await db.outboxDao.enqueue(
        entity: entity,
        recordId: recordId,
        parentId: parentId,
        operation: operation,
        payload: payload,
        baseVersion: baseVersion,
      );
      if (!stillQueued && onCancelledOut != null) await onCancelledOut();
    });
    onLocalChange();
  }
}
