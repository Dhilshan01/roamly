// A trip, e.g. "Christmas in Kandy", 24–28 Dec, budget 60,000 LKR.
//
// Every syncable model has the same "sync" fields as its server table:
//   version     – incremented by the server on every change (optimistic locking)
//   createdAt / updatedAt / deletedAt (soft delete)
//   syncStatus  – LOCAL only: synced / pending / conflict
//
// The class is immutable. copyWith() returns a changed copy; for nullable
// fields pass a function, e.g. copyWith(coverImage: () => null), so that
// "set to null" and "leave unchanged" can be told apart.

import '../../core/utils/dates.dart';
import 'json_read.dart';
import 'record_sync_status.dart';

/// Where a trip is in time, relative to today (used by the list filters).
enum TripPhase { upcoming, ongoing, past }

class Trip {
  const Trip({
    required this.id,
    required this.title,
    required this.destination,
    required this.startDate,
    required this.endDate,
    required this.budget,
    required this.currency,
    this.coverImage,
    required this.version,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.syncStatus,
  });

  final String id;
  final String title;
  final String destination;
  final DateTime startDate; // date only
  final DateTime endDate; // date only, never before startDate
  final double budget;
  final String currency; // 3-letter code, e.g. LKR
  final String? coverImage;
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final RecordSyncStatus syncStatus;

  /// Number of days, counting both the first and last day (24–28 Dec = 5).
  int get durationDays => Dates.daysBetween(startDate, endDate) + 1;

  TripPhase phaseOn(DateTime today) {
    final day = Dates.dateOnly(today);
    if (day.isBefore(startDate)) return TripPhase.upcoming;
    if (day.isAfter(endDate)) return TripPhase.past;
    return TripPhase.ongoing;
  }

  /// Builds a Trip from a backend row (snake_case keys).
  factory Trip.fromJson(Map<String, dynamic> json) => Trip(
    id: json['id'] as String,
    title: json['title'] as String,
    destination: json['destination'] as String,
    startDate: Dates.parseIsoDate(json['start_date'] as String),
    endDate: Dates.parseIsoDate(json['end_date'] as String),
    budget: readDouble(json['budget']),
    currency: (json['currency'] as String? ?? 'LKR').trim(),
    coverImage: json['cover_image'] as String?,
    version: json['version'] as int? ?? 1,
    createdAt: readTimestamp(json['created_at']),
    updatedAt: readTimestamp(json['updated_at']),
    deletedAt: readNullableTimestamp(json['deleted_at']),
    syncStatus: RecordSyncStatus.synced,
  );

  /// The WRITABLE fields in the API's format: the body of POST/PUT /trips.
  /// (id and version are added by the sync engine when needed.)
  Map<String, dynamic> toJson() => {
    'title': title,
    'destination': destination,
    'start_date': Dates.toIsoDate(startDate),
    'end_date': Dates.toIsoDate(endDate),
    'budget': budget,
    'currency': currency,
    'cover_image': coverImage,
  };

  Trip copyWith({
    String? title,
    String? destination,
    DateTime? startDate,
    DateTime? endDate,
    double? budget,
    String? currency,
    String? Function()? coverImage,
    int? version,
    DateTime? updatedAt,
    DateTime? Function()? deletedAt,
    RecordSyncStatus? syncStatus,
  }) => Trip(
    id: id,
    title: title ?? this.title,
    destination: destination ?? this.destination,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
    budget: budget ?? this.budget,
    currency: currency ?? this.currency,
    coverImage: coverImage != null ? coverImage() : this.coverImage,
    version: version ?? this.version,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    syncStatus: syncStatus ?? this.syncStatus,
  );
}
