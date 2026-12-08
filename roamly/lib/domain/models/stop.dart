// One itinerary stop, e.g. "Temple of the Tooth", day 2 at 09:30.
// See trip.dart for the meaning of the sync fields and of copyWith.

import 'json_read.dart';
import 'record_sync_status.dart';

class Stop {
  const Stop({
    required this.id,
    required this.tripId,
    required this.dayNo,
    required this.title,
    this.location,
    this.lat,
    this.lng,
    this.startTime,
    this.notes,
    required this.orderIndex,
    required this.version,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.syncStatus,
  });

  final String id;
  final String tripId;
  final int dayNo; // 1 = first day of the trip
  final String title;
  final String? location;
  final double? lat;
  final double? lng;
  final String? startTime; // "HH:mm", kept as text like the backend
  final String? notes;
  final int orderIndex;
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final RecordSyncStatus syncStatus;

  factory Stop.fromJson(Map<String, dynamic> json) => Stop(
    id: json['id'] as String,
    tripId: json['trip_id'] as String,
    dayNo: json['day_no'] as int,
    title: json['title'] as String,
    location: json['location'] as String?,
    lat: readNullableDouble(json['lat']),
    lng: readNullableDouble(json['lng']),
    startTime: json['start_time'] as String?,
    notes: json['notes'] as String?,
    orderIndex: json['order_index'] as int? ?? 0,
    version: json['version'] as int? ?? 1,
    createdAt: readTimestamp(json['created_at']),
    updatedAt: readTimestamp(json['updated_at']),
    deletedAt: readNullableTimestamp(json['deleted_at']),
    syncStatus: RecordSyncStatus.synced,
  );

  /// Writable fields for POST /trips/:tripId/stops and PUT /stops/:id.
  Map<String, dynamic> toJson() => {
    'day_no': dayNo,
    'title': title,
    'location': location,
    'lat': lat,
    'lng': lng,
    'start_time': startTime,
    'notes': notes,
    'order_index': orderIndex,
  };

  Stop copyWith({
    int? dayNo,
    String? title,
    String? Function()? location,
    String? Function()? startTime,
    String? Function()? notes,
    int? orderIndex,
    int? version,
    DateTime? updatedAt,
    DateTime? Function()? deletedAt,
    RecordSyncStatus? syncStatus,
  }) => Stop(
    id: id,
    tripId: tripId,
    dayNo: dayNo ?? this.dayNo,
    title: title ?? this.title,
    location: location != null ? location() : this.location,
    lat: lat,
    lng: lng,
    startTime: startTime != null ? startTime() : this.startTime,
    notes: notes != null ? notes() : this.notes,
    orderIndex: orderIndex ?? this.orderIndex,
    version: version ?? this.version,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    syncStatus: syncStatus ?? this.syncStatus,
  );
}
