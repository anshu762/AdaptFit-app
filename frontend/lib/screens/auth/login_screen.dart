import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../widgets/common.dart';
import 'forgot_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthController>();
    final nav = Navigator.of(context);
    try {
      await auth.login(_email.text, _password.text);
      nav.popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, scrolledUnderElevation: 0),
      body: SafeArea(
        child: MaxWidth(
          width: 480,
          child: ListView(
            padding: EdgeInsets.fromLTRB(pagePadding(context) + 4, 8, pagePadding(context) + 4, 32),
            children: [
              const Reveal(child: AppLogo(size: 64)),
              const SizedBox(height: 20),
              const Reveal(index: 1, child: Text('Welcome back', style: AppText.h1)),
              const SizedBox(height: 4),
              Reveal(index: 2, child: Text('Sign in to continue your training.', style: AppText.body.copyWith(color: scheme.muted))),
              const SizedBox(height: 24),
              Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(children: [
                    Reveal(
                      index: 3,
                      child: AppTextField(
                        controller: _email,
                        label: 'Email',
                        icon: Icons.mail_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        validator: (v) => (v == null || !v.contains('@')) ? 'Enter your email address' : null,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Reveal(
                      index: 4,
                      child: AppTextField(
                        controller: _password,
                        label: 'Password',
                        icon: Icons.lock_outline_rounded,
                        obscure: true,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => _submit(),
                        validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                      ),
                    ),
                  ]),
                ),
              ),
              AnimatedSize(
                duration: motion(context, 220),
                child: _error == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: _ErrorBanner(_error!),
                      ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(fadeRoute(ForgotScreen(initialEmail: _email.text))),
                  child: const Text('Forgot password?'),
                ),
              ),
              const SizedBox(height: 8),
              Reveal(index: 5, child: PrimaryButton(label: 'Sign in', loading: _busy, onPressed: _submit)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.danger.withAlpha(28),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.danger.withAlpha(120)),
        ),
        child: Row(children: [
          Icon(Icons.error_outline_rounded, color: scheme.danger),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: AppText.body)),
        ]),
      ),
    );
  }
}

/// Shared by the auth screens.
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => _ErrorBanner(message);
}
