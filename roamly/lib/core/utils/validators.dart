// Reusable form validators, used by every form in the app.
//
// Each validator returns `null` when the value is valid, or an error message
// to show under the field. That is exactly the shape TextFormField's
// `validator:` parameter expects.
//
// The rules MIRROR the backend's zod schemas (backend/src/modules/**/schemas),
// so the user sees the problem before the request is even sent.

typedef Validator = String? Function(String? value);

class Validators {
  Validators._();

  /// Fails when the value is empty or only spaces.
  static Validator required([String message = 'This field is required']) {
    return (value) => (value == null || value.trim().isEmpty) ? message : null;
  }

  /// Fails when the trimmed value is shorter than [min] characters.
  static Validator minLength(int min, [String? message]) {
    return (value) => (value ?? '').trim().length < min
        ? (message ?? 'Must be at least $min characters')
        : null;
  }

  /// Fails when the trimmed value is longer than [max] characters.
  static Validator maxLength(int max, [String? message]) {
    return (value) => (value ?? '').trim().length > max
        ? (message ?? 'Must be at most $max characters')
        : null;
  }

  // Close to the regular expression zod uses for z.string().email().
  static final RegExp _emailRegex = RegExp(
    r"^(?!\.)(?!.*\.\.)[A-Za-z0-9_'+\-\.]*[A-Za-z0-9_+\-]@([A-Za-z0-9][A-Za-z0-9\-]*\.)+[A-Za-z]{2,}$",
  );

  /// Fails when the value is not a valid email address.
  static Validator email([String message = 'Enter a valid email']) {
    return (value) {
      final v = (value ?? '').trim();
      return _emailRegex.hasMatch(v) ? null : message;
    };
  }

  /// Fails unless the value is a number greater than 0 (e.g. an expense amount).
  static Validator positiveNumber([
    String message = 'Amount must be greater than 0',
  ]) {
    return (value) {
      final n = double.tryParse((value ?? '').trim());
      if (n == null) return 'Enter a number';
      return n > 0 ? null : message;
    };
  }

  /// Fails unless the value is a number of 0 or more (e.g. a trip budget).
  static Validator nonNegativeNumber([
    String message = 'Budget cannot be negative',
  ]) {
    return (value) {
      final n = double.tryParse((value ?? '').trim());
      if (n == null) return 'Enter a number';
      return n >= 0 ? null : message;
    };
  }

  /// Checks two dates (not text), e.g. "end date must not be before start date".
  /// Returns an error when either date is missing or [date] is before [earliest].
  static String? dateNotBefore(
    DateTime? date,
    DateTime? earliest, {
    String message = 'End date cannot be before the start date',
    String missingMessage = 'Pick a date',
  }) {
    if (date == null) return missingMessage;
    if (earliest == null) return null;
    final d = DateTime(date.year, date.month, date.day);
    final e = DateTime(earliest.year, earliest.month, earliest.day);
    return d.isBefore(e) ? message : null;
  }

  /// Runs several validators in order and returns the first error.
  /// Example: Validators.combine([Validators.required(), Validators.email()])
  static Validator combine(List<Validator> validators) {
    return (value) {
      for (final validate in validators) {
        final error = validate(value);
        if (error != null) return error;
      }
      return null;
    };
  }
}
