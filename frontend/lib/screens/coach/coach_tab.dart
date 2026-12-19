import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../state/data_controller.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import 'coach_athlete_screen.dart';

class CoachTab extends StatelessWidget {
  const CoachTab({super.key});

  Future<void> _invite(BuildContext context) async {
    final data = context.read<DataController>();
    final email = await showDialog<String>(context: context, builder: (_) => const _InviteDialog());
    if (email == null || !context.mounted) return;
    try {
      final msg = await data.inviteAthlete(email);
      if (context.mounted) showSnack(context, msg);
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataController>();
    final scheme = Theme.of(context).colorScheme;
    final list = data.athletes;
    final o = data.options;

    final header = Reveal(
      child: Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 12),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: const Text('Your athletes', style: AppText.h1))),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(100, 48)),
            onPressed: () => _invite(context),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Invite'),
          ),
        ]),
      ),
    );

    if (data.loadingCoach && list.isEmpty) return PageBody(children: [header, const SkeletonList(count: 3, height: 120)]);
    if (data.coachError != null && list.isEmpty) {
      return PageBody(children: [header, SizedBox(height: 320, child: ErrorState(message: data.coachError!, onRetry: data.loadCoachAthletes))]);
    }
    if (list.isEmpty) {
      return PageBody(onRefresh: data.loadCoachAthletes, children: [
        header,
        SizedBox(
          height: 400,
          child: EmptyState(
            icon: Icons.groups_rounded,
            title: 'No athletes yet',
            message: 'Invite an athlete by email. They approve your request before you can see anything.',
            action: PrimaryButton(label: 'Invite an athlete', icon: Icons.person_add_alt_1_rounded, onPressed: () => _invite(context)),
          ),
        ),
      ]);
    }

    return PageBody(onRefresh: data.loadCoachAthletes, children: [
      header,
      for (int i = 0; i < list.length; i++)
        Reveal(
          index: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _AthleteCard(athlete: list[i], options: o, scheme: scheme),
          ),
        ),
    ]);
  }
}

class _AthleteCard extends StatelessWidget {
  const _AthleteCard({required this.athlete, required this.options, required this.scheme});

  final CoachAthlete athlete;
  final Options? options;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final a = athlete;
    final pain = (a.painEvents4w ?? 0) > 0;
    return AppCard(
      onTap: a.accepted ? () => Navigator.of(context).push(fadeRoute(CoachAthleteScreen(athleteId: a.athleteId, email: a.email))) : null,
      semanticLabel: a.email,
      child: Row(children: [
        if (a.accepted)
          RingProgress(value: a.consistency4w ?? 0, label: '${((a.consistency4w ?? 0) * 100).round()}%', size: 74, caption: null)
        else
          Container(
            height: 74,
            width: 74,
            decoration: BoxDecoration(color: scheme.softFill, shape: BoxShape.circle),
            child: Icon(Icons.hourglass_top_rounded, color: scheme.warning, size: 30),
          ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.email, style: AppText.bodyBold, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            if (!a.accepted)
              Text('Waiting for approval', style: AppText.small.copyWith(color: scheme.warning))
            else ...[
              Text(
                '${options?.labelOf(options!.sports, a.sport) ?? a.sport ?? ''} · ${options?.labelOf(options!.goals, a.goal) ?? a.goal ?? ''}',
                style: AppText.small.copyWith(color: scheme.muted),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Pill(a.lastWorkout == null ? 'No workouts yet' : 'Last: ${prettyDate(a.lastWorkout!)}', icon: Icons.event_available_rounded),
                if (pain) Pill('${a.painEvents4w} pain flag${a.painEvents4w == 1 ? '' : 's'}', color: scheme.danger, icon: Icons.healing_rounded),
              ]),
            ],
          ]),
        ),
        if (a.accepted) const Icon(Icons.chevron_right_rounded),
      ]),
    );
  }
}

class _InviteDialog extends StatefulWidget {
  const _InviteDialog();

  @override
  State<_InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<_InviteDialog> {
  final _email = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Invite an athlete'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Enter the email they signed up with. They will be asked to approve your request.'),
        const SizedBox(height: 12),
        TextField(
          controller: _email,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: 'Athlete email', errorText: _error),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(80, 44)),
          onPressed: () {
            final v = _email.text.trim();
            if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) {
              setState(() => _error = 'Enter a valid email address');
              return;
            }
            Navigator.pop(context, v);
          },
          child: const Text('Send request'),
        ),
      ],
    );
  }
}
