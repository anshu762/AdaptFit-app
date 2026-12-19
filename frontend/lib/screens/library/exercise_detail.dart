import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../state/data_controller.dart';
import '../../widgets/common.dart';

class ExerciseDetailScreen extends StatefulWidget {
  const ExerciseDetailScreen({super.key, required this.exercise});
  final Exercise exercise;

  @override
  State<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends State<ExerciseDetailScreen> {
  bool _busy = false;

  Future<void> _toggleExclude(DataController data, Exercise e, bool excluded) async {
    final ability = data.profile?.ability;
    if (ability == null) {
      showSnack(context, 'Finish your ability profile first.', error: true);
      return;
    }
    final ids = ability.excludedIds.toSet();
    excluded ? ids.remove(e.id) : ids.add(e.id);
    setState(() => _busy = true);
    try {
      await data.saveAbility({
        'mobility_type': ability.mobilityType,
        'limitations': ability.limitations,
        'pain_areas': ability.painAreas,
        'excluded_exercise_ids': ids.toList(),
      });
      if (mounted) {
        showSnack(context, excluded ? 'Exercise allowed again.' : 'Exercise excluded from future plans.');
      }
    } on ApiException catch (err) {
      if (mounted) showSnack(context, err.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataController>();
    final scheme = Theme.of(context).colorScheme;
    final e = data.exerciseById(widget.exercise.id) ?? widget.exercise;
    final options = data.options;
    final excluded = data.profile?.ability?.excludedIds.contains(e.id) ?? false;

    String abilityName(String id) => options == null ? titleCase(id) : options.labelOf(options.abilities, id);
    String levelName(int l) => options == null ? '$l' : options.labelOf(options.abilityLevels, '$l');
    String painName(String id) => options == null ? titleCase(id) : options.labelOf(options.painAreas, id);
    final equipNames = {for (final c in data.catalogue) c.slug: c.name};

    return Scaffold(
      appBar: AppBar(title: const Text('Exercise')),
      body: SafeArea(
        child: PageBody(children: [
          Reveal(
            child: AppCard(
              gradient: LinearGradient(
                colors: e.eligible ? const [AppColors.navy, AppColors.blue] : const [Color(0xFF3B4466), Color(0xFF59638C)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderColor: Colors.transparent,
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(header: true, child: Text(e.name, style: AppText.h1.copyWith(color: Colors.white))),
                const SizedBox(height: 6),
                Text('${patternLabel(e.pattern)} · ${regionLabel(e.bodyRegion)}', style: AppText.body.copyWith(color: Colors.white.withAlpha(220))),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  Pill('Level ${e.difficulty}', color: Colors.white, icon: Icons.signal_cellular_alt_rounded),
                  Pill(e.isTimed ? 'Timed' : 'Reps', color: Colors.white, icon: e.isTimed ? Icons.timer_outlined : Icons.repeat_rounded),
                  Pill(e.eligible ? 'Suits you' : 'Not for your profile', color: e.eligible ? AppColors.flame : Colors.white, filled: e.eligible, icon: e.eligible ? Icons.verified_user_rounded : Icons.lock_outline_rounded),
                ]),
              ]),
            ),
          ),
          if (!e.eligible && e.reasons.isNotEmpty) ...[
            const SizedBox(height: 12),
            Reveal(
              index: 1,
              child: AppCard(
                color: scheme.warning.withAlpha(24),
                borderColor: scheme.warning.withAlpha(110),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.info_outline_rounded, color: scheme.warning),
                    const SizedBox(width: 8),
                    const Text('Why it is not in your plans', style: AppText.h3),
                  ]),
                  const SizedBox(height: 6),
                  for (final r in e.reasons)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Padding(padding: EdgeInsets.only(top: 6, right: 8), child: Icon(Icons.circle, size: 6)),
                        Expanded(child: Text(r.text, style: AppText.body)),
                      ]),
                    ),
                ]),
              ),
            ),
          ],
          const SectionHeader('How to do it'),
          Reveal(index: 2, child: AppCard(child: Text(e.instructions, style: AppText.body))),
          const SectionHeader('You will need'),
          Reveal(
            index: 3,
            child: e.equipmentNeeded.isEmpty
                ? const Pill('No equipment', icon: Icons.check_rounded)
                : Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final q in e.equipmentNeeded) Pill(equipNames[q] ?? titleCase(q), icon: Icons.fitness_center_rounded),
                  ]),
          ),
          if (e.abilitiesRequired.isNotEmpty) ...[
            const SectionHeader('Abilities needed', subtitle: 'Minimum level for each'),
            Reveal(
              index: 4,
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final en in e.abilitiesRequired.entries)
                  Pill('${abilityName(en.key)}: ${levelName(en.value)}+', color: scheme.accent),
              ]),
            ),
          ],
          if (e.jointsLoaded.isNotEmpty) ...[
            const SectionHeader('Joints loaded', subtitle: 'Avoided if you mark them as painful'),
            Reveal(
              index: 5,
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final j in e.jointsLoaded) Pill(painName(j), color: scheme.muted),
              ]),
            ),
          ],
          const SizedBox(height: 18),
          Reveal(
            index: 6,
            child: _ReviewBadge(reviewed: e.coachReviewed),
          ),
          const SizedBox(height: 18),
          Reveal(
            index: 7,
            child: excluded
                ? PrimaryButton(
                    label: 'Allow this exercise again',
                    icon: Icons.undo_rounded,
                    loading: _busy,
                    onPressed: () => _toggleExclude(data, e, true),
                  )
                : OutlinedButton.icon(
                    onPressed: _busy ? null : () => _toggleExclude(data, e, false),
                    icon: const Icon(Icons.block_rounded),
                    label: const Text('Never include this exercise'),
                  ),
          ),
        ]),
      ),
    );
  }
}

class _ReviewBadge extends StatelessWidget {
  const _ReviewBadge({required this.reviewed});
  final bool reviewed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = reviewed ? scheme.success : scheme.warning;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(reviewed ? Icons.verified_rounded : Icons.pending_actions_rounded, color: c),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          reviewed
              ? 'Reviewed by a qualified coach.'
              : 'Awaiting coach review. Treat instructions as general guidance and stop if anything hurts.',
          style: AppText.small.copyWith(color: scheme.muted),
        ),
      ),
    ]);
  }
}
