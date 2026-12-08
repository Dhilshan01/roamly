// GET /api/sync/changes?since=<serverTime>
//
// Returns every record (including soft-deleted ones) changed since the last
// pull, grouped by resource, and the server's current time, which the app
// stores and sends as `since` next time.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../sync/outbox.dart';
import 'api_client.dart';

class SyncChanges {
  const SyncChanges({required this.serverTime, required this.records});

  /// The server clock when the changes were read (ISO-8601 text).
  final String serverTime;

  /// Changed records for each entity, as raw JSON rows.
  final Map<EntityType, List<Map<String, dynamic>>> records;
}

class SyncApi {
  SyncApi(this._client);
  final ApiClient _client;

  /// [since] is null on the first sync (the server then sends everything).
  Future<SyncChanges> changes({String? since}) async {
    final data = Map<String, dynamic>.from(
      await _client.get(
        '/sync/changes',
        query: since == null ? null : {'since': since},
      ) as Map,
    );
    final changes = Map<String, dynamic>.from(data['changes'] as Map);
    return SyncChanges(
      serverTime: data['serverTime'].toString(),
      records: {
        for (final entity in EntityType.values)
          entity: [
            for (final row in (changes[entity.apiName] as List? ?? const []))
              Map<String, dynamic>.from(row as Map),
          ],
      },
    );
  }
}

final syncApiProvider = Provider<SyncApi>(
  (ref) => SyncApi(ref.watch(apiClientProvider)),
);
