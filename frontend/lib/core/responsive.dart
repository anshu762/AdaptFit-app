import 'package:flutter/material.dart';

enum ScreenSize { compact, medium, expanded }

ScreenSize screenSizeOf(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  if (w < 700) return ScreenSize.compact;
  if (w < 1100) return ScreenSize.medium;
  return ScreenSize.expanded;
}

double pagePadding(BuildContext context) =>
    screenSizeOf(context) == ScreenSize.compact ? 16 : 28;

/// Centres content and caps its width so layouts stay readable on tablets and web.
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, required this.child, this.width = 760, this.shrinkHeight = false});

  final Widget child;
  final double width;

  /// Set to true when this sits in a slot with unbounded loose height, such as a Scaffold's
  /// bottomNavigationBar. Without it the Align below expands to the full screen height.
  final bool shrinkHeight;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: shrinkHeight ? 1 : null,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: width), child: child),
      );
}

/// Animation duration that collapses to zero when the user prefers reduced motion.
Duration motion(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: ms);
