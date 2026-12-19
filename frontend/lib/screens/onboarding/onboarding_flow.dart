import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../state/data_controller.dart';
import '../../widgets/common.dart';
import 'profile_steps.dart';

/// First-run wizard: sport, goal, experience, schedule, abilities, equipment. Then builds the first plan.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  final ProfileDraft _draft = ProfileDraft();
  int _step = 0;
  bool _saving = false;
  bool _forward = true;
  bool _draftReady = false;

  static const _titles = [
    ('Pick your sport', 'We tune your plan to the demands of your sport.'),
    ('What is your goal?', 'Choose the one that matters most right now.'),
    ('Your training experience', 'This sets how much and how hard we start.'),
    ('Your schedule', 'Be realistic. Consistency beats intensity.'),
    ('Your abilities', 'This is how we keep every exercise right for you.'),
    ('Your equipment', 'We only choose exercises you can actually do.'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final data = context.read<DataController>();
      await Future.wait<void>([data.loadOptions(), data.loadCatalogue().catchError((_) {}), data.loadExercises()]);
      if (!mounted) return;
      final fresh = ProfileDraft.from(null, data.options);
      _draft.limitations = fresh.limitations;
      setState(() => _draftReady = true);
    });
  }

  bool get _canContinue {
    switch (_step) {
      case 0:
        return _draft.sport != null;
      case 1:
        return _draft.goal != null;
      case 2:
        return _draft.experience != null;
      case 4:
        return _draft.abilityValid;
      default:
        return true;
    }
  }

  void _go(int delta) {
    setState(() {
      _forward = delta > 0;
      _step = (_step + delta).clamp(0, _titles.length - 1);
    });
  }

  Future<void> _finish() async {
    final data = context.read<DataController>();
    final auth = context.read<AuthController>();
    setState(() => _saving = true);
    try {
      // Athlete profile is saved last: it marks onboarding as complete on the server.
      await data.saveAbility(_draft.abilityJson());
      await data.saveEquipment(_draft.equipmentIds.toList());
      await data.saveAthlete(_draft.athleteJson());
      await data.generatePlan();
      data.loadSummary();
      if (mounted) auth.markOnboarded();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _stepBody() {
    void changed() => setState(() {});
    switch (_step) {
      case 0:
        return SportStep(draft: _draft, onChanged: changed);
      case 1:
        return GoalStep(draft: _draft, onChanged: changed);
      case 2:
        return ExperienceStep(draft: _draft, onChanged: changed);
      case 3:
        return ScheduleStep(draft: _draft, onChanged: changed);
      case 4:
        return AbilityStep(draft: _draft, onChanged: changed);
      default:
        return EquipmentStep(draft: _draft, onChanged: changed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final last = _step == _titles.length - 1;
    final pad = pagePadding(context) + 4;
    final (title, subtitle) = _titles[_step];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0 && !_saving) _go(-1);
      },
      child: Scaffold(
        body: SafeArea(
          child: MaxWidth(
            width: 600,
            child: Column(children: [
              Padding(
                padding: EdgeInsets.fromLTRB(pad, 14, pad, 0),
                child: Row(children: [
                  if (_step > 0)
                    IconButton(onPressed: _saving ? null : () => _go(-1), tooltip: 'Back', icon: const Icon(Icons.arrow_back_rounded))
                  else
                    const SizedBox(width: 48),
                  Expanded(
                    child: Semantics(
                      label: 'Step ${_step + 1} of ${_titles.length}',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: (_step + 1) / _titles.length),
                          duration: motion(context, 350),
                          curve: Curves.easeOutCubic,
                          builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: scheme.hairline),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text('${_step + 1}/${_titles.length}', style: AppText.label.copyWith(color: scheme.muted)),
                ]),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: motion(context, 320),
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(begin: Offset(_forward ? 0.08 : -0.08, 0), end: Offset.zero).animate(anim),
                      child: child,
                    ),
                  ),
                  child: ListView(
                    key: ValueKey(_step),
                    padding: EdgeInsets.fromLTRB(pad, 18, pad, 24),
                    children: [
                      Semantics(header: true, child: Text(title, style: AppText.h1)),
                      const SizedBox(height: 4),
                      Text(subtitle, style: AppText.body.copyWith(color: scheme.muted)),
                      const SizedBox(height: 20),
                      if (_draftReady) _stepBody() else const SkeletonList(count: 4, height: 70),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(pad, 8, pad, 16),
                child: PrimaryButton(
                  label: last ? 'Build my plan' : 'Continue',
                  icon: last ? Icons.auto_awesome_rounded : Icons.arrow_forward_rounded,
                  loading: _saving,
                  onPressed: _canContinue && _draftReady ? (last ? _finish : () => _go(1)) : null,
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
