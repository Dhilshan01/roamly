// One packing-list item, e.g. "Passport" (documents), packed or not.
// See trip.dart for the meaning of the sync fields.

import 'json_read.dart';
import 'record_sync_status.dart';

/// The same categories as the backend's PACKING_CATEGORIES.
enum PackingCategory {
  clothes('Clothes'),
  toiletries('Toiletries'),
  electronics('Electronics'),
  documents('Documents'),
  health('Health'),
  other('Other');

  const PackingCategory(this.label);
  final String label;
}

class PackingItem {
  const PackingItem({
    required this.id,
    required this.tripId,
    required this.name,
    required this.category,
    required this.isPacked,
    required this.version,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.syncStatus,
  });

  final String id;
  final String tripId;
  final String name;
  final PackingCategory category;
  final bool isPacked;
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final RecordSyncStatus syncStatus;

  factory PackingItem.fromJson(Map<String, dynamic> json) => PackingItem(
    id: json['id'] as String,
    tripId: json['trip_id'] as String,
    name: json['name'] as String,
    category: readEnum(
      PackingCategory.values,
      json['category'],
      PackingCategory.other,
    ),
    isPacked: json['is_packed'] as bool? ?? false,
    version: json['version'] as int? ?? 1,
    createdAt: readTimestamp(json['created_at']),
    updatedAt: readTimestamp(json['updated_at']),
    deletedAt: readNullableTimestamp(json['deleted_at']),
    syncStatus: RecordSyncStatus.synced,
  );

  /// Writable fields for POST /trips/:tripId/packing and PUT /packing/:id.
  Map<String, dynamic> toJson() => {
    'name': name,
    'category': category.name,
    'is_packed': isPacked,
  };

  PackingItem copyWith({
    String? name,
    PackingCategory? category,
    bool? isPacked,
    int? version,
    DateTime? updatedAt,
    DateTime? Function()? deletedAt,
    RecordSyncStatus? syncStatus,
  }) => PackingItem(
    id: id,
    tripId: tripId,
    name: name ?? this.name,
    category: category ?? this.category,
    isPacked: isPacked ?? this.isPacked,
    version: version ?? this.version,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    syncStatus: syncStatus ?? this.syncStatus,
  );
}
