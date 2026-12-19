import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/legal.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../widgets/common.dart';
import 'login_screen.dart';

/// Step 1: safety disclaimer and consents. Step 2: account details.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  int _step = 0;
  String _role = 'athlete';
  bool _disclaimer = false;
  bool _clearance = false;
  bool _dataConsent = false;
  bool _busy = false;
  String? _error;

  bool get _isAthlete => _role == 'athlete';
  bool get _consentsOk => _disclaimer && (!_isAthlete || (_clearance && _dataConsent));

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
      await auth.register(email: _email.text, password: _password.text, role: _role);
      nav.popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _back() {
    if (_step == 1) {
      setState(() => _step = 0);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = pagePadding(context) + 4;
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), tooltip: 'Back', onPressed: _back),
          title: _StepDots(step: _step),
          centerTitle: true,
        ),
        body: SafeArea(
          child: MaxWidth(
            width: 520,
            child: AnimatedSwitcher(
              duration: motion(context, 300),
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(begin: const Offset(0.06, 0), end: Offset.zero).animate(anim),
                  child: child,
                ),
              ),
              child: _step == 0 ? _consentStep(pad) : _accountStep(pad),
            ),
          ),
        ),
      ),
    );
  }

  Widget _consentStep(double pad) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      key: const ValueKey('consent'),
      padding: EdgeInsets.fromLTRB(pad, 4, pad, 32),
      children: [
        const Reveal(child: Text(Legal.disclaimerTitle, style: AppText.h1)),
        const SizedBox(height: 14),
        Reveal(
          index: 1,
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'athlete', label: Text('I am an athlete'), icon: Icon(Icons.directions_run_rounded)),
              ButtonSegment(value: 'coach', label: Text('I am a coach'), icon: Icon(Icons.sports_rounded)),
            ],
            selected: {_role},
            onSelectionChanged: (s) => setState(() => _role = s.first),
          ),
        ),
        const SizedBox(height: 16),
        Reveal(
          index: 2,
          child: AppCard(
            color: scheme.warning.withAlpha(24),
            borderColor: scheme.warning.withAlpha(110),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.health_and_safety_rounded, color: scheme.warning),
                const SizedBox(width: 10),
                const Expanded(child: Text('Safety first', style: AppText.h3)),
              ]),
              const SizedBox(height: 8),
              Text(_isAthlete ? Legal.disclaimerBody : Legal.coachDisclaimer, style: AppText.body),
              if (_isAthlete) ...[
                const SizedBox(height: 8),
                for (final p in Legal.disclaimerPoints)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Padding(padding: EdgeInsets.only(top: 6, right: 8), child: Icon(Icons.circle, size: 6)),
                      Expanded(child: Text(p, style: AppText.small)),
                    ]),
                  ),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 14),
        Reveal(
          index: 3,
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.lock_rounded, color: scheme.primary),
                const SizedBox(width: 10),
                const Expanded(child: Text('Your privacy', style: AppText.h3)),
              ]),
              const SizedBox(height: 8),
              for (final p in Legal.privacyPoints)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.only(top: 3, right: 8), child: Icon(Icons.check_rounded, size: 16, color: scheme.success)),
                    Expanded(child: Text(p, style: AppText.small)),
                  ]),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Reveal(
          index: 4,
          child: Column(children: [
            _ConsentTile(value: _disclaimer, label: Legal.disclaimerLabel, onChanged: (v) => setState(() => _disclaimer = v)),
            if (_isAthlete) ...[
              _ConsentTile(value: _clearance, label: Legal.clearanceLabel, onChanged: (v) => setState(() => _clearance = v)),
              _ConsentTile(value: _dataConsent, label: Legal.dataLabel, onChanged: (v) => setState(() => _dataConsent = v)),
            ],
          ]),
        ),
        const SizedBox(height: 18),
        PrimaryButton(
          label: 'Continue',
          icon: Icons.arrow_forward_rounded,
          onPressed: _consentsOk ? () => setState(() => _step = 1) : null,
        ),
        if (!_consentsOk)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Please tick each box to continue.', textAlign: TextAlign.center, style: AppText.small.copyWith(color: scheme.muted)),
          ),
      ],
    );
  }

  Widget _accountStep(double pad) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      key: const ValueKey('account'),
      padding: EdgeInsets.fromLTRB(pad, 4, pad, 32),
      children: [
        const Reveal(child: Text('Create your account', style: AppText.h1)),
        const SizedBox(height: 4),
        Reveal(
          index: 1,
          child: Text(
            _isAthlete ? 'Next, we will learn about your sport and abilities.' : 'You can invite athletes once you are in.',
            style: AppText.body.copyWith(color: scheme.muted),
          ),
        ),
        const SizedBox(height: 22),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(children: [
              Reveal(
                index: 2,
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
                index: 3,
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
        AnimatedSize(
          duration: motion(context, 220),
          child: _error == null
              ? const SizedBox(width: double.infinity)
              : Padding(padding: const EdgeInsets.only(top: 14), child: AuthErrorBanner(_error!)),
        ),
        const SizedBox(height: 22),
        PrimaryButton(label: 'Create account', loading: _busy, onPressed: _submit),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.of(context).pushReplacement(fadeRoute(const LoginScreen())),
          child: const Text('I already have an account'),
        ),
      ],
    );
  }
}

class _StepDots extends StatelessWidget {
  const _StepDots({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Step ${step + 1} of 2',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (int i = 0; i < 2; i++)
          AnimatedContainer(
            duration: motion(context, 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            height: 8,
            width: i == step ? 26 : 8,
            decoration: BoxDecoration(
              color: i <= step ? scheme.primary : scheme.hairline,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
      ]),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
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
              Expanded(child: Text(label, style: AppText.body)),
            ]),
          ),
        ),
      ),
    );
  }
}
