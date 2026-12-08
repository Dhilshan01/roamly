// Widget tests for the login form: local validation, and how a server
// error is shown. The AuthRepository is replaced by a mocktail mock, so no
// network or storage is used.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:roamly/core/errors/app_exception.dart';
import 'package:roamly/data/repositories/auth_repository.dart';
import 'package:roamly/features/auth/login_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockAuthRepository repo;

  setUp(() {
    repo = MockAuthRepository();
    // Nobody is logged in when the screen opens.
    when(() => repo.restoreSession()).thenAnswer((_) async => null);
    when(() => repo.onSessionExpired).thenAnswer((_) => const Stream.empty());
  });

  Future<void> pumpLogin(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  testWidgets('shows validation errors and does not call the server', (
    tester,
  ) async {
    await pumpLogin(tester);

    // 1. Nothing typed.
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    // 2. An email without a domain.
    await tester.enterText(field('Email'), 'sam@');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);

    verifyNever(
      () => repo.login(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
  });

  testWidgets('wrong password: the server message is shown in a banner', (
    tester,
  ) async {
    when(() => repo.login(email: 'sam@example.com', password: 'wrong-pass'))
        .thenThrow(
          const AppException(
            AppErrorType.unauthorized,
            'Email or password is incorrect',
            statusCode: 401,
          ),
        );
    await pumpLogin(tester);

    await tester.enterText(field('Email'), 'sam@example.com');
    await tester.enterText(field('Password'), 'wrong-pass');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();

    expect(find.text('Email or password is incorrect'), findsOneWidget);
    verify(() => repo.login(email: 'sam@example.com', password: 'wrong-pass'))
        .called(1);
  });
}
