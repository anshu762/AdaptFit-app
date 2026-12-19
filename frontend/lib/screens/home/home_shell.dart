import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../state/data_controller.dart';
import '../coach/coach_tab.dart';
import '../library/library_tab.dart';
import '../plan/plan_tab.dart';
import '../profile/profile_tab.dart';
import '../progress/progress_tab.dart';

class _Tab {
  const _Tab(this.label, this.icon, this.selectedIcon, this.builder);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final WidgetBuilder builder;
}

/// Signed-in shell. Bottom navigation on phones, navigation rail on tablets, desktop and web.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final data = context.read<DataController>();
      final auth = context.read<AuthController>();
      if (auth.user?.isCoach ?? false) {
        data.loadOptions();
        data.loadCoachAthletes();
      } else {
        data.loadAthleteHome();
      }
    });
  }

  List<_Tab> _tabs(bool coach) => coach
      ? [
          _Tab('Athletes', Icons.groups_outlined, Icons.groups_rounded, (_) => const CoachTab()),
          _Tab('Profile', Icons.person_outline_rounded, Icons.person_rounded, (_) => const ProfileTab()),
        ]
      : [
          _Tab('Train', Icons.fitness_center_outlined, Icons.fitness_center_rounded, (_) => const PlanTab()),
          _Tab('Library', Icons.menu_book_outlined, Icons.menu_book_rounded, (_) => const LibraryTab()),
          _Tab('Progress', Icons.insights_outlined, Icons.insights_rounded, (_) => const ProgressTab()),
          _Tab('Profile', Icons.person_outline_rounded, Icons.person_rounded, (_) => const ProfileTab()),
        ];

  @override
  Widget build(BuildContext context) {
    final coach = context.watch<AuthController>().user?.isCoach ?? false;
    final tabs = _tabs(coach);
    final index = _index.clamp(0, tabs.length - 1);
    final size = screenSizeOf(context);
    final useRail = size != ScreenSize.compact;
    final scheme = Theme.of(context).colorScheme;

    final body = IndexedStack(
      index: index,
      children: [for (final t in tabs) Builder(builder: t.builder)],
    );

    if (useRail) {
      final extended = size == ScreenSize.expanded;
      return Scaffold(
        body: SafeArea(
          child: Row(children: [
            NavigationRail(
              extended: extended,
              selectedIndex: index,
              labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
              backgroundColor: scheme.cardColor,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.accessible_forward_rounded, color: AppColors.flame, size: 30),
                  if (extended) ...[const SizedBox(width: 10), const Text('AdaptFit', style: AppText.h2)],
                ]),
              ),
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [
                for (final t in tabs)
                  NavigationRailDestination(icon: Icon(t.icon), selectedIcon: Icon(t.selectedIcon), label: Text(t.label)),
              ],
            ),
            VerticalDivider(width: 1, color: scheme.hairline),
            Expanded(child: body),
          ]),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(bottom: false, child: body),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final t in tabs)
            NavigationDestination(icon: Icon(t.icon), selectedIcon: Icon(t.selectedIcon), label: t.label),
        ],
      ),
    );
  }
}
