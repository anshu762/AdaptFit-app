import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../widgets/common.dart';
import 'login_screen.dart';

/// Two stages: request a code, then choose a new password.
class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> {
  late final TextEditingController _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _form1 = GlobalKey<FormState>();
  final _form2 = GlobalKey<FormState>();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;
  String? _devHint;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    if (!_form1.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final dev = await context.read<AuthController>().forgotPassword(_email.text);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        if (dev != null) {
          _code.text = dev;
          _devHint = 'Development mode: the code was filled in for you. In production it arrives by email.';
        }
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (!_form2.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthController>().resetPassword(_email.text, _code.text, _password.text);
      if (!mounted) return;
      showSnack(context, 'Password updated. Please sign in.');
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushReplacement(fadeRoute(const LoginScreen()));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pad = pagePadding(context) + 4;
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, scrolledUnderElevation: 0),
      body: SafeArea(
        child: MaxWidth(
          width: 480,
          child: ListView(
            padding: EdgeInsets.fromLTRB(pad, 8, pad, 32),
            children: [
              const Reveal(child: Text('Reset your password', style: AppText.h1)),
              const SizedBox(height: 4),
              Reveal(
                index: 1,
                child: Text(
                  _codeSent ? 'Enter the code we sent and choose a new password.' : 'Enter your email and we will send you a reset code.',
                  style: AppText.body.copyWith(color: scheme.muted),
                ),
              ),
              const SizedBox(height: 24),
              Form(
                key: _form1,
                child: AppTextField(
                  controller: _email,
                  label: 'Email',
                  icon: Icons.mail_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  validator: (v) => (v == null || !v.contains('@')) ? 'Enter your email address' : null,
                ),
              ),
              AnimatedSize(
                duration: motion(context, 260),
                alignment: Alignment.topCenter,
                child: !_codeSent
                    ? const SizedBox(width: double.infinity)
                    : Form(
                        key: _form2,
                        child: Column(children: [
                          const SizedBox(height: 14),
                          if (_devHint != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(_devHint!, style: AppText.small.copyWith(color: scheme.muted)),
                            ),
                          AppTextField(
                            controller: _code,
                            label: 'Reset code',
                            icon: Icons.pin_outlined,
                            textInputAction: TextInputAction.next,
                            validator: (v) => (v == null || v.trim().length < 4) ? 'Enter the code from your email' : null,
                          ),
                          const SizedBox(height: 14),
                          AppTextField(
                            controller: _password,
                            label: 'New password',
                            icon: Icons.lock_outline_rounded,
                            obscure: true,
                            textInputAction: TextInputAction.done,
                            validator: (v) {
                              final t = v ?? '';
                              if (t.length < 8) return 'Use at least 8 characters';
                              if (!RegExp(r'[A-Za-z]').hasMatch(t) || !RegExp(r'\d').hasMatch(t)) return 'Include a letter and a number';
                              return null;
                            },
                          ),
                        ]),
                      ),
              ),
              AnimatedSize(
                duration: motion(context, 220),
                child: _error == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(padding: const EdgeInsets.only(top: 14), child: AuthErrorBanner(_error!)),
              ),
              const SizedBox(height: 22),
              PrimaryButton(
                label: _codeSent ? 'Update password' : 'Send reset code',
                loading: _busy,
                onPressed: _codeSent ? _reset : _request,
              ),
              if (_codeSent)
                TextButton(onPressed: _busy ? null : _request, child: const Text('Send a new code')),
            ],
          ),
        ),
      ),
    );
  }
}
