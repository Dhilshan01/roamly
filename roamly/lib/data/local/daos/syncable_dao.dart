import '../../../domain/models/record_sync_status.dart';

abstract interface class SyncableDao {


  Future<void> saveFromServer(
    Map<String, dynamic> json, {
    RecordSyncStatus status = RecordSyncStatus.synced,
  });
  Future<void> deleteForever(String id);

  Future<void> setVersion(String id, int version);
  Future<void> setSyncStatus(String id, RecordSyncStatus status);


  Future<String?> displayName(String id);
}
