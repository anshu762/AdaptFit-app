import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../state/data_controller.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';

class WorkoutCompleteScreen extends StatelessWidget {
  const WorkoutCompleteScreen({super.key, required this.result, required this.sessionTitle});

  final WorkoutResult result;
  final String sessionTitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = context.read<DataController>();
    final w = result.workout;
    final pain = w.painFlag;
    final names = {for (final e in data.exercises) e.id: e.name};

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).popUntil((r) => r.isFirst);
      },
      child: Scaffold(
        body: SafeArea(
          child: PageBody(children: [
            const SizedBox(height: 8),
            Center(
              child: SizedBox(
                height: 200,
                width: 240,
                child: Stack(alignment: Alignment.center, children: [
                  if (!pain) const CelebrationBurst(size: 240),
                  Reveal(
                    child: Container(
                      padding: const EdgeInsets.all(26),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: pain ? scheme.warning : scheme.success,
                        boxShadow: [BoxShadow(color: (pain ? scheme.warning : scheme.success).withAlpha(90), blurRadius: 30, spreadRadius: 4)],
                      ),
                      child: Icon(pain ? Icons.healing_rounded : Icons.check_rounded, size: 54, color: Colors.white),
                    ),
                  ),
                ]),
              ),
            ),
            Reveal(
              index: 1,
              child: Semantics(
                header: true,
                child: Text(pain ? 'Workout saved' : 'Workout complete!', style: AppText.h1, textAlign: TextAlign.center),
              ),
            ),
            const SizedBox(height: 4),
            Reveal(index: 2, child: Text(sessionTitle, style: AppText.body.copyWith(color: scheme.muted), textAlign: TextAlign.center)),
            const SizedBox(height: 20),
            Reveal(
              index: 3,
              child: Row(children: [
                Expanded(child: StatTile(label: 'Sets logged', value: w.sets.length.toDouble(), icon: Icons.fitness_center_rounded)),
                const SizedBox(width: 12),
                Expanded(child: StatTile(label: 'Minutes', value: (w.durationMin ?? 0).toDouble(), icon: Icons.timer_outlined, color: scheme.accent)),
                const SizedBox(width: 12),
                Expanded(child: StatTile(label: 'Effort', value: w.rpe, decimals: w.rpe == w.rpe.roundToDouble() ? 0 : 1, icon: Icons.speed_rounded, color: scheme.success)),
              ]),
            ),
            if (result.advice != null) ...[
              const SizedBox(height: 16),
              Reveal(
                index: 4,
                child: AppCard(
                  color: scheme.danger.withAlpha(24),
                  borderColor: scheme.danger.withAlpha(130),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.local_hospital_rounded, color: scheme.danger),
                    const SizedBox(width: 12),
                    Expanded(child: Text(result.advice!, style: AppText.body)),
                  ]),
                ),
              ),
            ],
            if (result.personalBests.isNotEmpty) ...[
              const SectionHeader('New personal bests'),
              for (int i = 0; i < result.personalBests.length; i++)
                Reveal(
                  index: 5 + i,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      child: Row(children: [
                        const Icon(Icons.emoji_events_rounded, color: AppColors.flame),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            names[result.personalBests[i]['exercise_id']] ?? 'Exercise',
                            style: AppText.bodyBold,
                          ),
                        ),
                        Text('${formatLoad((result.personalBests[i]['load'] as num).toDouble())} kg', style: AppText.h3),
                      ]),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Back to training',
              icon: Icons.home_rounded,
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            ),
          ]),
        ),
      ),
    );
  }
}
