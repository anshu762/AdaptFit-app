import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/legal.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../widgets/common.dart';
import 'login_screen.dart';

/// One short screen: role, email, password and a single consent tick.
/// The full safety and privacy text is one tap away, never in the way.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String _role = 'athlete';
  bool _agreed = false;
  bool _busy = false;
  String? _error;

  bool get _isAthlete => _role == 'athlete';

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_agreed || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthController>();
    final nav = Navigator.of(context);
    try {
      await auth.register(email: _email.text, password: _password.text, role: _role);
      nav.popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showDetails() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _DetailsSheet(isAthlete: _isAthlete),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = pagePadding(context) + 4;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), tooltip: 'Back', onPressed: () => Navigator.of(context).pop()),
      ),
      body: SafeArea(
        child: MaxWidth(
          width: 520,
          child: ListView(
            padding: EdgeInsets.fromLTRB(pad, 4, pad, 32),
            children: [
              const Reveal(child: Text('Create your account', style: AppText.h1)),
              const SizedBox(height: 4),
              Reveal(
                index: 1,
                child: Text(
                  _isAthlete ? 'Takes under a minute. Then we tailor training to you.' : 'You can invite athletes once you are in.',
                  style: AppText.body.copyWith(color: scheme.muted),
                ),
              ),
              const SizedBox(height: 18),
              Reveal(
                index: 2,
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'athlete', label: Text('Athlete'), icon: Icon(Icons.directions_run_rounded)),
                    ButtonSegment(value: 'coach', label: Text('Coach'), icon: Icon(Icons.sports_rounded)),
                  ],
                  selected: {_role},
                  onSelectionChanged: (s) => setState(() => _role = s.first),
                ),
              ),
              const SizedBox(height: 18),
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
                        validator: (v) {
                          final t = (v ?? '').trim();
                          return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t) ? null : 'Enter a valid email address';
                        },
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
                        autofillHints: const [AutofillHints.newPassword],
                        onSubmitted: (_) => _submit(),
                        validator: (v) {
                          final t = v ?? '';
                          if (t.length < 8) return 'Use at least 8 characters';
                          if (!RegExp(r'[A-Za-z]').hasMatch(t) || !RegExp(r'\d').hasMatch(t)) return 'Include a letter and a number';
                          return null;
                        },
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              Reveal(
                index: 5,
                child: _ConsentTile(
                  value: _agreed,
                  label: _isAthlete ? Legal.athleteConsentLabel : Legal.coachConsentLabel,
                  onChanged: (v) => setState(() => _agreed = v),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _showDetails,
                  icon: const Icon(Icons.info_outline_rounded, size: 18),
                  label: const Text('Read the safety notice and privacy details'),
                ),
              ),
              AnimatedSize(
                duration: motion(context, 220),
                child: _error == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(padding: const EdgeInsets.only(top: 6, bottom: 8), child: AuthErrorBanner(_error!)),
              ),
              const SizedBox(height: 8),
              PrimaryButton(label: 'Create account', loading: _busy, onPressed: _agreed ? _submit : null),
              if (!_agreed)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Tick the box above to continue.', textAlign: TextAlign.center, style: AppText.small.copyWith(color: scheme.muted)),
                ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pushReplacement(fadeRoute(const LoginScreen())),
                child: const Text('I already have an account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailsSheet extends StatelessWidget {
  const _DetailsSheet({required this.isAthlete});
  final bool isAthlete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: MaxWidth(
          width: 560,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Icon(Icons.health_and_safety_rounded, color: scheme.warning),
              const SizedBox(width: 10),
              const Expanded(child: Text('Safety first', style: AppText.h2)),
            ]),
            const SizedBox(height: 8),
            Text(isAthlete ? Legal.disclaimerBody : Legal.coachDisclaimer, style: AppText.body),
            if (isAthlete)
              for (final p in Legal.disclaimerPoints)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.only(top: 6, right: 8), child: Icon(Icons.circle, size: 6)),
                    Expanded(child: Text(p, style: AppText.small)),
                  ]),
                ),
            const SizedBox(height: 18),
            Row(children: [
              Icon(Icons.lock_rounded, color: scheme.primary),
              const SizedBox(width: 10),
              const Expanded(child: Text('Your privacy', style: AppText.h2)),
            ]),
            const SizedBox(height: 8),
            for (final p in Legal.privacyPoints)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.only(top: 2, right: 8), child: Icon(Icons.check_rounded, size: 16, color: scheme.success)),
                  Expanded(child: Text(p, style: AppText.small)),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

class _ConsentTile extends StatelessWidget {
  const _ConsentTile({required this.value, required this.label, required this.onChanged});

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: value ? scheme.softFill : scheme.cardColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onChanged(!value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: value ? scheme.primary : scheme.hairline, width: value ? 1.6 : 1),
          ),
          child: Row(children: [
            Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
            const SizedBox(width: 4),
            Expanded(child: Text(label, style: AppText.small)),
          ]),
        ),
      ),
    );
  }
}
