// A travel journal entry: some text, an optional mood and an optional stop.
// See trip.dart for the meaning of the sync fields and of copyWith.
//
// Note: the text is called `body` in Dart because drift tables already have a
// method called text(); it is still sent to the API as "text".

import 'json_read.dart';
import 'record_sync_status.dart';

/// The same moods as the backend's MOODS.
enum Mood {
  amazing('Amazing', '🤩'),
  good('Good', '🙂'),
  okay('Okay', '😐'),
  tired('Tired', '😴'),
  bad('Bad', '😞');

  const Mood(this.label, this.emoji);
  final String label;
  final String emoji;
}

class JournalEntry {
  const JournalEntry({
    required this.id,
    required this.tripId,
    this.stopId,
    required this.body,
    this.mood,
    this.photoUrl,
    this.lat,
    this.lng,
    required this.entryDate,
    required this.version,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.syncStatus,
  });

  final String id;
  final String tripId;
  final String? stopId;
  final String body;
  final Mood? mood;
  final String?
  photoUrl; // not used by the app (no photo upload), kept for sync
  final double? lat;
  final double? lng;
  final DateTime entryDate; // a moment in time (stored in UTC)
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final RecordSyncStatus syncStatus;

  factory JournalEntry.fromJson(Map<String, dynamic> json) => JournalEntry(
    id: json['id'] as String,
    tripId: json['trip_id'] as String,
    stopId: json['stop_id'] as String?,
    body: json['text'] as String,
    mood: json['mood'] == null
        ? null
        : readEnum(Mood.values, json['mood'], Mood.okay),
    photoUrl: json['photo_url'] as String?,
    lat: readNullableDouble(json['lat']),
    lng: readNullableDouble(json['lng']),
    entryDate: readTimestamp(json['entry_date']),
    version: json['version'] as int? ?? 1,
    createdAt: readTimestamp(json['created_at']),
    updatedAt: readTimestamp(json['updated_at']),
    deletedAt: readNullableTimestamp(json['deleted_at']),
    syncStatus: RecordSyncStatus.synced,
  );

  /// Writable fields for POST /trips/:tripId/journal and PUT /journal/:id.
  /// entry_date must be ISO-8601 with an offset, so it is always sent in UTC.
  Map<String, dynamic> toJson() => {
    'stop_id': stopId,
    'text': body,
    'mood': mood?.name,
    'photo_url': photoUrl,
    'lat': lat,
    'lng': lng,
    'entry_date': entryDate.toUtc().toIso8601String(),
  };

  JournalEntry copyWith({
    String? Function()? stopId,
    String? body,
    Mood? Function()? mood,
    DateTime? entryDate,
    int? version,
    DateTime? updatedAt,
    DateTime? Function()? deletedAt,
    RecordSyncStatus? syncStatus,
  }) => JournalEntry(
    id: id,
    tripId: tripId,
    stopId: stopId != null ? stopId() : this.stopId,
    body: body ?? this.body,
    mood: mood != null ? mood() : this.mood,
    photoUrl: photoUrl,
    lat: lat,
    lng: lng,
    entryDate: entryDate ?? this.entryDate,
    version: version ?? this.version,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    syncStatus: syncStatus ?? this.syncStatus,
  );
}
