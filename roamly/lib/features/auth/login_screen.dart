// Login screen (the View). It only:
//   - draws the form,
//   - validates input with the shared validators,
//   - calls the view model, and shows its state (loading / errors).
// It never talks to dio or storage directly.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/validators.dart';
import '../../shared/widgets/app_text_field.dart';
import '../../shared/widgets/message_banner.dart';
import 'auth_form_view_model.dart';
import 'auth_notifier.dart';
import 'widgets/auth_layout.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// A server error for this field (if any) wins over the local rule.
  String? Function(String?) _withServerError(
    String field,
    String? Function(String?) localRule,
  ) {
    return (value) =>
        ref.read(loginFormProvider).fieldErrors[field] ?? localRule(value);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus(); // hide the keyboard
    if (!_formKey.currentState!.validate()) return;

    await ref
        .read(loginFormProvider.notifier)
        .login(_email.text, _password.text);

    // If the server rejected a field, run validation again to show it.
    if (mounted && ref.read(loginFormProvider).fieldErrors.isNotEmpty) {
      _formKey.currentState!.validate();
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(loginFormProvider);
    // e.g. "Your session has expired. Please log in again."
    final authMessage = ref.watch(authProvider).value?.message;

    return AuthLayout(
      title: 'Welcome back',
      subtitle: 'Log in to plan your next adventure.',
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (authMessage != null) ...[
                MessageBanner(message: authMessage, isError: false),
                const SizedBox(height: 16),
              ],
              AppTextField(
                controller: _email,
                label: 'Email',
                prefixIcon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: _withServerError(
                  'email',
                  Validators.combine([
                    Validators.required('Email is required'),
                    Validators.email(),
                  ]),
                ),
                onChanged: (_) => ref
                    .read(loginFormProvider.notifier)
                    .clearFieldError('email'),
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _password,
                label: 'Password',
                prefixIcon: Icons.lock_outline,
                isPassword: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                // Login only checks "not empty", like the backend's loginSchema.
                validator: _withServerError(
                  'password',
                  Validators.required('Password is required'),
                ),
                onChanged: (_) => ref
                    .read(loginFormProvider.notifier)
                    .clearFieldError('password'),
                onFieldSubmitted: (_) => _submit(),
              ),
              if (form.errorMessage != null) ...[
                const SizedBox(height: 16),
                MessageBanner(message: form.errorMessage!),
              ],
              const SizedBox(height: 24),
              SubmitButton(
                label: 'Log in',
                isLoading: form.isSubmitting,
                onPressed: _submit,
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: form.isSubmitting
                    ? null
                    : () => context.go('/register'),
                child: const Text("Don't have an account? Sign up"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
