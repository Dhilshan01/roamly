// Unit tests for the shared form validators.
// They check that the client rules match the backend's zod schemas.

import 'package:flutter_test/flutter_test.dart';
import 'package:roamly/core/utils/validators.dart';

void main() {
  group('Validators', () {
    test('required rejects empty and whitespace-only values', () {
      final v = Validators.required();
      expect(v(null), isNotNull);
      expect(v(''), isNotNull);
      expect(v('   '), isNotNull);
      expect(v('Kandy'), isNull);
    });

    test('minLength trims before counting (backend uses .trim().min(2))', () {
      final v = Validators.minLength(2);
      expect(v(' a '), isNotNull);
      expect(v('Al'), isNull);
    });

    test('email accepts valid addresses and rejects invalid ones', () {
      final v = Validators.email();
      expect(v('user@example.com'), isNull);
      expect(v('  first.last+tag@uni.ac.uk '), isNull);
      expect(v('no-at-sign.com'), isNotNull);
      expect(v('user@nodot'), isNotNull);
      expect(v('user..dots@example.com'), isNotNull);
      expect(v(''), isNotNull);
    });

    test('positiveNumber requires a number greater than 0', () {
      final v = Validators.positiveNumber();
      expect(v('12.50'), isNull);
      expect(v('0'), isNotNull);
      expect(v('-3'), isNotNull);
      expect(v('abc'), 'Enter a number');
    });

    test('nonNegativeNumber allows 0 but not negatives', () {
      final v = Validators.nonNegativeNumber();
      expect(v('0'), isNull);
      expect(v('1500'), isNull);
      expect(v('-1'), isNotNull);
    });

    test('dateNotBefore compares calendar days, ignoring the time', () {
      final start = DateTime(2026, 12, 20, 18, 30);
      expect(
        Validators.dateNotBefore(DateTime(2026, 12, 20, 8), start),
        isNull,
      );
      expect(Validators.dateNotBefore(DateTime(2026, 12, 25), start), isNull);
      expect(
        Validators.dateNotBefore(DateTime(2026, 12, 19), start),
        isNotNull,
      );
      expect(Validators.dateNotBefore(null, start), 'Pick a date');
    });

    test('combine returns the first failing rule', () {
      final v = Validators.combine([
        Validators.required('Email is required'),
        Validators.email(),
      ]);
      expect(v(''), 'Email is required');
      expect(v('bad'), 'Enter a valid email');
      expect(v('ok@example.com'), isNull);
    });
  });
}
