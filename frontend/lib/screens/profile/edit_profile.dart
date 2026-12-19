import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../state/data_controller.dart';
import '../../widgets/common.dart';
import '../onboarding/profile_steps.dart';

/// Hub for editing each part of the profile. Every editor reloads eligibility on save.
class EditProfileScreen extends StatelessWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataController>();
    final scheme = Theme.of(context).colorScheme;
    final p = data.profile;
    final o = data.options;
    final a = p?.athlete;
    final ab = p?.ability;

    final cards = <_EditCard>[
      _EditCard(
        icon: Icons.flag_rounded,
        title: 'Sport, goal and schedule',
        subtitle: a == null || o == null
            ? 'Not set'
            : '${o.labelOf(o.sports, a.sport)} · ${o.labelOf(o.goals, a.goal)} · ${a.daysPerWeek} days',
        editor: _StepEditor(
          title: 'Sport, goal and schedule',
          validate: (d) => d.athleteValid ? null : 'Choose a sport, goal and experience level.',
          builder: (d, changed) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Sport', style: AppText.h3),
            const SizedBox(height: 8),
            SportStep(draft: d, onChanged: changed),
            const SizedBox(height: 12),
            const Text('Goal', style: AppText.h3),
            const SizedBox(height: 8),
            GoalStep(draft: d, onChanged: changed),
            const SizedBox(height: 12),
            const Text('Experience', style: AppText.h3),
            const SizedBox(height: 8),
            ExperienceStep(draft: d, onChanged: changed),
            const SizedBox(height: 12),
            ScheduleStep(draft: d, onChanged: changed),
          ]),
          save: (data, d) => data.saveAthlete(d.athleteJson()),
        ),
      ),
      _EditCard(
        icon: Icons.accessibility_new_rounded,
        title: 'Ability profile and pain areas',
        subtitle: ab == null || o == null
            ? 'Not set'
            : '${o.labelOf(o.mobilityTypes, ab.mobilityType)}${ab.painAreas.isEmpty ? '' : ' · ${ab.painAreas.length} sensitive area${ab.painAreas.length == 1 ? '' : 's'}'}',
        editor: _StepEditor(
          title: 'Ability profile',
          validate: (d) => d.abilityValid ? null : 'Choose how you move.',
          builder: (d, changed) => AbilityStep(draft: d, onChanged: changed),
          save: (data, d) => data.saveAbility(d.abilityJson()),
        ),
      ),
      _EditCard(
        icon: Icons.fitness_center_rounded,
        title: 'Equipment',
        subtitle: p == null || p.equipment.isEmpty ? 'Bodyweight only' : '${p.equipment.length} item${p.equipment.length == 1 ? '' : 's'} selected',
        editor: _StepEditor(
          title: 'Equipment',
          builder: (d, changed) => EquipmentStep(draft: d, onChanged: changed),
          save: (data, d) => data.saveEquipment(d.equipmentIds.toList()),
        ),
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
        child: PageBody(children: [
          Text('Changes apply to your next plan. Create a new version from the Train tab to use them right away.',
              style: AppText.small.copyWith(color: scheme.muted)),
          const SizedBox(height: 14),
          for (int i = 0; i < cards.length; i++)
            Reveal(
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppCard(
                  onTap: () => Navigator.of(context).push(fadeRoute(cards[i].editor)),
                  child: Row(children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: scheme.softFill, borderRadius: BorderRadius.circular(14)),
                      child: Icon(cards[i].icon, color: scheme.primary),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(cards[i].title, style: AppText.bodyBold),
                        Text(cards[i].subtitle, style: AppText.small.copyWith(color: scheme.muted)),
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

class _EditCard {
  _EditCard({required this.icon, required this.title, required this.subtitle, required this.editor});
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget editor;
}

class _StepEditor extends StatefulWidget {
  const _StepEditor({required this.title, required this.builder, required this.save, this.validate});

  final String title;
  final Widget Function(ProfileDraft draft, VoidCallback changed) builder;
  final Future<void> Function(DataController data, ProfileDraft draft) save;
  final String? Function(ProfileDraft draft)? validate;

  @override
  State<_StepEditor> createState() => _StepEditorState();
}

class _StepEditorState extends State<_StepEditor> {
  late final ProfileDraft _draft;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final data = context.read<DataController>();
    _draft = ProfileDraft.from(data.profile, data.options);
    // Make sure catalogues are present for the editors that need them.
    if (data.catalogue.isEmpty) data.loadCatalogue().catchError((_) {});
    data.loadExercises();
  }

  Future<void> _save() async {
    final problem = widget.validate?.call(_draft);
    if (problem != null) {
      showSnack(context, problem, error: true);
      return;
    }
    final data = context.read<DataController>();
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await widget.save(data, _draft);
      nav.pop();
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
        content: const Text('Saved. Create a new plan version to apply it.'),
        action: SnackBarAction(
          label: 'Create now',
          onPressed: () async {
            try {
              await data.generatePlan();
              messenger.showSnackBar(const SnackBar(content: Text('New plan version created.')));
            } on ApiException catch (e) {
              messenger.showSnackBar(SnackBar(content: Text(e.message)));
            }
          },
        ),
      ));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: PrimaryButton(label: 'Save changes', icon: Icons.check_rounded, loading: _saving, onPressed: _save),
        ),
      ),
      body: SafeArea(
        child: PageBody(children: [widget.builder(_draft, () => setState(() {}))]),
      ),
    );
  }
}
