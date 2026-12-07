// View model for the Login and Register forms.
//
// It holds only what the FORM needs: "is it submitting?", a general error
// message, and per-field errors that came back from the server. The actual
// login is done by AuthNotifier (app-wide auth state).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import 'auth_notifier.dart';

class AuthFormState {
  const AuthFormState({
    this.isSubmitting = false,
    this.errorMessage,
    this.fieldErrors = const {},
  });

  final bool isSubmitting;

  /// Shown in a banner above the button (e.g. "Email or password is incorrect").
  final String? errorMessage;

  /// Shown under a specific field (e.g. {"email": "An account with this email already exists"}).
  final Map<String, String> fieldErrors;
}

class AuthFormViewModel extends Notifier<AuthFormState> {
  @override
  AuthFormState build() => const AuthFormState();

  Future<void> login(String email, String password) =>
      _submit(() => ref.read(authProvider.notifier).login(email, password));

  Future<void> register(String name, String email, String password) => _submit(
    () => ref.read(authProvider.notifier).register(name, email, password),
  );

  /// When the user edits a field, the old server error for it is out of date.
  void clearFieldError(String field) {
    if (!state.fieldErrors.containsKey(field)) return;
    state = AuthFormState(
      isSubmitting: state.isSubmitting,
      errorMessage: state.errorMessage,
      fieldErrors: Map.of(state.fieldErrors)..remove(field),
    );
  }

  Future<void> _submit(Future<void> Function() action) async {
    if (state.isSubmitting) return; // ignore double taps
    state = const AuthFormState(isSubmitting: true);
    try {
      await action();
      // On success the router redirects to /home and this view model is
      // disposed, so only reset the state if we are still alive.
      if (ref.mounted) state = const AuthFormState();
    } on AppException catch (e) {
      if (!ref.mounted) return;
      if (e.code == 'EMAIL_TAKEN') {
        // Show it under the email field rather than as a general error.
        state = AuthFormState(fieldErrors: {'email': e.message});
      } else if (e.fieldErrors.isNotEmpty) {
        state = AuthFormState(fieldErrors: e.fieldErrors);
      } else {
        state = AuthFormState(errorMessage: e.message);
      }
    } catch (_) {
      if (!ref.mounted) return;
      state = const AuthFormState(
        errorMessage: 'Something went wrong. Please try again.',
      );
    }
  }
}

// One provider per screen, so the two forms don't share errors.
// autoDispose: the state is thrown away when the screen is closed.
final loginFormProvider =
    NotifierProvider.autoDispose<AuthFormViewModel, AuthFormState>(
      AuthFormViewModel.new,
    );

final registerFormProvider =
    NotifierProvider.autoDispose<AuthFormViewModel, AuthFormState>(
      AuthFormViewModel.new,
    );
