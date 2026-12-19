import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../state/data_controller.dart';
import '../../widgets/common.dart';
import 'exercise_detail.dart';

const _regions = ['chest', 'back', 'shoulders', 'arms', 'core', 'legs', 'full_body', 'mobility'];

class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key});

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  final _search = TextEditingController();
  String _query = '';
  String? _region;
  bool _onlyMine = true;
  String _equip = 'any'; // any | none | mine

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Exercise> _filtered(DataController data) {
    final mine = <String>{
      for (final e in data.profile?.equipment ?? <EquipmentItem>[]) ...[
        if (!e.isCustom) e.slug,
        if (e.equivalentSlug != null) e.equivalentSlug!,
      ],
    };
    final q = _query.trim().toLowerCase();
    return data.exercises.where((e) {
      if (_onlyMine && !e.eligible) return false;
      if (_region != null && e.bodyRegion != _region) return false;
      if (_equip == 'none' && e.equipmentNeeded.isNotEmpty) return false;
      if (_equip == 'mine' && !e.equipmentNeeded.every(mine.contains)) return false;
      if (q.isNotEmpty) {
        final hay = '${e.name} ${patternLabel(e.pattern)} ${regionLabel(e.bodyRegion)}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataController>();
    final scheme = Theme.of(context).colorScheme;
    final pad = pagePadding(context);
    final list = _filtered(data);

    Widget body;
    if (data.loadingLibrary && data.exercises.isEmpty) {
      body = SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: pad),
        sliver: const SliverToBoxAdapter(child: SkeletonList(count: 5, height: 110)),
      );
    } else if (data.libraryError != null && data.exercises.isEmpty) {
      body = SliverFillRemaining(
        hasScrollBody: false,
        child: ErrorState(message: data.libraryError!, onRetry: () => data.loadExercises(force: true)),
      );
    } else if (list.isEmpty) {
      body = SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Nothing matches',
          message: _onlyMine
              ? 'No exercises that suit your profile match these filters. Try turning off "Suits me" to see everything and why items are unavailable.'
              : 'Try a different search or clear the filters.',
          action: OutlinedButton(
            onPressed: () => setState(() {
              _query = '';
              _search.clear();
              _region = null;
              _equip = 'any';
              _onlyMine = false;
            }),
            child: const Text('Clear filters'),
          ),
        ),
      );
    } else {
      body = SliverPadding(
        padding: EdgeInsets.fromLTRB(pad, 4, pad, 24),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 430,
            mainAxisExtent: 142,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, i) => Reveal(index: i, child: _ExerciseTile(exercise: list[i])),
            childCount: list.length,
          ),
        ),
      );
    }

    return MaxWidth(
      width: 1100,
      child: RefreshIndicator(
        onRefresh: () => data.loadExercises(force: true),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(pad, 12, pad, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(header: true, child: const Text('Exercise library', style: AppText.h1)),
                  const SizedBox(height: 2),
                  Text(
                    data.exercises.isEmpty ? 'Search and filter every exercise' : '${list.length} of ${data.exercises.length} exercises',
                    style: AppText.small.copyWith(color: scheme.muted),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _search,
                    onChanged: (v) => setState(() => _query = v),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search by name, movement or body area',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(() {
                                _query = '';
                                _search.clear();
                              }),
                            ),
                      filled: true,
                      fillColor: scheme.cardColor,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: scheme.hairline)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: scheme.hairline)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      FilterChip(
                        avatar: Icon(Icons.verified_user_rounded, size: 18, color: _onlyMine ? scheme.onSecondaryContainer : scheme.muted),
                        label: const Text('Suits me'),
                        selected: _onlyMine,
                        onSelected: (v) => setState(() => _onlyMine = v),
                      ),
                      const SizedBox(width: 8),
                      for (final entry in const {'any': 'Any equipment', 'none': 'No equipment', 'mine': 'My equipment'}.entries) ...[
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: _equip == entry.key,
                          onSelected: (_) => setState(() => _equip = entry.key),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      ChoiceChip(label: const Text('All areas'), selected: _region == null, onSelected: (_) => setState(() => _region = null)),
                      for (final r in _regions) ...[
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text(regionLabel(r)),
                          selected: _region == r,
                          onSelected: (v) => setState(() => _region = v ? r : null),
                        ),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 12),
                ]),
              ),
            ),
            body,
          ],
        ),
      ),
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  const _ExerciseTile({required this.exercise});
  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final e = exercise;
    final ok = e.eligible;
    return Opacity(
      opacity: ok ? 1 : 0.78,
      child: AppCard(
        onTap: () => Navigator.of(context).push(fadeRoute(ExerciseDetailScreen(exercise: e))),
        semanticLabel: '${e.name}. ${ok ? 'Suits your profile' : 'Not available for your profile'}',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(e.name, style: AppText.h3, maxLines: 2, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            Icon(ok ? Icons.verified_user_rounded : Icons.lock_outline_rounded, size: 20, color: ok ? scheme.success : scheme.muted),
          ]),
          const SizedBox(height: 2),
          Text('${patternLabel(e.pattern)} · ${regionLabel(e.bodyRegion)}', style: AppText.small.copyWith(color: scheme.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
          const Spacer(),
          if (!ok && e.reasons.isNotEmpty)
            Text(e.reasons.first.text, style: AppText.small.copyWith(color: scheme.warning), maxLines: 2, overflow: TextOverflow.ellipsis)
          else
            Wrap(spacing: 6, runSpacing: 6, children: [
              Pill('Level ${e.difficulty}', color: scheme.accent),
              Pill(e.equipmentNeeded.isEmpty ? 'No equipment' : '${e.equipmentNeeded.length} item${e.equipmentNeeded.length == 1 ? '' : 's'}', color: scheme.primary),
              if (e.isTimed) Pill('Timed', color: scheme.muted),
            ]),
        ]),
      ),
    );
  }
}
