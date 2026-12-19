import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../state/data_controller.dart';
import '../../widgets/common.dart';
import '../library/exercise_detail.dart';
import '../workout/workout_screen.dart';

String prescription(PlanExercise e) {
  final amount = e.isTimed ? formatDuration(e.durationSec ?? 30) : '${e.reps ?? 10} reps';
  final load = e.targetLoad != null ? ' @ ${formatLoad(e.targetLoad!)} kg' : '';
  return '${e.sets} × $amount$load';
}

class SessionDetailScreen extends StatelessWidget {
  const SessionDetailScreen({super.key, required this.planId, required this.session, this.readOnly = false});

  final int planId;
  final PlanSession session;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataController>();
    final scheme = Theme.of(context).colorScheme;
    // Use the live copy so substitutions show immediately.
    PlanSession s = session;
    final live = data.plan;
    if (!readOnly && live != null && live.id == planId) {
      for (final x in live.sessions) {
        if (x.id == session.id) s = x;
      }
    }
    final done = data.loggedSessionIds.contains(s.id);

    return Scaffold(
      appBar: AppBar(title: Text(s.title)),
      bottomNavigationBar: readOnly
          ? null
          : SafeArea(
              child: MaxWidth(
                shrinkHeight: true,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(pagePadding(context), 8, pagePadding(context), 12),
                  child: PrimaryButton(
                    label: done ? 'Log this session again' : 'Start workout',
                    icon: Icons.play_arrow_rounded,
                    onPressed: s.exercises.isEmpty
                        ? null
                        : () => Navigator.of(context).push(fadeRoute(WorkoutScreen(session: s))),
                  ),
                ),
              ),
            ),
      body: SafeArea(
        child: PageBody(children: [
          Reveal(
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              Pill(dayName(s.dayIndex), icon: Icons.calendar_today_rounded),
              Pill('${s.estMinutes} min', icon: Icons.timer_outlined),
              Pill('${s.exercises.length} exercises', icon: Icons.format_list_numbered_rounded),
              if (done) Pill('Completed', icon: Icons.check_circle_rounded, color: scheme.success),
            ]),
          ),
          const SizedBox(height: 14),
          for (int i = 0; i < s.exercises.length; i++)
            Reveal(
              index: i + 1,
              child: _ExerciseCard(planId: planId, exercise: s.exercises[i], index: i, canSwap: !readOnly),
            ),
          const SizedBox(height: 8),
          Text(
            'Effort scale (RPE): 1 is very easy, 10 is all-out. Aim for the target shown and stop if anything hurts.',
            style: AppText.small.copyWith(color: scheme.muted),
          ),
        ]),
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({required this.planId, required this.exercise, required this.index, required this.canSwap});

  final int planId;
  final PlanExercise exercise;
  final int index;
  final bool canSwap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final e = exercise;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: () {
          final full = context.read<DataController>().exerciseById(e.exerciseId);
          if (full != null) Navigator.of(context).push(fadeRoute(ExerciseDetailScreen(exercise: full)));
        },
        semanticLabel: '${e.name}, ${prescription(e)}',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              height: 34,
              width: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: scheme.softFill, borderRadius: BorderRadius.circular(11)),
              child: Text('${index + 1}', style: AppText.bodyBold.copyWith(color: scheme.primary)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(e.name, style: AppText.h3)),
            if (canSwap)
              IconButton(
                tooltip: 'Swap exercise',
                icon: const Icon(Icons.swap_horiz_rounded),
                onPressed: () => _swap(context),
              ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            Pill(prescription(e), icon: Icons.repeat_rounded),
            Pill('Effort ${e.targetRpe.toStringAsFixed(e.targetRpe == e.targetRpe.roundToDouble() ? 0 : 1)}/10', color: scheme.accent, icon: Icons.speed_rounded),
            Pill('Rest ${formatDuration(e.restSec)}', color: scheme.muted, icon: Icons.hourglass_bottom_rounded),
            Pill(patternLabel(e.pattern), color: scheme.muted),
          ]),
          if (e.notes != null && e.notes!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.tips_and_updates_outlined, size: 16, color: scheme.muted),
              const SizedBox(width: 6),
              Expanded(child: Text(e.notes!, style: AppText.small.copyWith(color: scheme.muted))),
            ]),
          ],
        ]),
      ),
    );
  }

  Future<void> _swap(BuildContext context) async {
    final data = context.read<DataController>();
    final picked = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _SwapSheet(planId: planId, exercise: exercise),
    );
    if (picked == null || !context.mounted) return;
    try {
      await data.substitute(planId, exercise.id, picked.id);
      if (context.mounted) showSnack(context, 'Swapped to ${picked.name}.');
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }
}

class _SwapSheet extends StatefulWidget {
  const _SwapSheet({required this.planId, required this.exercise});
  final int planId;
  final PlanExercise exercise;

  @override
  State<_SwapSheet> createState() => _SwapSheetState();
}

class _SwapSheetState extends State<_SwapSheet> {
  late Future<List<Exercise>> _future =
      context.read<DataController>().alternatives(widget.planId, widget.exercise.id);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      maxChildSize: 0.92,
      minChildSize: 0.4,
      builder: (context, controller) => FutureBuilder<List<Exercise>>(
        future: _future,
        builder: (context, snap) {
          Widget content;
          if (snap.connectionState != ConnectionState.done) {
            content = const SkeletonList(count: 4, height: 72);
          } else if (snap.hasError) {
            content = ErrorState(
              message: snap.error is ApiException ? (snap.error as ApiException).message : 'Could not load alternatives.',
              onRetry: () => setState(() {
                _future = context.read<DataController>().alternatives(widget.planId, widget.exercise.id);
              }),
            );
          } else if (snap.data!.isEmpty) {
            content = const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'No safe alternatives',
              message: 'Nothing else fits your abilities, pain areas and equipment for this slot. Adding equipment unlocks more options.',
            );
          } else {
            content = Column(children: [
              for (final a in snap.data!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    onTap: () => Navigator.of(context).pop(a),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(a.name, style: AppText.bodyBold),
                          const SizedBox(height: 2),
                          Text('${patternLabel(a.pattern)} · ${regionLabel(a.bodyRegion)}', style: AppText.small.copyWith(color: scheme.muted)),
                        ]),
                      ),
                      const Icon(Icons.swap_horiz_rounded),
                    ]),
                  ),
                ),
            ]);
          }
          return ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text('Swap "${widget.exercise.name}"', style: AppText.h2),
              const SizedBox(height: 4),
              Text('Only exercises that suit your profile are shown.', style: AppText.small.copyWith(color: scheme.muted)),
              const SizedBox(height: 14),
              content,
            ],
          );
        },
      ),
    );
  }
}
