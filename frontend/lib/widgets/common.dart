import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/responsive.dart';
import '../core/theme.dart';

// ---------------------------------------------------------------------------
// Motion helpers
// ---------------------------------------------------------------------------

/// Fades and slides its child in. `index` staggers lists. Respects reduced motion.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.index = 0, this.dy = 18});

  final Widget child;
  final int index;
  final double dy;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 480));
  late final Animation<double> _curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      Future<void>.delayed(Duration(milliseconds: 55 * math.min(widget.index, 10)), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _curve.value,
        child: Transform.translate(offset: Offset(0, (1 - _curve.value) * widget.dy), child: child),
      ),
    );
  }
}

/// Subtle press feedback (scale) plus a ripple.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.radius = 20, this.semanticLabel});

  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final content = AnimatedScale(
      scale: _down ? 0.975 : 1,
      duration: motion(context, 110),
      curve: Curves.easeOut,
      child: widget.child,
    );
    if (widget.onTap == null) return content;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(widget.radius),
        child: InkWell(
          borderRadius: BorderRadius.circular(widget.radius),
          onTap: widget.onTap,
          onHighlightChanged: (v) => setState(() => _down = v),
          child: content,
        ),
      ),
    );
  }
}

/// Counts up to a number. Shows the final value instantly if motion is reduced.
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, this.style, this.decimals = 0, this.suffix = ''});

  final double value;
  final TextStyle? style;
  final int decimals;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value),
      duration: motion(context, 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.toStringAsFixed(decimals)}$suffix', style: style),
    );
  }
}

// ---------------------------------------------------------------------------
// Surfaces
// ---------------------------------------------------------------------------

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.gradient,
    this.borderColor,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? scheme.cardColor) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor ?? scheme.hairline),
      ),
      child: child,
    );
    return Pressable(onTap: onTap, semanticLabel: semanticLabel, child: box);
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color, this.icon, this.filled = false});

  final String text;
  final Color? color;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? c : c.withAlpha(scheme.isDark ? 46 : 28),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: filled ? Colors.white : c),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: AppText.label.copyWith(color: filled ? Colors.white : c),
          ),
        ),
      ]),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.muted;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(title, style: AppText.h2)),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle!, style: AppText.small.copyWith(color: muted)),
              ),
          ]),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, required this.icon, this.color, this.decimals = 0, this.suffix = ''});

  final String label;
  final double value;
  final IconData icon;
  final Color? color;
  final int decimals;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.primary;
    return Semantics(
      label: '$label: ${value.toStringAsFixed(decimals)}$suffix',
      child: ExcludeSemantics(
        child: AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: c.withAlpha(30), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 20, color: c),
            ),
            const SizedBox(height: 10),
            CountUp(value: value, decimals: decimals, suffix: suffix, style: AppText.h1),
            const SizedBox(height: 2),
            Text(label, style: AppText.small.copyWith(color: scheme.muted)),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Buttons & inputs
// ---------------------------------------------------------------------------

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.loading = false, this.icon, this.danger = false});

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: danger ? FilledButton.styleFrom(backgroundColor: scheme.danger, foregroundColor: Colors.white) : null,
        child: AnimatedSwitcher(
          duration: motion(context, 180),
          child: loading
              ? const SizedBox(
                  key: ValueKey('loading'),
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : Row(
                  key: const ValueKey('label'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                    Flexible(child: Text(label, textAlign: TextAlign.center)),
                  ],
                ),
        ),
      ),
    );
  }
}

class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.icon,
    this.obscure = false,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
    this.maxLines = 1,
    this.hint,
    this.suffixText,
  });

  final TextEditingController controller;
  final String label;
  final IconData? icon;
  final bool obscure;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;
  final int maxLines;
  final String? hint;
  final String? suffixText;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _hidden = widget.obscure;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c, width: w),
        );
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      validator: widget.validator,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      onFieldSubmitted: widget.onSubmitted,
      autofillHints: widget.autofillHints,
      maxLines: widget.obscure ? 1 : widget.maxLines,
      enableSuggestions: !widget.obscure,
      autocorrect: !widget.obscure,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        suffixText: widget.suffixText,
        prefixIcon: widget.icon == null ? null : Icon(widget.icon),
        suffixIcon: widget.obscure
            ? IconButton(
                tooltip: _hidden ? 'Show password' : 'Hide password',
                icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _hidden = !_hidden),
              )
            : null,
        filled: true,
        fillColor: scheme.cardColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: border(scheme.hairline),
        enabledBorder: border(scheme.hairline),
        focusedBorder: border(scheme.primary, 2),
        errorBorder: border(scheme.danger),
        focusedErrorBorder: border(scheme.danger, 2),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// States
// ---------------------------------------------------------------------------

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.action});

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Reveal(
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(color: scheme.softFill, shape: BoxShape.circle),
              child: Icon(icon, size: 44, color: scheme.primary),
            ),
          ),
          const SizedBox(height: 18),
          Reveal(index: 1, child: Text(title, style: AppText.h2, textAlign: TextAlign.center)),
          const SizedBox(height: 6),
          Reveal(
            index: 2,
            child: Text(message, style: AppText.body.copyWith(color: scheme.muted), textAlign: TextAlign.center),
          ),
          if (action != null) ...[const SizedBox(height: 20), Reveal(index: 3, child: action!)],
        ]),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load',
        message: message,
        action: OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
      );
}

/// Pulsing placeholder shown while data loads.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 90, this.width, this.radius = 20});

  final double height;
  final double? width;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.softFill;
    final hi = scheme.isDark ? const Color(0xFF26325A) : const Color(0xFFD9E3FA);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: Color.lerp(base, hi, MediaQuery.disableAnimationsOf(context) ? 0 : _c.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 4, this.height = 92});

  final int count;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: Column(
        children: [
          for (int i = 0; i < count; i++)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: Skeleton(height: height)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Brand
// ---------------------------------------------------------------------------

class AppLogo extends StatefulWidget {
  const AppLogo({super.key, this.size = 84, this.light = true});

  final double size;
  final bool light;

  @override
  State<AppLogo> createState() => _AppLogoState();
}

class _AppLogoState extends State<AppLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'AdaptFit logo',
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = reduce ? 0.0 : Curves.easeInOut.transform(_c.value);
          // Align + factor 1 keeps the logo at its own size even when a parent (such as a ListView
          // or a stretched Column) forces the full width, which would otherwise stretch the box.
          return Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
            height: widget.size,
            width: widget.size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.size * 0.3),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.flame, Color(0xFFFFB347)],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.flame.withAlpha((70 + 70 * t).round()),
                  blurRadius: 18 + 18 * t,
                  spreadRadius: 1 + 3 * t,
                ),
              ],
            ),
            child: const CustomPaint(painter: _LogoMarkPainter()),
            ),
          );
        },
      ),
    );
  }
}

/// The AdaptFit mark: an athlete pressing a barbell overhead, rising above three growing bars
/// (progress that adapts to you). No seat, no wheel, no circle. Drawn on a 100 x 100 grid.
class _LogoMarkPainter extends CustomPainter {
  const _LogoMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width, size.height) / 100;
    Offset o(double x, double y) => Offset(x * k, y * k);
    Paint stroke(double w) => Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Barbell: bar, then outer and inner plates.
    canvas.drawLine(o(20, 20), o(80, 20), stroke(3.6));
    canvas.drawLine(o(19, 11), o(19, 29), stroke(5));
    canvas.drawLine(o(81, 11), o(81, 29), stroke(5));
    canvas.drawLine(o(26, 14), o(26, 26), stroke(4.4));
    canvas.drawLine(o(74, 14), o(74, 26), stroke(4.4));

    // Arms from the shoulders up to the bar, then head and torso.
    canvas.drawLine(o(50, 42), o(35.6, 21.5), stroke(5));
    canvas.drawLine(o(50, 42), o(64.4, 21.5), stroke(5));
    canvas.drawCircle(o(50, 30), 6 * k, Paint()..color = Colors.white);
    canvas.drawLine(o(50, 43), o(50, 58), stroke(9));

    // Three bars that grow left to right.
    void bar(double cx, double top, int alpha) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTRB((cx - 5.5) * k, top * k, (cx + 5.5) * k, 86 * k),
        Radius.circular(3 * k),
      );
      canvas.drawRRect(r, Paint()..color = Colors.white.withAlpha(alpha));
    }

    bar(32, 74, 150);
    bar(50, 67, 205);
    bar(68, 58, 255);
  }

  @override
  bool shouldRepaint(covariant _LogoMarkPainter old) => false;
}

// ---------------------------------------------------------------------------
// Feedback helpers
// ---------------------------------------------------------------------------

void showSnack(BuildContext context, String message, {bool error = false, SnackBarAction? action}) {
  final scheme = Theme.of(context).colorScheme;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text(message),
    backgroundColor: error ? scheme.danger : null,
    action: action,
    duration: Duration(seconds: error ? 5 : 3),
  ));
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool danger = false,
}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel, style: danger ? TextStyle(color: Theme.of(ctx).colorScheme.danger) : null),
        ),
      ],
    ),
  );
  return res ?? false;
}

/// Page transition used for pushed routes: fade + gentle upward slide.
Route<T> fadeRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondary) => page,
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondary, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Scrollable page body with consistent padding and a width cap.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.onRefresh, this.bottom = 24, this.controller});

  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final double bottom;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final pad = pagePadding(context);
    final list = ListView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(pad, 8, pad, bottom),
      children: children,
    );
    final body = MaxWidth(child: list);
    if (onRefresh == null) return body;
    return RefreshIndicator(onRefresh: onRefresh!, child: body);
  }
}
