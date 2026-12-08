// One expense, e.g. 2,500 LKR for a tuk-tuk on 25 Dec.
// See trip.dart for the meaning of the sync fields and of copyWith.

import '../../core/utils/dates.dart';
import 'json_read.dart';
import 'record_sync_status.dart';

/// The same categories as the backend's EXPENSE_CATEGORIES.
enum ExpenseCategory {
  food('Food'),
  transport('Transport'),
  accommodation('Accommodation'),
  activities('Activities'),
  shopping('Shopping'),
  other('Other');

  const ExpenseCategory(this.label);
  final String label;
}

class Expense {
  const Expense({
    required this.id,
    required this.tripId,
    this.stopId,
    required this.amount,
    required this.currency,
    required this.category,
    required this.paidOn,
    this.note,
    required this.version,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.syncStatus,
  });

  final String id;
  final String tripId;
  final String? stopId; // optional link to an itinerary stop
  final double amount; // always > 0
  final String currency;
  final ExpenseCategory category;
  final DateTime paidOn; // date only
  final String? note;
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final RecordSyncStatus syncStatus;

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
    id: json['id'] as String,
    tripId: json['trip_id'] as String,
    stopId: json['stop_id'] as String?,
    amount: readDouble(json['amount']),
    currency: (json['currency'] as String? ?? 'LKR').trim(),
    category: readEnum(
      ExpenseCategory.values,
      json['category'],
      ExpenseCategory.other,
    ),
    paidOn: Dates.parseIsoDate(json['paid_on'] as String),
    note: json['note'] as String?,
    version: json['version'] as int? ?? 1,
    createdAt: readTimestamp(json['created_at']),
    updatedAt: readTimestamp(json['updated_at']),
    deletedAt: readNullableTimestamp(json['deleted_at']),
    syncStatus: RecordSyncStatus.synced,
  );

  /// Writable fields for POST /trips/:tripId/expenses and PUT /expenses/:id.
  Map<String, dynamic> toJson() => {
    'stop_id': stopId,
    'amount': amount,
    'currency': currency,
    'category': category.name,
    'paid_on': Dates.toIsoDate(paidOn),
    'note': note,
  };

  Expense copyWith({
    String? Function()? stopId,
    double? amount,
    String? currency,
    ExpenseCategory? category,
    DateTime? paidOn,
    String? Function()? note,
    int? version,
    DateTime? updatedAt,
    DateTime? Function()? deletedAt,
    RecordSyncStatus? syncStatus,
  }) => Expense(
    id: id,
    tripId: tripId,
    stopId: stopId != null ? stopId() : this.stopId,
    amount: amount ?? this.amount,
    currency: currency ?? this.currency,
    category: category ?? this.category,
    paidOn: paidOn ?? this.paidOn,
    note: note != null ? note() : this.note,
    version: version ?? this.version,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    syncStatus: syncStatus ?? this.syncStatus,
  );
}
