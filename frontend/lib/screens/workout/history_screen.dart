import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../state/data_controller.dart';
import '../../widgets/common.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataController>();
    final scheme = Theme.of(context).colorScheme;
    final list = data.workouts;
    return Scaffold(
      appBar: AppBar(title: const Text('Workout history')),
      body: SafeArea(
        child: list.isEmpty
            ? const EmptyState(
                icon: Icons.history_rounded,
                title: 'No workouts yet',
                message: 'Finish a session from your plan and it will appear here.',
              )
            : PageBody(onRefresh: data.loadWorkouts, children: [
                for (int i = 0; i < list.length; i++)
                  Reveal(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _WorkoutTile(workout: list[i], scheme: scheme),
                    ),
                  ),
              ]),
      ),
    );
  }
}

class _WorkoutTile extends StatelessWidget {
  const _WorkoutTile({required this.workout, required this.scheme});
  final Workout workout;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final w = workout;
    final exerciseCount = w.sets.map((s) => s.exerciseId).toSet().length;
    return AppCard(
      onTap: () => Navigator.of(context).push(fadeRoute(WorkoutDetailScreen(workout: w))),
      semanticLabel: 'Workout on ${prettyDate(w.date)}${w.painFlag ? ', pain flagged' : ''}',
      child: Row(children: [
        Container(
          width: 56,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: scheme.softFill, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Text(shortDate(w.date).split(' ').first, style: AppText.h2.copyWith(color: scheme.primary)),
            Text(shortDate(w.date).split(' ').last.toUpperCase(), style: AppText.label.copyWith(color: scheme.muted)),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(prettyDate(w.date), style: AppText.bodyBold),
            const SizedBox(height: 2),
            Text('${w.sets.length} sets · $exerciseCount exercises · effort ${w.rpe.toStringAsFixed(w.rpe == w.rpe.roundToDouble() ? 0 : 1)}',
                style: AppText.small.copyWith(color: scheme.muted)),
          ]),
        ),
        if (w.painFlag) Pill('Pain', color: scheme.danger, icon: Icons.healing_rounded),
        const SizedBox(width: 4),
        const Icon(Icons.chevron_right_rounded),
      ]),
    );
  }
}

class WorkoutDetailScreen extends StatelessWidget {
  const WorkoutDetailScreen({super.key, required this.workout, this.readOnly = false});
  final Workout workout;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final w = workout;
    final byExercise = <int, List<SetEntry>>{};
    for (final s in w.sets) {
      byExercise.putIfAbsent(s.exerciseId, () => []).add(s);
    }

    Future<void> delete() async {
      final data = context.read<DataController>();
      final nav = Navigator.of(context);
      final ok = await confirmDialog(context,
          title: 'Delete this workout?', message: 'This removes the workout and its sets. This cannot be undone.', confirmLabel: 'Delete', danger: true);
      if (!ok) return;
      try {
        await data.deleteWorkout(w.id);
        nav.pop();
      } on ApiException catch (e) {
        if (context.mounted) showSnack(context, e.message, error: true);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(prettyDate(w.date)),
        actions: [
          if (!readOnly) IconButton(tooltip: 'Delete workout', icon: const Icon(Icons.delete_outline_rounded), onPressed: delete),
        ],
      ),
      body: SafeArea(
        child: PageBody(children: [
          Reveal(
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              Pill('Effort ${w.rpe.toStringAsFixed(w.rpe == w.rpe.roundToDouble() ? 0 : 1)}/10', icon: Icons.speed_rounded, color: scheme.accent),
              if (w.durationMin != null) Pill('${w.durationMin} min', icon: Icons.timer_outlined),
              if (w.painFlag) Pill('Pain flagged', icon: Icons.healing_rounded, color: scheme.danger),
            ]),
          ),
          if (w.notes != null && w.notes!.isNotEmpty) ...[
            const SizedBox(height: 12),
            AppCard(child: Text(w.notes!, style: AppText.body)),
          ],
          const SizedBox(height: 8),
          for (final entry in byExercise.entries)
            Reveal(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(entry.value.first.exerciseName ?? 'Exercise', style: AppText.h3),
                    const SizedBox(height: 8),
                    for (final s in entry.value)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          SizedBox(width: 56, child: Text('Set ${s.setNumber}', style: AppText.small.copyWith(color: scheme.muted))),
                          Text(_describe(s), style: AppText.bodyBold),
                        ]),
                      ),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  String _describe(SetEntry s) {
    if (s.durationSec != null && s.durationSec! > 0) return formatDuration(s.durationSec!);
    final reps = s.reps != null ? '${s.reps} reps' : '';
    final load = (s.load != null && s.load! > 0) ? '${formatLoad(s.load!)} kg × ' : '';
    return '$load$reps'.isEmpty ? 'Completed' : '$load$reps';
  }
}
