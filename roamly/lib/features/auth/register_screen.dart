// Register screen. Same structure as LoginScreen, with the backend's
// registration rules: name >= 2 characters, a valid email, password >= 8.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/validators.dart';
import '../../shared/widgets/app_text_field.dart';
import '../../shared/widgets/message_banner.dart';
import 'auth_form_view_model.dart';
import 'widgets/auth_layout.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? Function(String?) _withServerError(
    String field,
    String? Function(String?) localRule,
  ) {
    return (value) =>
        ref.read(registerFormProvider).fieldErrors[field] ?? localRule(value);
  }

  void _clear(String field) =>
      ref.read(registerFormProvider.notifier).clearFieldError(field);

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    await ref
        .read(registerFormProvider.notifier)
        .register(_name.text, _email.text, _password.text);

    if (mounted && ref.read(registerFormProvider).fieldErrors.isNotEmpty) {
      _formKey.currentState!.validate();
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(registerFormProvider);

    return AuthLayout(
      title: 'Create your account',
      subtitle: 'Your trips are saved on this phone and synced to the cloud.',
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: _name,
                label: 'Name',
                prefixIcon: Icons.person_outline,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                validator: _withServerError(
                  'name',
                  Validators.combine([
                    Validators.required('Name is required'),
                    Validators.minLength(
                      2,
                      'Name must be at least 2 characters',
                    ),
                    Validators.maxLength(60),
                  ]),
                ),
                onChanged: (_) => _clear('name'),
              ),
              const SizedBox(height: 16),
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
                onChanged: (_) => _clear('email'),
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _password,
                label: 'Password',
                hint: 'At least 8 characters',
                prefixIcon: Icons.lock_outline,
                isPassword: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                validator: _withServerError(
                  'password',
                  Validators.combine([
                    Validators.required('Password is required'),
                    // No trimming for passwords: spaces count as characters.
                    (v) => (v ?? '').length < 8
                        ? 'Password must be at least 8 characters'
                        : null,
                    (v) => (v ?? '').length > 72
                        ? 'Password must be at most 72 characters'
                        : null,
                  ]),
                ),
                onChanged: (_) => _clear('password'),
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _confirm,
                label: 'Confirm password',
                prefixIcon: Icons.lock_outline,
                isPassword: true,
                textInputAction: TextInputAction.done,
                validator: (v) =>
                    v != _password.text ? 'Passwords do not match' : null,
                onFieldSubmitted: (_) => _submit(),
              ),
              if (form.errorMessage != null) ...[
                const SizedBox(height: 16),
                MessageBanner(message: form.errorMessage!),
              ],
              const SizedBox(height: 24),
              SubmitButton(
                label: 'Create account',
                isLoading: form.isSubmitting,
                onPressed: _submit,
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: form.isSubmitting
                    ? null
                    : () => context.go('/login'),
                child: const Text('Already have an account? Log in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
