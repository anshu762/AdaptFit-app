import 'package:flutter/material.dart' hide Adaptation;
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../state/data_controller.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import 'plan_history.dart';
import 'session_detail.dart';

class PlanTab extends StatefulWidget {
  const PlanTab({super.key});

  @override
  State<PlanTab> createState() => _PlanTabState();
}

class _PlanTabState extends State<PlanTab> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() job, {String? success}) async {
    setState(() => _busy = true);
    try {
      await job();
      if (mounted && success != null) showSnack(context, success);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _regenerate(DataController data) async {
    final ok = await confirmDialog(
      context,
      title: 'Create a new version?',
      message: 'We will build a fresh version of this week\'s plan from your current profile. Your existing version is kept in plan history.',
      confirmLabel: 'Create',
    );
    if (!ok) return;
    await _run(() async {
      await data.generatePlan();
    }, success: 'New plan version created.');
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataController>();
    final user = context.watch<AuthController>().user;
    final scheme = Theme.of(context).colorScheme;
    final name = (user?.email ?? '').split('@').first;
    final plan = data.plan;

    final children = <Widget>[
      Reveal(
        child: Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(prettyDate(todayIso()), style: AppText.label.copyWith(color: scheme.muted)),
            const SizedBox(height: 2),
            Semantics(header: true, child: Text(name.isEmpty ? 'Your training' : 'Hi, $name', style: AppText.h1)),
          ]),
        ),
      ),
    ];

    if (data.loadingPlan && plan == null) {
      children.add(const SkeletonList(count: 3, height: 110));
    } else if (data.planError != null && plan == null) {
      children.add(SizedBox(height: 360, child: ErrorState(message: data.planError!, onRetry: data.loadPlan)));
    } else if (plan == null) {
      children.add(SizedBox(
        height: 420,
        child: EmptyState(
          icon: Icons.auto_awesome_rounded,
          title: 'Ready for your first plan?',
          message: 'We will build a week of training from your abilities, equipment and goal.',
          action: SizedBox(
            width: 260,
            child: PrimaryButton(
              label: 'Create my plan',
              icon: Icons.auto_awesome_rounded,
              loading: _busy,
              onPressed: () => _run(() async {
                await data.generatePlan();
              }),
            ),
          ),
        ),
      ));
    } else {
      children.addAll(_planBody(context, data, plan));
    }

    return PageBody(onRefresh: () async {
      await Future.wait<void>([data.loadPlan(), data.loadWorkouts()]);
    }, children: children);
  }

  List<Widget> _planBody(BuildContext context, DataController data, Plan plan) {
    final scheme = Theme.of(context).colorScheme;
    final done = data.loggedSessionIds;
    final doneCount = plan.sessions.where((s) => done.contains(s.id)).length;
    final total = plan.sessions.length;
    final isThisWeek = plan.weekStart == mondayIso();
    final isFuture = plan.weekStart.compareTo(mondayIso()) > 0;

    // Next session to do: the first unfinished one from today onwards (or the first unfinished overall).
    PlanSession? next;
    final pending = plan.sessions.where((s) => !done.contains(s.id)).toList();
    if (pending.isNotEmpty) {
      next = pending.firstWhere((s) => !isThisWeek || s.dayIndex >= todayIndex(), orElse: () => pending.first);
    }

    int idx = 0;
    final out = <Widget>[];

    out.add(Reveal(
      index: idx++,
      child: AppCard(
        gradient: const LinearGradient(colors: [AppColors.navy, AppColors.blue], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderColor: Colors.transparent,
        padding: const EdgeInsets.all(18),
        child: Row(children: [
          RingProgress(
            value: total == 0 ? 0 : doneCount / total,
            label: '$doneCount/$total',
            caption: 'sessions',
            size: 108,
            color: AppColors.flame,
            labelColor: Colors.white,
            captionColor: const Color(0xCCFFFFFF),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                isFuture ? 'Starts ${shortDate(plan.weekStart)}' : (isThisWeek ? 'This week' : 'Week of ${shortDate(plan.weekStart)}'),
                style: AppText.h2.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 4),
              Text(
                doneCount == total && total > 0 ? 'All sessions done. Great work!' : '${total - doneCount} to go',
                style: AppText.body.copyWith(color: Colors.white.withAlpha(220)),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Pill('Version ${plan.version}', color: Colors.white),
                if (plan.source == 'adapted') const Pill('Adapted', color: AppColors.flame, filled: true),
              ]),
            ]),
          ),
        ]),
      ),
    ));

    for (final w in plan.warnings) {
      out.add(const SizedBox(height: 12));
      out.add(Reveal(index: idx++, child: _Notice(icon: Icons.info_outline_rounded, color: scheme.warning, text: warningText(w))));
    }

    if (plan.adaptation != null) {
      out.add(const SizedBox(height: 12));
      out.add(Reveal(index: idx++, child: _AdaptationCard(plan.adaptation!)));
    }

    if (next != null && plan.sessions.isNotEmpty) {
      final n = next;
      out.add(const SizedBox(height: 16));
      out.add(Reveal(
        index: idx++,
        child: AppCard(
          onTap: () => _openSession(context, plan, n),
          semanticLabel: 'Up next: ${n.title}',
          borderColor: scheme.primary.withAlpha(120),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(16)),
              child: Icon(Icons.play_arrow_rounded, color: scheme.onPrimary, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('UP NEXT', style: AppText.label.copyWith(color: scheme.primary)),
                Text(n.title, style: AppText.h3),
                Text('${dayName(n.dayIndex)} · ${n.estMinutes} min · ${n.exercises.length} exercises',
                    style: AppText.small.copyWith(color: scheme.muted)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded),
          ]),
        ),
      ));
    }

    out.add(const SectionHeader('Sessions'));
    if (plan.sessions.isEmpty) {
      out.add(const _Notice(icon: Icons.info_outline_rounded, text: 'No sessions could be built. Try adding equipment or revisiting your ability profile.'));
    }
    for (final s in plan.sessions) {
      final isDone = done.contains(s.id);
      out.add(Reveal(
        index: idx++,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            onTap: () => _openSession(context, plan, s),
            semanticLabel: '${dayName(s.dayIndex)}: ${s.title}${isDone ? ', completed' : ''}',
            child: Row(children: [
              AnimatedContainer(
                duration: motion(context, 250),
                height: 48,
                width: 48,
                decoration: BoxDecoration(
                  color: isDone ? scheme.success : scheme.softFill,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: isDone
                    ? const Icon(Icons.check_rounded, color: Colors.white)
                    : Text(dayShort(s.dayIndex), style: AppText.label.copyWith(color: scheme.primary)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.title, style: AppText.bodyBold),
                  const SizedBox(height: 2),
                  Text('${dayName(s.dayIndex)} · ${s.estMinutes} min · ${s.exercises.length} exercises · ${s.totalSets} sets',
                      style: AppText.small.copyWith(color: scheme.muted)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded),
            ]),
          ),
        ),
      ));
    }

    out.add(const SectionHeader('Plan options'));
    out.add(Reveal(
      index: idx++,
      child: Column(children: [
        PrimaryButton(
          label: 'Adapt next week from my training',
          icon: Icons.auto_graph_rounded,
          loading: _busy,
          onPressed: data.workouts.isEmpty
              ? null
              : () => _run(() async {
                    await data.adaptPlan();
                  }, success: 'Next week\'s plan is ready.'),
        ),
        if (data.workouts.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Log a workout first. Your plan adapts to your effort, completion and any pain.',
                style: AppText.small.copyWith(color: scheme.muted), textAlign: TextAlign.center),
          ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : () => _regenerate(data),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('New version'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(fadeRoute(const PlanHistoryScreen())),
              icon: const Icon(Icons.history_rounded),
              label: const Text('History'),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Text('Plan generator v${plan.generatorVersion}', style: AppText.small.copyWith(color: scheme.muted)),
      ]),
    ));
    return out;
  }

  void _openSession(BuildContext context, Plan plan, PlanSession s) {
    Navigator.of(context).push(fadeRoute(SessionDetailScreen(planId: plan.id, session: s)));
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.withAlpha(24),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.withAlpha(100)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: c),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppText.body)),
      ]),
    );
  }
}

class _AdaptationCard extends StatelessWidget {
  const _AdaptationCard(this.a);
  final Adaptation a;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pain = a.needsProfessional;
    final color = pain ? scheme.danger : (a.mode == 'progress' ? scheme.success : scheme.primary);
    final icon = pain
        ? Icons.healing_rounded
        : a.mode == 'progress'
            ? Icons.trending_up_rounded
            : a.mode == 'deload'
                ? Icons.spa_rounded
                : Icons.balance_rounded;
    return AppCard(
      color: color.withAlpha(22),
      borderColor: color.withAlpha(120),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text('How this week was adapted: ${modeLabel(a.mode)}', style: AppText.h3)),
        ]),
        const SizedBox(height: 8),
        for (final r in a.reasons) Text(r, style: AppText.body),
        if (a.completion != null || a.avgRpe != null) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            if (a.completion != null) Pill('Completed ${(a.completion! * 100).round()}%', color: color),
            if (a.avgRpe != null) Pill('Avg effort ${a.avgRpe}', color: color),
          ]),
        ],
      ]),
    );
  }
}
