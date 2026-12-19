import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../state/data_controller.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../plan/session_detail.dart';
import '../workout/history_screen.dart';

/// Read-only view of one approved athlete.
class CoachAthleteScreen extends StatefulWidget {
  const CoachAthleteScreen({super.key, required this.athleteId, required this.email});

  final int athleteId;
  final String email;

  @override
  State<CoachAthleteScreen> createState() => _CoachAthleteScreenState();
}

class _CoachAthleteScreenState extends State<CoachAthleteScreen> {
  late Future<CoachAthleteDetail> _future = context.read<DataController>().coachAthlete(widget.athleteId);

  void _reload() => setState(() => _future = context.read<DataController>().coachAthlete(widget.athleteId));

  Future<void> _unlink() async {
    final data = context.read<DataController>();
    final nav = Navigator.of(context);
    final ok = await confirmDialog(context,
        title: 'Remove this athlete?', message: 'You will lose access to ${widget.email}. They can approve you again later.', confirmLabel: 'Remove', danger: true);
    if (!ok) return;
    try {
      await data.unlinkAthlete(widget.athleteId);
      nav.pop();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final o = context.watch<DataController>().options;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.email, overflow: TextOverflow.ellipsis),
        actions: [IconButton(tooltip: 'Remove athlete', icon: const Icon(Icons.person_remove_rounded), onPressed: _unlink)],
      ),
      body: SafeArea(
        child: FutureBuilder<CoachAthleteDetail>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const PageBody(children: [SkeletonList(count: 4, height: 120)]);
            }
            if (snap.hasError) {
              return ErrorState(
                message: snap.error is ApiException ? (snap.error as ApiException).message : 'Could not load this athlete.',
                onRetry: _reload,
              );
            }
            final d = snap.data!;
            final weeks = d.summary.weekly;
            int idx = 0;
            String label(List<Choice>? l, String? id) => (o != null && l != null) ? o.labelOf(l, id) : (id ?? '');

            return PageBody(onRefresh: () async => _reload(), children: [
              Reveal(
                index: idx++,
                child: AppCard(
                  child: Row(children: [
                    RingProgress(value: d.summary.consistency4w, label: '${(d.summary.consistency4w * 100).round()}%', caption: '4 weeks', size: 100),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (d.profile != null) ...[
                          Text(label(o?.sports, d.profile!.sport), style: AppText.h3),
                          Text(label(o?.goals, d.profile!.goal), style: AppText.body.copyWith(color: scheme.muted)),
                          Text('${label(o?.experience, d.profile!.experience)} · ${d.profile!.daysPerWeek} days/week',
                              style: AppText.small.copyWith(color: scheme.muted)),
                        ] else
                          Text('Profile not completed yet', style: AppText.body.copyWith(color: scheme.muted)),
                        const SizedBox(height: 8),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          Pill('${d.summary.totalWorkouts} workouts', icon: Icons.fitness_center_rounded),
                          Pill('${d.summary.streakWeeks} wk streak', icon: Icons.local_fire_department_rounded, color: AppColors.flame),
                        ]),
                      ]),
                    ),
                  ]),
                ),
              ),
              if (d.summary.painEvents4w > 0) ...[
                const SizedBox(height: 12),
                Reveal(
                  index: idx++,
                  child: AppCard(
                    color: scheme.danger.withAlpha(24),
                    borderColor: scheme.danger.withAlpha(120),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.healing_rounded, color: scheme.danger),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('${d.summary.painEvents4w} pain flag${d.summary.painEvents4w == 1 ? '' : 's'} in the last 4 weeks. Progression is paused automatically; consider a check-in.',
                            style: AppText.body),
                      ),
                    ]),
                  ),
                ),
              ],
              if (d.ability != null) ...[
                const SectionHeader('Ability profile'),
                Reveal(
                  index: idx++,
                  child: AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label(o?.mobilityTypes, d.ability!.mobilityType), style: AppText.bodyBold),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final e in d.ability!.limitations.entries)
                          Pill('${label(o?.abilities, e.key)}: ${label(o?.abilityLevels, e.value.toString())}', color: e.value >= 2 ? scheme.success : (e.value == 1 ? scheme.warning : scheme.danger)),
                      ]),
                      if (d.ability!.painAreas.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text('Pain or sensitive areas', style: AppText.small.copyWith(color: scheme.muted)),
                        const SizedBox(height: 4),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final p in d.ability!.painAreas) Pill(label(o?.painAreas, p), color: scheme.danger, icon: Icons.healing_rounded),
                        ]),
                      ],
                    ]),
                  ),
                ),
              ],
              const SectionHeader('Weekly volume', subtitle: 'Sets per week'),
              Reveal(
                index: idx++,
                child: AppCard(
                  child: AnimatedBarChart(
                    values: weeks.map((w) => w.totalSets.toDouble()).toList(),
                    labels: weeks.map((w) => shortDate(w.weekStart).split(' ').first).toList(),
                    semanticLabel: 'Weekly sets for the last ${weeks.length} weeks',
                  ),
                ),
              ),
              if (d.plan != null) ...[
                SectionHeader('Current plan', subtitle: 'Week of ${shortDate(d.plan!.weekStart)} · v${d.plan!.version}'),
                for (final s in d.plan!.sessions)
                  Reveal(
                    index: idx++,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        onTap: () => Navigator.of(context).push(fadeRoute(SessionDetailScreen(planId: d.plan!.id, session: s, readOnly: true))),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(s.title, style: AppText.bodyBold),
                              Text('${dayName(s.dayIndex)} · ${s.exercises.length} exercises', style: AppText.small.copyWith(color: scheme.muted)),
                            ]),
                          ),
                          const Icon(Icons.chevron_right_rounded),
                        ]),
                      ),
                    ),
                  ),
              ],
              const SectionHeader('Recent workouts'),
              if (d.recent.isEmpty)
                Text('No workouts logged yet.', style: AppText.body.copyWith(color: scheme.muted))
              else
                for (final w in d.recent)
                  Reveal(
                    index: idx++,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        onTap: () => Navigator.of(context).push(fadeRoute(WorkoutDetailScreen(workout: w, readOnly: true))),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(prettyDate(w.date), style: AppText.bodyBold),
                              Text('${w.sets.length} sets · effort ${w.rpe.toStringAsFixed(w.rpe == w.rpe.roundToDouble() ? 0 : 1)}', style: AppText.small.copyWith(color: scheme.muted)),
                            ]),
                          ),
                          if (w.painFlag) Pill('Pain', color: scheme.danger, icon: Icons.healing_rounded),
                          const Icon(Icons.chevron_right_rounded),
                        ]),
                      ),
                    ),
                  ),
            ]);
          },
        ),
      ),
    );
  }
}
