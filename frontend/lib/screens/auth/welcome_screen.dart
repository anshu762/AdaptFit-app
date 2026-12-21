import 'package:flutter/material.dart';

import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import 'login_screen.dart';
import 'register_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.navy, AppColors.deepBlue, AppColors.blue],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: pagePadding(context) + 8, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 520, minHeight: size.height * 0.7),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Reveal(child: AppLogo(size: 88)),
                    const SizedBox(height: 28),
                    Reveal(
                      index: 1,
                      child: Semantics(
                        header: true,
                        child: const Text(
                          'AdaptFit',
                          style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -1),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Reveal(
                      index: 2,
                      child: Text(
                        'Training built around your abilities. Performance-focused, personal and adaptive.',
                        style: AppText.h3.copyWith(color: Colors.white.withAlpha(220), fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Reveal(index: 3, child: _Feature(Icons.tune_rounded, 'AI Generated Plans that respect your ability profile, pain areas and equipment')),
                    const Reveal(index: 4, child: _Feature(Icons.auto_graph_rounded, 'Next week adapts to how you actually trained')),
                    const Reveal(index: 5, child: _Feature(Icons.shield_moon_rounded, 'Your health data stays private. Export or delete any time')),
                    const SizedBox(height: 32),
                    Reveal(
                      index: 6,
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.navy),
                          onPressed: () => Navigator.of(context).push(fadeRoute(const RegisterScreen())),
                          child: const Text('Create account'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Reveal(
                      index: 7,
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(color: Colors.white.withAlpha(150), width: 1.5),
                          ),
                          onPressed: () => Navigator.of(context).push(fadeRoute(const LoginScreen())),
                          child: const Text('I already have an account'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: Colors.white.withAlpha(30), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(text, style: AppText.body.copyWith(color: Colors.white.withAlpha(230))),
          ),
        ),
      ]),
    );
  }
}
