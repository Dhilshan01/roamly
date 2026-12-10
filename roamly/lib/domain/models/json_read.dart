double readDouble(Object? value) => (value as num? ?? 0).toDouble();

double? readNullableDouble(Object? value) => (value as num?)?.toDouble();

DateTime readTimestamp(Object? value) =>
    value == null ? DateTime.now().toUtc() : DateTime.parse(value as String);

DateTime? readNullableTimestamp(Object? value) =>
    value == null ? null : DateTime.parse(value as String);

/// Returns the enum value whose name matches [value], or [fallback].
T readEnum<T extends Enum>(List<T> values, Object? value, T fallback) =>
    values.asNameMap()[value] ?? fallback;
