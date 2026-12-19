import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../state/data_controller.dart';
import '../../widgets/common.dart';
import 'session_detail.dart';

/// Every plan version ever generated. Plans are never overwritten, so this is the full record.
class PlanHistoryScreen extends StatefulWidget {
  const PlanHistoryScreen({super.key});

  @override
  State<PlanHistoryScreen> createState() => _PlanHistoryScreenState();
}

class _PlanHistoryScreenState extends State<PlanHistoryScreen> {
  late Future<List<Map<String, dynamic>>> _future = context.read<DataController>().listPlans();

  String _sourceLabel(String s) {
    switch (s) {
      case 'adapted':
        return 'Adapted from training';
      case 'regenerated':
        return 'New version';
      default:
        return 'Generated';
    }
  }

  Future<void> _open(int id) async {
    try {
      final plan = await context.read<DataController>().fetchPlan(id);
      if (!mounted) return;
      Navigator.of(context).push(fadeRoute(_PlanViewScreen(plan: plan)));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Plan history')),
      body: SafeArea(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const PageBody(children: [SkeletonList(count: 4, height: 80)]);
            }
            if (snap.hasError) {
              return ErrorState(
                message: snap.error is ApiException ? (snap.error as ApiException).message : 'Could not load history.',
                onRetry: () => setState(() => _future = context.read<DataController>().listPlans()),
              );
            }
            final plans = snap.data ?? [];
            if (plans.isEmpty) {
              return const EmptyState(icon: Icons.history_rounded, title: 'No plans yet', message: 'Your plan versions will appear here.');
            }
            return PageBody(children: [
              Text('Older versions are kept so you can always look back.', style: AppText.small.copyWith(color: scheme.muted)),
              const SizedBox(height: 12),
              for (int i = 0; i < plans.length; i++)
                Reveal(
                  index: i,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      onTap: () => _open(plans[i]['id'] as int),
                      child: Row(children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: scheme.softFill, borderRadius: BorderRadius.circular(14)),
                          child: Icon(plans[i]['source'] == 'adapted' ? Icons.auto_graph_rounded : Icons.event_note_rounded, color: scheme.primary),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Week of ${shortDate(plans[i]['week_start'].toString())} · v${plans[i]['version']}', style: AppText.bodyBold),
                            Text('${_sourceLabel(plans[i]['source'].toString())} · generator ${plans[i]['generator_version']}',
                                style: AppText.small.copyWith(color: scheme.muted)),
                          ]),
                        ),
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

class _PlanViewScreen extends StatelessWidget {
  const _PlanViewScreen({required this.plan});
  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('Week of ${shortDate(plan.weekStart)} · v${plan.version}')),
      body: SafeArea(
        child: PageBody(children: [
          if (plan.adaptation != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Adapted: ${modeLabel(plan.adaptation!.mode)}', style: AppText.h3),
                  const SizedBox(height: 4),
                  for (final r in plan.adaptation!.reasons) Text(r, style: AppText.body),
                ]),
              ),
            ),
          for (int i = 0; i < plan.sessions.length; i++)
            Reveal(
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  onTap: () => Navigator.of(context).push(fadeRoute(SessionDetailScreen(planId: plan.id, session: plan.sessions[i], readOnly: true))),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(plan.sessions[i].title, style: AppText.bodyBold),
                        Text('${dayName(plan.sessions[i].dayIndex)} · ${plan.sessions[i].exercises.length} exercises',
                            style: AppText.small.copyWith(color: scheme.muted)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
