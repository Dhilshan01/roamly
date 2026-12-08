// HTTP calls for ONE syncable resource (trips, stops, expenses, journal or
// packing). The backend serves all five through the same generic router, so
// one small class covers them; there is one instance per resource
// (see resourceApiProvider).
//
//   create  POST   /trips                     (trips)
//           POST   /trips/:tripId/<resource>  (children)
//   update  PUT    /<resource>/:id            body: fields + version
//   patch   PATCH  /<resource>/:id            body: some fields + version
//   delete  DELETE /<resource>/:id?version=
//
// Every method returns the server's copy of the record (a JSON map).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../sync/outbox.dart';
import 'api_client.dart';

class ResourceApi {
  ResourceApi(this._client, this.entity);

  final ApiClient _client;
  final EntityType entity;

  String get _base => '/${entity.apiName}';

  /// POST with OUR id, so a retried create is idempotent on the server.
  Future<Map<String, dynamic>> create({
    required String id,
    String? tripId,
    required Map<String, dynamic> fields,
  }) async {
    final path = entity == EntityType.trip
        ? '/trips'
        : '/trips/$tripId/${entity.apiName}';
    return _asMap(await _client.post(path, {...fields, 'id': id}));
  }

  Future<Map<String, dynamic>> update(
    String id,
    Map<String, dynamic> fields, {
    required int version,
  }) async =>
      _asMap(await _client.put('$_base/$id', {...fields, 'version': version}));

  Future<Map<String, dynamic>> patch(
    String id,
    Map<String, dynamic> fields, {
    required int version,
  }) async => _asMap(
    await _client.patch('$_base/$id', {...fields, 'version': version}),
  );

  Future<Map<String, dynamic>> delete(String id, {int? version}) async =>
      _asMap(
        await _client.delete(
          '$_base/$id',
          query: version == null ? null : {'version': version},
        ),
      );

  /// GET one record (used to refresh a record after a discarded change).
  Future<Map<String, dynamic>> get(String id) async =>
      _asMap(await _client.get('$_base/$id'));

  Map<String, dynamic> _asMap(dynamic data) =>
      Map<String, dynamic>.from(data as Map);
}

/// resourceApiProvider(EntityType.trip) -> the ResourceApi for trips, etc.
final resourceApiProvider = Provider.family<ResourceApi, EntityType>(
  (ref, entity) => ResourceApi(ref.watch(apiClientProvider), entity),
);
