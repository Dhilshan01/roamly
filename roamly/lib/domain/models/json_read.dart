// Helpers for reading values from the backend's JSON safely.
// PostgreSQL NUMERIC arrives as a JSON number that may be an int (1500) or a
// double (1500.5), and timestamps arrive as ISO-8601 strings.

double readDouble(Object? value) => (value as num? ?? 0).toDouble();

double? readNullableDouble(Object? value) => (value as num?)?.toDouble();

DateTime readTimestamp(Object? value) =>
    value == null ? DateTime.now().toUtc() : DateTime.parse(value as String);

DateTime? readNullableTimestamp(Object? value) =>
    value == null ? null : DateTime.parse(value as String);

/// Returns the enum value whose name matches [value], or [fallback].
T readEnum<T extends Enum>(List<T> values, Object? value, T fallback) =>
    values.asNameMap()[value] ?? fallback;
