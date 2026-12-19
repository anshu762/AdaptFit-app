import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../state/data_controller.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../plan/session_detail.dart' show prescription;
import 'workout_complete.dart';

class _SetRow {
  _SetRow({String load = '', String reps = '', String dur = ''})
      : load = TextEditingController(text: load),
        reps = TextEditingController(text: reps),
        dur = TextEditingController(text: dur);

  final TextEditingController load;
  final TextEditingController reps;
  final TextEditingController dur;
  bool done = false;

  void dispose() {
    load.dispose();
    reps.dispose();
    dur.dispose();
  }
}

class _ExState {
  _ExState(this.pe) {
    for (int i = 0; i < pe.sets; i++) {
      sets.add(_SetRow(
        load: pe.targetLoad != null ? formatLoad(pe.targetLoad!) : '',
        reps: pe.reps?.toString() ?? '',
        dur: pe.durationSec?.toString() ?? '',
      ));
    }
  }

  final PlanExercise pe;
  final List<_SetRow> sets = [];
}

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key, required this.session});
  final PlanSession session;

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  late final List<_ExState> _items = widget.session.exercises.map(_ExState.new).toList();
  final DateTime _started = DateTime.now();
  Timer? _restTimer;
  int _rest = 0;
  bool _submitting = false;

  int get _totalSets => _items.fold(0, (t, e) => t + e.sets.length);
  int get _doneSets => _items.fold(0, (t, e) => t + e.sets.where((s) => s.done).length);

  @override
  void dispose() {
    _restTimer?.cancel();
    for (final e in _items) {
      for (final s in e.sets) {
        s.dispose();
      }
    }
    super.dispose();
  }

  void _startRest(int seconds) {
    _restTimer?.cancel();
    setState(() => _rest = seconds);
    _restTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_rest <= 1) {
        t.cancel();
        HapticFeedback.mediumImpact();
        setState(() => _rest = 0);
      } else {
        setState(() => _rest -= 1);
      }
    });
  }

  void _skipRest() {
    _restTimer?.cancel();
    setState(() => _rest = 0);
  }

  void _toggleDone(_ExState ex, _SetRow row, bool value) {
    setState(() => row.done = value);
    if (value) {
      HapticFeedback.selectionClick();
      _startRest(ex.pe.restSec);
    }
  }

  Future<void> _timedSet(_ExState ex, _SetRow row) async {
    final seconds = int.tryParse(row.dur.text) ?? ex.pe.durationSec ?? 30;
    final finished = await showModalBottomSheet<bool>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => _TimerSheet(title: ex.pe.name, seconds: seconds),
    );
    if (finished == true && mounted) {
      row.dur.text = seconds.toString();
      _toggleDone(ex, row, true);
    }
  }

  Future<bool> _confirmLeave() async {
    if (_doneSets == 0) return true;
    return confirmDialog(
      context,
      title: 'Leave this workout?',
      message: 'You have $_doneSets logged ${_doneSets == 1 ? 'set' : 'sets'} that are not saved yet.',
      confirmLabel: 'Discard',
      danger: true,
    );
  }

  Future<void> _finish() async {
    if (_doneSets == 0) {
      showSnack(context, 'Tick off at least one set to log this workout.', error: true);
      return;
    }
    final result = await showModalBottomSheet<_FinishResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _FinishSheet(),
    );
    if (result == null || !mounted) return;

    final sets = <Map<String, dynamic>>[];
    for (final ex in _items) {
      int n = 0;
      for (final row in ex.sets) {
        if (!row.done) continue;
        n += 1;
        sets.add({
          'exercise_id': ex.pe.exerciseId,
          'planned_exercise_id': ex.pe.id,
          'set_number': n,
          'reps': ex.pe.isTimed ? null : int.tryParse(row.reps.text.trim()),
          'load': ex.pe.isTimed ? null : double.tryParse(row.load.text.trim().replaceAll(',', '.')),
          'duration_sec': ex.pe.isTimed ? int.tryParse(row.dur.text.trim()) : null,
        });
      }
    }

    final data = context.read<DataController>();
    final nav = Navigator.of(context);
    setState(() => _submitting = true);
    try {
      final minutes = DateTime.now().difference(_started).inMinutes.clamp(1, 600);
      final res = await data.submitWorkout({
        'session_id': widget.session.id,
        'date': todayIso(),
        'rpe': result.rpe,
        'pain_flag': result.pain,
        'notes': result.notes.isEmpty ? null : result.notes,
        'duration_min': minutes,
        'sets': sets,
      });
      nav.pushReplacement(fadeRoute(WorkoutCompleteScreen(result: res, sessionTitle: widget.session.title)));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = _totalSets == 0 ? 0.0 : _doneSets / _totalSets;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmLeave()) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.session.title),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Leave workout',
            onPressed: () async {
              final nav = Navigator.of(context);
              if (await _confirmLeave()) nav.pop();
            },
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: progress),
              duration: motion(context, 350),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 6, backgroundColor: scheme.hairline),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: MaxWidth(
            shrinkHeight: true,
            child: Padding(
              padding: EdgeInsets.fromLTRB(pagePadding(context), 8, pagePadding(context), 12),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                AnimatedSize(
                  duration: motion(context, 220),
                  child: _rest == 0
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Semantics(
                            liveRegion: true,
                            label: 'Rest ${clock(_rest)} remaining',
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(color: scheme.softFill, borderRadius: BorderRadius.circular(16)),
                              child: Row(children: [
                                Icon(Icons.hourglass_bottom_rounded, color: scheme.primary),
                                const SizedBox(width: 10),
                                Text('Rest  ${clock(_rest)}', style: AppText.h3),
                                const Spacer(),
                                TextButton(onPressed: _skipRest, child: const Text('Skip')),
                              ]),
                            ),
                          ),
                        ),
                ),
                PrimaryButton(
                  label: 'Finish workout · $_doneSets/$_totalSets sets',
                  icon: Icons.flag_rounded,
                  loading: _submitting,
                  onPressed: _finish,
                ),
              ]),
            ),
          ),
        ),
        body: SafeArea(
          child: PageBody(
            bottom: 16,
            children: [
              for (int i = 0; i < _items.length; i++)
                Reveal(
                  index: i,
                  child: _ExerciseBlock(
                    state: _items[i],
                    onChanged: () => setState(() {}),
                    onToggle: (row, v) => _toggleDone(_items[i], row, v),
                    onTimer: (row) => _timedSet(_items[i], row),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExerciseBlock extends StatelessWidget {
  const _ExerciseBlock({required this.state, required this.onChanged, required this.onToggle, required this.onTimer});

  final _ExState state;
  final VoidCallback onChanged;
  final void Function(_SetRow row, bool value) onToggle;
  final void Function(_SetRow row) onTimer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pe = state.pe;
    final allDone = state.sets.isNotEmpty && state.sets.every((s) => s.done);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        borderColor: allDone ? scheme.success : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(pe.name, style: AppText.h3)),
            if (allDone) Icon(Icons.check_circle_rounded, color: scheme.success),
          ]),
          const SizedBox(height: 4),
          Text('Target: ${prescription(pe)} · effort ${pe.targetRpe.round()}/10', style: AppText.small.copyWith(color: scheme.muted)),
          if (pe.notes != null && pe.notes!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(pe.notes!, style: AppText.small.copyWith(color: scheme.muted)),
            ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              title: Text('How to', style: AppText.small.copyWith(color: scheme.primary, fontWeight: FontWeight.w700)),
              children: [Align(alignment: Alignment.centerLeft, child: Text(pe.instructions, style: AppText.small))],
            ),
          ),
          for (int i = 0; i < state.sets.length; i++) _SetLine(index: i, row: state.sets[i], timed: pe.isTimed, onToggle: (v) => onToggle(state.sets[i], v), onTimer: () => onTimer(state.sets[i])),
          const SizedBox(height: 6),
          Row(children: [
            TextButton.icon(
              onPressed: () {
                final last = state.sets.isEmpty ? null : state.sets.last;
                state.sets.add(_SetRow(load: last?.load.text ?? '', reps: last?.reps.text ?? '', dur: last?.dur.text ?? ''));
                onChanged();
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add set'),
            ),
            if (state.sets.length > 1)
              TextButton.icon(
                onPressed: () {
                  state.sets.removeLast().dispose();
                  onChanged();
                },
                icon: const Icon(Icons.remove_rounded),
                label: const Text('Remove'),
              ),
          ]),
        ]),
      ),
    );
  }
}

class _SetLine extends StatelessWidget {
  const _SetLine({required this.index, required this.row, required this.timed, required this.onToggle, required this.onTimer});

  final int index;
  final _SetRow row;
  final bool timed;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTimer;

  InputDecoration _dec(BuildContext context, String label) {
    final scheme = Theme.of(context).colorScheme;
    return InputDecoration(
      isDense: true,
      labelText: label,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: scheme.hairline)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: scheme.hairline)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const numeric = TextInputType.numberWithOptions(decimal: true);
    return AnimatedContainer(
      duration: motion(context, 220),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: row.done ? scheme.success.withAlpha(26) : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        SizedBox(width: 30, child: Text('${index + 1}', textAlign: TextAlign.center, style: AppText.bodyBold.copyWith(color: scheme.muted))),
        const SizedBox(width: 6),
        if (timed) ...[
          Expanded(
            child: TextField(
              controller: row.dur,
              enabled: !row.done,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: _dec(context, 'Seconds'),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: 'Start timer',
            onPressed: row.done ? null : onTimer,
            icon: const Icon(Icons.timer_outlined),
          ),
        ] else ...[
          Expanded(
            child: TextField(
              controller: row.load,
              enabled: !row.done,
              keyboardType: numeric,
              decoration: _dec(context, 'kg'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: row.reps,
              enabled: !row.done,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: _dec(context, 'Reps'),
            ),
          ),
        ],
        const SizedBox(width: 8),
        Semantics(
          label: 'Set ${index + 1} ${row.done ? 'done' : 'not done'}',
          child: IconButton.filled(
            tooltip: row.done ? 'Undo set' : 'Mark set done',
            style: IconButton.styleFrom(backgroundColor: row.done ? scheme.success : scheme.hairline, foregroundColor: row.done ? Colors.white : scheme.muted),
            onPressed: () => onToggle(!row.done),
            icon: AnimatedSwitcher(
              duration: motion(context, 160),
              child: Icon(Icons.check_rounded, key: ValueKey(row.done)),
            ),
          ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------

class _FinishResult {
  _FinishResult(this.rpe, this.pain, this.notes);
  final double rpe;
  final bool pain;
  final String notes;
}

class _FinishSheet extends StatefulWidget {
  const _FinishSheet();

  @override
  State<_FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends State<_FinishSheet> {
  double _rpe = 6;
  bool _pain = false;
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  String _describe(double v) {
    if (v <= 2) return 'Very easy';
    if (v <= 4) return 'Easy';
    if (v <= 6) return 'Moderate';
    if (v <= 8) return 'Hard';
    if (v < 10) return 'Very hard';
    return 'All-out';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: MaxWidth(
          width: 560,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            const Text('How did that feel?', style: AppText.h1),
            const SizedBox(height: 14),
            Row(children: [
              const Text('Overall effort (RPE)', style: AppText.bodyBold),
              const Spacer(),
              Pill('${_rpe.toStringAsFixed(_rpe == _rpe.roundToDouble() ? 0 : 1)} · ${_describe(_rpe)}', color: scheme.accent),
            ]),
            Slider(
              value: _rpe,
              min: 1,
              max: 10,
              divisions: 18,
              label: _rpe.toStringAsFixed(1),
              semanticFormatterCallback: (v) => 'Effort ${v.toStringAsFixed(1)} out of 10, ${_describe(v)}',
              onChanged: (v) => setState(() => _rpe = v),
            ),
            Text('1 = very easy, 10 = the hardest you could possibly work.', style: AppText.small.copyWith(color: scheme.muted)),
            const SizedBox(height: 16),
            AnimatedContainer(
              duration: motion(context, 220),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _pain ? scheme.danger.withAlpha(26) : scheme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _pain ? scheme.danger : scheme.hairline, width: _pain ? 1.6 : 1),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('I felt pain', style: AppText.bodyBold),
                  subtitle: const Text('Sharp, unusual or lasting pain, not normal muscle effort.', style: AppText.small),
                  value: _pain,
                  onChanged: (v) => setState(() => _pain = v),
                ),
                if (_pain)
                  Semantics(
                    liveRegion: true,
                    child: const Text(
                      'Thank you for flagging it. Next week\'s progression will pause. Please stop any movement that hurts and consider speaking with a physiotherapist, doctor or qualified coach.',
                      style: AppText.small,
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notes,
              maxLines: 2,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 8),
            PrimaryButton(
              label: 'Save workout',
              icon: Icons.check_rounded,
              onPressed: () => Navigator.of(context).pop(_FinishResult(_rpe, _pain, _notes.text.trim())),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _TimerSheet extends StatefulWidget {
  const _TimerSheet({required this.title, required this.seconds});
  final String title;
  final int seconds;

  @override
  State<_TimerSheet> createState() => _TimerSheetState();
}

class _TimerSheetState extends State<_TimerSheet> {
  Timer? _timer;
  late int _left = widget.seconds;
  bool _running = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_left <= 1) {
        t.cancel();
        HapticFeedback.heavyImpact();
        SystemSound.play(SystemSoundType.alert);
        setState(() {
          _left = 0;
          _running = false;
        });
      } else {
        setState(() => _left -= 1);
      }
    });
  }

  void _pause() {
    _timer?.cancel();
    setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    final finished = _left == 0;
    final value = widget.seconds == 0 ? 0.0 : (widget.seconds - _left) / widget.seconds;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(widget.title, style: AppText.h2, textAlign: TextAlign.center),
          const SizedBox(height: 18),
          RingProgress(value: value, label: clock(_left), caption: finished ? 'Done' : 'remaining', size: 170, color: finished ? Theme.of(context).colorScheme.success : null),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
              child: OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: finished ? () => Navigator.of(context).pop(true) : (_running ? _pause : _start),
                child: Text(finished ? 'Mark done' : (_running ? 'Pause' : (_left == widget.seconds ? 'Start' : 'Resume'))),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
