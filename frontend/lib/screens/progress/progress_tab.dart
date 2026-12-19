import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../state/data_controller.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../workout/history_screen.dart';

enum _Metric { sets, tonnage, effort }

class ProgressTab extends StatefulWidget {
  const ProgressTab({super.key});

  @override
  State<ProgressTab> createState() => _ProgressTabState();
}

class _ProgressTabState extends State<ProgressTab> {
  _Metric _metric = _Metric.sets;
  int _strengthIndex = 0;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataController>();
    final s = data.summary;
    final scheme = Theme.of(context).colorScheme;

    final header = Reveal(
      child: Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 12),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: const Text('Your progress', style: AppText.h1))),
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(fadeRoute(const HistoryScreen())),
            icon: const Icon(Icons.history_rounded),
            label: const Text('History'),
          ),
        ]),
      ),
    );

    if (data.loadingProgress && s == null) {
      return PageBody(children: [header, const SkeletonList(count: 3, height: 140)]);
    }
    if (data.progressError != null && s == null) {
      return PageBody(children: [header, SizedBox(height: 340, child: ErrorState(message: data.progressError!, onRetry: data.loadSummary))]);
    }
    if (s == null || s.totalWorkouts == 0) {
      return PageBody(
        onRefresh: data.loadSummary,
        children: [
          header,
          const SizedBox(
            height: 420,
            child: EmptyState(
              icon: Icons.insights_rounded,
              title: 'Your charts start here',
              message: 'Log your first workout and you will see volume, consistency, strength trends and personal bests.',
            ),
          ),
        ],
      );
    }

    final weeks = s.weekly;
    final labels = weeks.map((w) => shortDate(w.weekStart).split(' ').first).toList();
    List<double> values;
    String unit;
    String title;
    switch (_metric) {
      case _Metric.sets:
        values = weeks.map((w) => w.totalSets.toDouble()).toList();
        unit = 'sets';
        title = 'Weekly volume (sets)';
        break;
      case _Metric.tonnage:
        values = weeks.map((w) => w.tonnage.toDouble()).toList();
        unit = 'kg';
        title = 'Weekly load lifted (kg)';
        break;
      case _Metric.effort:
        values = weeks.map((w) => w.avgRpe ?? 0).toList();
        unit = 'RPE';
        title = 'Average effort (RPE)';
        break;
    }
    final strength = s.strength.isEmpty ? null : s.strength[_strengthIndex.clamp(0, s.strength.length - 1)];
    int idx = 1;

    return PageBody(
      onRefresh: () async {
        await Future.wait<void>([data.loadSummary(), data.loadWorkouts()]);
      },
      children: [
        header,
        Reveal(
          index: idx++,
          child: AppCard(
            child: Row(children: [
              RingProgress(value: s.consistency4w, label: '${(s.consistency4w * 100).round()}%', caption: 'last 4 weeks', size: 118),
              const SizedBox(width: 18),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Consistency', style: AppText.h2),
                  const SizedBox(height: 4),
                  Text(
                    s.consistency4w >= 0.8
                        ? 'Excellent. You are showing up.'
                        : s.consistency4w >= 0.5
                            ? 'Good rhythm. Keep building.'
                            : 'Every session counts. Start small.',
                    style: AppText.body.copyWith(color: scheme.muted),
                  ),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Reveal(
          index: idx++,
          child: LayoutBuilder(builder: (context, c) {
            final tiles = [
              StatTile(label: 'Total workouts', value: s.totalWorkouts.toDouble(), icon: Icons.fitness_center_rounded),
              StatTile(label: 'Week streak', value: s.streakWeeks.toDouble(), icon: Icons.local_fire_department_rounded, color: AppColors.flame),
              StatTile(
                label: 'Pain flags (4 wks)',
                value: s.painEvents4w.toDouble(),
                icon: Icons.healing_rounded,
                color: s.painEvents4w > 0 ? scheme.danger : scheme.success,
              ),
            ];
            return Row(children: [
              for (int i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: tiles[i]),
              ],
            ]);
          }),
        ),
        if (s.painEvents4w > 0) ...[
          const SizedBox(height: 12),
          Reveal(
            index: idx++,
            child: AppCard(
              color: scheme.warning.withAlpha(24),
              borderColor: scheme.warning.withAlpha(110),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline_rounded, color: scheme.warning),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('You flagged pain recently. If it keeps happening, please speak with a physiotherapist, doctor or qualified coach.', style: AppText.body),
                ),
              ]),
            ),
          ),
        ],
        SectionHeader(title, subtitle: 'Last ${weeks.length} weeks'),
        Reveal(
          index: idx++,
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SegmentedButton<_Metric>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: _Metric.sets, label: Text('Sets')),
                  ButtonSegment(value: _Metric.tonnage, label: Text('Load')),
                  ButtonSegment(value: _Metric.effort, label: Text('Effort')),
                ],
                selected: {_metric},
                onSelectionChanged: (v) => setState(() => _metric = v.first),
              ),
              const SizedBox(height: 18),
              AnimatedBarChart(
                values: values,
                labels: labels,
                color: scheme.primary,
                valueFormat: (v) => _metric == _Metric.effort ? v.toStringAsFixed(1) : v.round().toString(),
                semanticLabel: '$title. ${[for (int i = 0; i < values.length; i++) '${labels[i]}: ${values[i].round()} $unit'].join(', ')}',
              ),
            ]),
          ),
        ),
        const SectionHeader('Strength trend', subtitle: 'Estimated one-rep max'),
        Reveal(
          index: idx++,
          child: strength == null
              ? AppCard(
                  child: Text('Log exercises with a load (kg) on at least one set to see your strength trend.',
                      style: AppText.body.copyWith(color: scheme.muted)),
                )
              : AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        for (int i = 0; i < s.strength.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(s.strength[i].name),
                            selected: i == _strengthIndex.clamp(0, s.strength.length - 1),
                            onSelected: (_) => setState(() => _strengthIndex = i),
                          ),
                        ],
                      ]),
                    ),
                    const SizedBox(height: 14),
                    if (strength.values.length < 2)
                      Text('One more session with this exercise will draw your trend line.', style: AppText.body.copyWith(color: scheme.muted))
                    else
                      AnimatedLineChart(
                        values: strength.values,
                        labels: strength.dates.map(shortDate).toList(),
                        unit: ' kg',
                        color: scheme.accent,
                        semanticLabel: 'Estimated one-rep max for ${strength.name}, from ${strength.values.first.toStringAsFixed(1)} to ${strength.values.last.toStringAsFixed(1)} kilograms',
                      ),
                  ]),
                ),
        ),
        const SectionHeader('Personal bests'),
        if (s.bests.isEmpty)
          Text('Your personal bests appear after your first logged sets.', style: AppText.body.copyWith(color: scheme.muted))
        else
          for (int i = 0; i < s.bests.length; i++)
            Reveal(
              index: idx++,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _BestTile(best: s.bests[i]),
              ),
            ),
      ],
    );
  }
}

class _BestTile extends StatelessWidget {
  const _BestTile({required this.best});
  final PersonalBest best;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = best.type == 'duration' ? formatDuration(best.value.round()) : '${formatLoad(best.value)} ${best.unit}';
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        const Icon(Icons.emoji_events_rounded, color: AppColors.flame),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(best.name, style: AppText.bodyBold),
            Text(prettyDate(best.date), style: AppText.small.copyWith(color: scheme.muted)),
          ]),
        ),
        Text(value, style: AppText.h3),
      ]),
    );
  }
}
