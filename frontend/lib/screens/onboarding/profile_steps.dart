import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../state/data_controller.dart';
import '../../widgets/common.dart';

/// Mutable form state shared by the onboarding wizard and the profile editors.
class ProfileDraft {
  String? sport;
  String? goal;
  String? experience;
  int days = 3;
  int minutes = 45;
  String? mobilityType;
  Map<String, int> limitations = {};
  Set<String> pain = {};
  Set<int> excluded = {};
  Set<int> equipmentIds = {};

  ProfileDraft();

  factory ProfileDraft.from(ProfileData? p, Options? options) {
    final d = ProfileDraft();
    // Conservative default: "Limited" until the athlete says otherwise.
    for (final a in options?.abilities ?? <Choice>[]) {
      d.limitations[a.id] = 1;
    }
    if (p == null) return d;
    final a = p.athlete;
    if (a != null) {
      d.sport = a.sport;
      d.goal = a.goal;
      d.experience = a.experience;
      d.days = a.daysPerWeek;
      d.minutes = a.sessionMinutes;
    }
    final ab = p.ability;
    if (ab != null) {
      d.mobilityType = ab.mobilityType;
      d.limitations.addAll(ab.limitations);
      d.pain = ab.painAreas.toSet();
      d.excluded = ab.excludedIds.toSet();
    }
    d.equipmentIds = p.equipment.map((e) => e.id).toSet();
    return d;
  }

  bool get athleteValid => sport != null && goal != null && experience != null;
  bool get abilityValid => mobilityType != null;

  Map<String, dynamic> athleteJson() => {
        'sport': sport,
        'goal': goal,
        'experience': experience,
        'days_per_week': days,
        'session_minutes': minutes,
      };

  Map<String, dynamic> abilityJson() => {
        'mobility_type': mobilityType,
        'limitations': limitations,
        'pain_areas': pain.toList(),
        'excluded_exercise_ids': excluded.toList(),
      };
}

/// Tappable option card used for single-choice questions.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({super.key, required this.title, required this.selected, required this.onTap, this.subtitle, this.icon});

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      label: title,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Pressable(
          onTap: onTap,
          radius: 18,
          child: AnimatedContainer(
            duration: motion(context, 200),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selected ? scheme.softFill : scheme.cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected ? scheme.primary : scheme.hairline, width: selected ? 2 : 1),
            ),
            child: Row(children: [
              if (icon != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: selected ? scheme.primary : scheme.softFill,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, size: 22, color: selected ? scheme.onPrimary : scheme.primary),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: AppText.bodyBold),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(subtitle!, style: AppText.small.copyWith(color: scheme.muted)),
                    ),
                ]),
              ),
              AnimatedSwitcher(
                duration: motion(context, 180),
                child: selected
                    ? Icon(Icons.check_circle_rounded, key: const ValueKey('on'), color: scheme.primary)
                    : Icon(Icons.circle_outlined, key: const ValueKey('off'), color: scheme.hairline),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

const _goalIcons = {
  'strength': Icons.fitness_center_rounded,
  'power': Icons.bolt_rounded,
  'endurance': Icons.favorite_rounded,
  'muscle_gain': Icons.trending_up_rounded,
  'general_fitness': Icons.self_improvement_rounded,
  'mobility': Icons.accessibility_new_rounded,
};

const _sportIcons = {
  'wheelchair_basketball': Icons.sports_basketball_rounded,
  'general_fitness': Icons.emoji_events_rounded,
};

const _mobilityIcons = {
  'wheelchair_user': Icons.accessible_rounded,
  'ambulatory_with_aid': Icons.elderly_rounded,
  'lower_limb_amputee': Icons.directions_walk_rounded,
  'upper_limb_difference': Icons.back_hand_rounded,
  'visual_impairment': Icons.visibility_rounded,
  'other': Icons.person_rounded,
};

class _OptionsGate extends StatelessWidget {
  const _OptionsGate({required this.builder});
  final Widget Function(Options o) builder;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataController>();
    final o = data.options;
    if (o == null) {
      return Column(children: [
        const SkeletonList(count: 4, height: 70),
        TextButton.icon(onPressed: data.loadOptions, icon: const Icon(Icons.refresh_rounded), label: const Text('Retry')),
      ]);
    }
    return builder(o);
  }
}

class SportStep extends StatelessWidget {
  const SportStep({super.key, required this.draft, required this.onChanged});
  final ProfileDraft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => _OptionsGate(
        builder: (o) => Column(children: [
          for (final s in o.sports)
            ChoiceCard(
              title: s.label,
              icon: _sportIcons[s.id] ?? Icons.sports_rounded,
              selected: draft.sport == s.id,
              onTap: () {
                draft.sport = s.id;
                onChanged();
              },
            ),
        ]),
      );
}

class GoalStep extends StatelessWidget {
  const GoalStep({super.key, required this.draft, required this.onChanged});
  final ProfileDraft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => _OptionsGate(
        builder: (o) => Column(children: [
          for (final g in o.goals)
            ChoiceCard(
              title: g.label,
              subtitle: g.hint,
              icon: _goalIcons[g.id] ?? Icons.flag_rounded,
              selected: draft.goal == g.id,
              onTap: () {
                draft.goal = g.id;
                onChanged();
              },
            ),
        ]),
      );
}

class ExperienceStep extends StatelessWidget {
  const ExperienceStep({super.key, required this.draft, required this.onChanged});
  final ProfileDraft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => _OptionsGate(
        builder: (o) => Column(children: [
          for (final e in o.experience)
            ChoiceCard(
              title: e.label,
              subtitle: e.hint,
              icon: e.id == 'beginner'
                  ? Icons.looks_one_rounded
                  : e.id == 'intermediate'
                      ? Icons.looks_two_rounded
                      : Icons.looks_3_rounded,
              selected: draft.experience == e.id,
              onTap: () {
                draft.experience = e.id;
                onChanged();
              },
            ),
        ]),
      );
}

class ScheduleStep extends StatelessWidget {
  const ScheduleStep({super.key, required this.draft, required this.onChanged});
  final ProfileDraft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const lengths = [20, 30, 45, 60, 75, 90];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Training days per week', style: AppText.h3),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (int d = 1; d <= 6; d++)
          Semantics(
            selected: draft.days == d,
            button: true,
            label: '$d days per week',
            child: Pressable(
              radius: 99,
              onTap: () {
                draft.days = d;
                onChanged();
              },
              child: AnimatedContainer(
                duration: motion(context, 200),
                height: 54,
                width: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: draft.days == d ? scheme.primary : scheme.cardColor,
                  border: Border.all(color: draft.days == d ? scheme.primary : scheme.hairline, width: 1.5),
                ),
                child: Text('$d', style: AppText.h3.copyWith(color: draft.days == d ? scheme.onPrimary : null)),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 8),
      Text('We always include rest days.', style: AppText.small.copyWith(color: scheme.muted)),
      const SizedBox(height: 24),
      const Text('Session length', style: AppText.h3),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final m in lengths)
          ChoiceChip(
            label: Text('$m min'),
            selected: draft.minutes == m,
            onSelected: (_) {
              draft.minutes = m;
              onChanged();
            },
          ),
      ]),
    ]);
  }
}

class AbilityStep extends StatelessWidget {
  const AbilityStep({super.key, required this.draft, required this.onChanged, this.showExclusions = true, this.simple = false});
  final ProfileDraft draft;
  final VoidCallback onChanged;
  final bool showExclusions;

  /// First-run mode: only ask how the athlete moves. Ranges, pain areas and exclusions use safe
  /// defaults and can be refined later in Profile.
  final bool simple;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _OptionsGate(builder: (o) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('How do you move?', style: AppText.h3),
        const SizedBox(height: 10),
        for (final m in o.mobilityTypes)
          ChoiceCard(
            title: m.label,
            icon: _mobilityIcons[m.id] ?? Icons.person_rounded,
            selected: draft.mobilityType == m.id,
            onTap: () {
              draft.mobilityType = m.id;
              onChanged();
            },
          ),
        if (!simple) ...[
        const SizedBox(height: 14),
        const Text('Functional range', style: AppText.h3),
        const SizedBox(height: 4),
        Text(
          'Choose what you can do reliably today. Honest answers keep your plan safe, and you can change them any time.',
          style: AppText.small.copyWith(color: scheme.muted),
        ),
        const SizedBox(height: 10),
        for (final a in o.abilities)
          _AbilitySlider(
            label: a.label,
            level: draft.limitations[a.id] ?? 1,
            levelLabel: o.labelOf(o.abilityLevels, (draft.limitations[a.id] ?? 1).toString()),
            onChanged: (v) {
              draft.limitations[a.id] = v;
              onChanged();
            },
          ),
        const SizedBox(height: 14),
        const Text('Pain or sensitive areas', style: AppText.h3),
        const SizedBox(height: 4),
        Text('We will avoid exercises that load these.', style: AppText.small.copyWith(color: scheme.muted)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in o.painAreas)
            FilterChip(
              label: Text(p.label),
              selected: draft.pain.contains(p.id),
              onSelected: (v) {
                v ? draft.pain.add(p.id) : draft.pain.remove(p.id);
                onChanged();
              },
            ),
        ]),
        if (showExclusions) ...[
          const SizedBox(height: 18),
          AppCard(
            onTap: () async {
              final res = await Navigator.of(context).push<Set<int>>(fadeRoute(ExclusionPicker(initial: draft.excluded)));
              if (res != null) {
                draft.excluded = res;
                onChanged();
              }
            },
            child: Row(children: [
              Icon(Icons.block_rounded, color: scheme.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Exercises I never want', style: AppText.bodyBold),
                  Text(
                    draft.excluded.isEmpty ? 'None excluded' : '${draft.excluded.length} excluded',
                    style: AppText.small.copyWith(color: scheme.muted),
                  ),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded),
            ]),
          ),
        ],
        ],
      ]);
    });
  }
}

class _AbilitySlider extends StatelessWidget {
  const _AbilitySlider({required this.label, required this.level, required this.levelLabel, required this.onChanged});

  final String label;
  final int level;
  final String levelLabel;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(label, style: AppText.bodyBold)),
            Pill(levelLabel, color: level >= 2 ? scheme.success : (level == 1 ? scheme.warning : scheme.danger)),
          ]),
          Slider(
            value: level.toDouble(),
            min: 0,
            max: 3,
            divisions: 3,
            label: levelLabel,
            semanticFormatterCallback: (v) => '$label: $levelLabel',
            onChanged: (v) => onChanged(v.round()),
          ),
        ]),
      ),
    );
  }
}

class EquipmentStep extends StatelessWidget {
  const EquipmentStep({super.key, required this.draft, required this.onChanged});
  final ProfileDraft draft;
  final VoidCallback onChanged;

  Future<void> _addCustom(BuildContext context) async {
    final data = context.read<DataController>();
    final result = await showDialog<_CustomEquipment>(
      context: context,
      builder: (ctx) => _AddEquipmentDialog(catalogue: data.catalogue.where((e) => !e.isCustom).toList()),
    );
    if (result == null || !context.mounted) return;
    try {
      final item = await data.addCustomEquipment(result.name, result.worksLike);
      draft.equipmentIds.add(item.id);
      onChanged();
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataController>();
    final scheme = Theme.of(context).colorScheme;
    if (data.catalogue.isEmpty) {
      return Column(children: [
        const SkeletonList(count: 3, height: 56),
        TextButton.icon(onPressed: data.loadCatalogue, icon: const Icon(Icons.refresh_rounded), label: const Text('Retry')),
      ]);
    }
    final standard = data.catalogue.where((e) => !e.isCustom).toList();
    final custom = data.catalogue.where((e) => e.isCustom).toList();
    Widget chip(EquipmentItem e) => FilterChip(
          label: Text(e.name),
          selected: draft.equipmentIds.contains(e.id),
          onSelected: (v) {
            v ? draft.equipmentIds.add(e.id) : draft.equipmentIds.remove(e.id);
            onChanged();
          },
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Tap everything you can use. No equipment? That is fine: we will build bodyweight sessions.',
          style: AppText.small.copyWith(color: scheme.muted)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final e in standard) chip(e)]),
      if (custom.isNotEmpty) ...[
        const SizedBox(height: 16),
        const Text('Your own', style: AppText.h3),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final e in custom) chip(e)]),
      ],
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: () => _addCustom(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add my own equipment'),
      ),
    ]);
  }
}

class _CustomEquipment {
  _CustomEquipment(this.name, this.worksLike);
  final String name;
  final String? worksLike;
}

class _AddEquipmentDialog extends StatefulWidget {
  const _AddEquipmentDialog({required this.catalogue});
  final List<EquipmentItem> catalogue;

  @override
  State<_AddEquipmentDialog> createState() => _AddEquipmentDialogState();
}

class _AddEquipmentDialogState extends State<_AddEquipmentDialog> {
  final _name = TextEditingController();
  String? _worksLike;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add equipment'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: 'Name', errorText: _error),
          ),
          const SizedBox(height: 16),
          const Text('Works like (optional)', style: AppText.bodyBold),
          const SizedBox(height: 4),
          const Text('Pick the catalogue item it can replace so we can use it in your plan.', style: AppText.small),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final e in widget.catalogue)
              ChoiceChip(
                label: Text(e.name),
                selected: _worksLike == e.slug,
                onSelected: (v) => setState(() => _worksLike = v ? e.slug : null),
              ),
          ]),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(80, 44)),
          onPressed: () {
            final n = _name.text.trim();
            if (n.length < 2) {
              setState(() => _error = 'Enter a name');
              return;
            }
            Navigator.pop(context, _CustomEquipment(n, _worksLike));
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

/// Full-screen picker for exercises the athlete never wants in a plan.
class ExclusionPicker extends StatefulWidget {
  const ExclusionPicker({super.key, required this.initial});
  final Set<int> initial;

  @override
  State<ExclusionPicker> createState() => _ExclusionPickerState();
}

class _ExclusionPickerState extends State<ExclusionPicker> {
  late final Set<int> _selected = {...widget.initial};
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<DataController>().loadExercises();
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataController>();
    final scheme = Theme.of(context).colorScheme;
    final list = data.exercises.where((e) => e.name.toLowerCase().contains(_query.toLowerCase())).toList();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_selected);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Exclude exercises'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Done',
            onPressed: () => Navigator.of(context).pop(_selected),
          ),
        ),
        body: SafeArea(
          child: MaxWidth(
            child: Column(children: [
              Padding(
                padding: EdgeInsets.fromLTRB(pagePadding(context), 4, pagePadding(context), 8),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Search exercises',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: scheme.cardColor,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: scheme.hairline)),
                  ),
                ),
              ),
              Expanded(
                child: data.exercises.isEmpty
                    ? Padding(padding: EdgeInsets.all(pagePadding(context)), child: const SkeletonList(count: 6, height: 60))
                    : ListView.builder(
                        padding: EdgeInsets.symmetric(horizontal: pagePadding(context)),
                        itemCount: list.length,
                        itemBuilder: (context, i) {
                          final e = list[i];
                          final on = _selected.contains(e.id);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: AppCard(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                              child: SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(e.name, style: AppText.bodyBold),
                                subtitle: Text(patternLabel(e.pattern), style: AppText.small),
                                value: on,
                                onChanged: (v) => setState(() => v ? _selected.add(e.id) : _selected.remove(e.id)),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
