import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/legal.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../state/data_controller.dart';
import '../../state/settings_controller.dart';
import '../../widgets/common.dart';
import 'edit_profile.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final data = context.watch<DataController>();
    final settings = context.watch<SettingsController>();
    final scheme = Theme.of(context).colorScheme;
    final user = auth.user;
    final coach = user?.isCoach ?? false;
    final o = data.options;
    final a = data.profile?.athlete;
    int idx = 0;

    return PageBody(children: [
      Reveal(
        index: idx++,
        child: Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 12),
          child: Row(children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: scheme.primary,
              child: Text(initialsOf(user?.email ?? '?'), style: AppText.h2.copyWith(color: scheme.onPrimary)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(header: true, child: Text(user?.email ?? '', style: AppText.h3, overflow: TextOverflow.ellipsis)),
                const SizedBox(height: 6),
                Pill(coach ? 'Coach' : 'Athlete', icon: coach ? Icons.sports_rounded : Icons.directions_run_rounded),
              ]),
            ),
          ]),
        ),
      ),
      if (!coach) ...[
        Reveal(
          index: idx++,
          child: AppCard(
            onTap: () => Navigator.of(context).push(fadeRoute(const EditProfileScreen())),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: scheme.softFill, borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.tune_rounded, color: scheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Training profile', style: AppText.bodyBold),
                  Text(
                    a == null || o == null ? 'Set up your profile' : '${o.labelOf(o.sports, a.sport)} · ${o.labelOf(o.goals, a.goal)}',
                    style: AppText.small.copyWith(color: scheme.muted),
                  ),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded),
            ]),
          ),
        ),
        const SectionHeader('Coach access', subtitle: 'Coaches only see your data after you approve them'),
        Reveal(index: idx++, child: _CoachLinks(links: data.links)),
      ],
      const SectionHeader('Appearance and accessibility'),
      Reveal(
        index: idx++,
        child: AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Theme', style: AppText.bodyBold),
            const SizedBox(height: 8),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('Auto'), icon: Icon(Icons.brightness_auto_rounded)),
                ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_rounded)),
                ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_rounded)),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (s) => settings.setThemeMode(s.first),
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('High contrast', style: AppText.bodyBold),
              subtitle: const Text('Stronger colours and borders', style: AppText.small),
              value: settings.highContrast,
              onChanged: settings.setHighContrast,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Reduce motion', style: AppText.bodyBold),
              subtitle: const Text('Turns off animations and transitions', style: AppText.small),
              value: settings.reduceMotion,
              onChanged: settings.setReduceMotion,
            ),
          ]),
        ),
      ),
      const SectionHeader('Privacy and data'),
      Reveal(
        index: idx++,
        child: AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
          child: Column(children: [
            ListTile(
              leading: Icon(Icons.download_rounded, color: scheme.primary),
              title: const Text('Export my data', style: AppText.bodyBold),
              subtitle: const Text('Everything we hold about you, as JSON', style: AppText.small),
              onTap: () => _export(context),
            ),
            Divider(height: 1, color: scheme.hairline),
            ListTile(
              leading: Icon(Icons.delete_forever_rounded, color: scheme.danger),
              title: Text('Delete my account', style: AppText.bodyBold.copyWith(color: scheme.danger)),
              subtitle: const Text('Permanently erases your profile, plans and workouts', style: AppText.small),
              onTap: () => _delete(context),
            ),
          ]),
        ),
      ),
      const SectionHeader('Safety'),
      Reveal(
        index: idx++,
        child: AppCard(
          color: scheme.warning.withAlpha(22),
          borderColor: scheme.warning.withAlpha(100),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text(Legal.disclaimerBody, style: AppText.body),
            const SizedBox(height: 6),
            for (final p in Legal.disclaimerPoints) Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $p', style: AppText.small)),
          ]),
        ),
      ),
      const SizedBox(height: 20),
      Reveal(
        index: idx++,
        child: OutlinedButton.icon(
          onPressed: () async {
            final ok = await confirmDialog(context, title: 'Sign out?', message: 'You can sign back in at any time.', confirmLabel: 'Sign out');
            if (!ok || !context.mounted) return;
            context.read<DataController>().reset();
            await context.read<AuthController>().logout();
          },
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Sign out'),
        ),
      ),
      const SizedBox(height: 14),
      Center(child: Text('AdaptFit v$appVersion', style: AppText.small.copyWith(color: scheme.muted))),
    ]);
  }

  Future<void> _export(BuildContext context) async {
    final data = context.read<DataController>();
    try {
      final json = await data.exportData();
      final text = const JsonEncoder.withIndent('  ').convert(json);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Your data'),
          content: SizedBox(
            width: 520,
            height: 360,
            child: SingleChildScrollView(child: SelectableText(text, style: const TextStyle(fontFamily: 'monospace', fontSize: 12))),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (ctx.mounted) showSnack(ctx, 'Copied to clipboard.');
              },
              child: const Text('Copy'),
            ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final auth = context.read<AuthController>();
    final data = context.read<DataController>();
    final password = await showDialog<String>(
      context: context,
      builder: (ctx) => const _DeleteDialog(),
    );
    if (password == null || !context.mounted) return;
    try {
      await auth.deleteAccount(password);
      data.reset();
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }
}

class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog();

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('This permanently erases your profile, plans, workouts and consents. It cannot be undone.'),
        const SizedBox(height: 14),
        TextField(
          controller: _password,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Confirm with your password'),
          onChanged: (_) => setState(() {}),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(
          onPressed: _password.text.isEmpty ? null : () => Navigator.pop(context, _password.text),
          child: Text('Delete forever', style: TextStyle(color: _password.text.isEmpty ? null : scheme.danger)),
        ),
      ],
    );
  }
}

class _CoachLinks extends StatelessWidget {
  const _CoachLinks({required this.links});
  final List<CoachLink> links;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = context.read<DataController>();
    if (links.isEmpty) {
      return AppCard(child: Text('No coach has asked for access. A coach can invite you using your email address.', style: AppText.body.copyWith(color: scheme.muted)));
    }
    Future<void> act(Future<void> Function() job) async {
      try {
        await job();
      } on ApiException catch (e) {
        if (context.mounted) showSnack(context, e.message, error: true);
      }
    }

    return Column(children: [
      for (final l in links)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(l.status == 'accepted' ? Icons.verified_user_rounded : Icons.mark_email_unread_rounded, color: l.status == 'accepted' ? scheme.success : scheme.warning),
                const SizedBox(width: 10),
                Expanded(child: Text(l.coachEmail, style: AppText.bodyBold, overflow: TextOverflow.ellipsis)),
              ]),
              const SizedBox(height: 6),
              Text(
                l.status == 'accepted'
                    ? 'Can see your profile, plans and workouts.'
                    : 'Wants to see your profile, plans and workouts to support your training.',
                style: AppText.small.copyWith(color: scheme.muted),
              ),
              const SizedBox(height: 8),
              if (l.status == 'accepted')
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(100, 44)),
                  onPressed: () => act(() => data.revokeLink(l.id)),
                  child: const Text('Revoke access'),
                )
              else
                Row(children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(80, 44)),
                      onPressed: () => act(() => data.respondToLink(l.id, true)),
                      child: const Text('Approve'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(80, 44)),
                      onPressed: () => act(() => data.respondToLink(l.id, false)),
                      child: const Text('Decline'),
                    ),
                  ),
                ]),
            ]),
          ),
        ),
    ]);
  }
}
