import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/responsive.dart';
import '../core/theme.dart';

void _text(Canvas canvas, String s, Offset center, TextStyle style, {double maxWidth = 80}) {
  final tp = TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
}

// ---------------------------------------------------------------------------
// Bar chart
// ---------------------------------------------------------------------------

class AnimatedBarChart extends StatelessWidget {
  const AnimatedBarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.semanticLabel,
    this.color,
    this.height = 170,
    this.valueFormat,
  });

  final List<double> values;
  final List<String> labels;
  final String semanticLabel;
  final Color? color;
  final double height;
  final String Function(double)? valueFormat;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: semanticLabel,
      image: true,
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(values.join(',')),
          tween: Tween<double>(begin: 0, end: 1),
          duration: motion(context, 800),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => CustomPaint(
            size: Size(double.infinity, height),
            painter: _BarPainter(
              values: values,
              labels: labels,
              progress: t,
              color: color ?? scheme.primary,
              textColor: scheme.muted,
              gridColor: scheme.hairline,
              highlight: scheme.accent,
              format: valueFormat ?? (v) => v.round().toString(),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.values,
    required this.labels,
    required this.progress,
    required this.color,
    required this.textColor,
    required this.gridColor,
    required this.highlight,
    required this.format,
  });

  final List<double> values;
  final List<String> labels;
  final double progress;
  final Color color;
  final Color textColor;
  final Color gridColor;
  final Color highlight;
  final String Function(double) format;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const bottomPad = 24.0;
    const topPad = 20.0;
    final chartH = size.height - bottomPad - topPad;
    final maxV = math.max(values.reduce(math.max), 1.0);
    final slot = size.width / values.length;
    final barW = math.min(34.0, slot * 0.58);

    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int g = 0; g <= 2; g++) {
      final y = topPad + chartH * g / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final lastIdx = values.length - 1;
    for (int i = 0; i < values.length; i++) {
      final cx = slot * i + slot / 2;
      final h = chartH * (values[i] / maxV) * progress;
      final isLast = i == lastIdx;
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(cx - barW / 2, topPad + chartH - h, barW, math.max(h, values[i] > 0 ? 3 : 0)),
        topLeft: const Radius.circular(8),
        topRight: const Radius.circular(8),
        bottomLeft: const Radius.circular(3),
        bottomRight: const Radius.circular(3),
      );
      canvas.drawRRect(rect, Paint()..color = isLast ? highlight : color.withAlpha(isLast ? 255 : 200));
      if (values[i] > 0 && progress > 0.85) {
        _text(canvas, format(values[i]), Offset(cx, topPad + chartH - h - 9),
            TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textColor),
            maxWidth: slot);
      }
      if (i < labels.length) {
        _text(canvas, labels[i], Offset(cx, size.height - 8),
            TextStyle(fontSize: 11, color: textColor),
            maxWidth: slot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) => old.progress != progress || old.values != values || old.color != color;
}

// ---------------------------------------------------------------------------
// Line chart
// ---------------------------------------------------------------------------

class AnimatedLineChart extends StatelessWidget {
  const AnimatedLineChart({
    super.key,
    required this.values,
    required this.labels,
    required this.semanticLabel,
    this.color,
    this.height = 180,
    this.unit = '',
  });

  final List<double> values;
  final List<String> labels;
  final String semanticLabel;
  final Color? color;
  final double height;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: semanticLabel,
      image: true,
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(values.join(',')),
          tween: Tween<double>(begin: 0, end: 1),
          duration: motion(context, 1100),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => CustomPaint(
            size: Size(double.infinity, height),
            painter: _LinePainter(
              values: values,
              labels: labels,
              progress: t,
              color: color ?? scheme.primary,
              textColor: scheme.muted,
              gridColor: scheme.hairline,
              dotFill: scheme.cardColor,
              unit: unit,
            ),
          ),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.values,
    required this.labels,
    required this.progress,
    required this.color,
    required this.textColor,
    required this.gridColor,
    required this.dotFill,
    required this.unit,
  });

  final List<double> values;
  final List<String> labels;
  final double progress;
  final Color color;
  final Color textColor;
  final Color gridColor;
  final Color dotFill;
  final String unit;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const left = 8.0, right = 12.0, top = 24.0, bottom = 26.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;
    var minV = values.reduce(math.min);
    var maxV = values.reduce(math.max);
    if ((maxV - minV).abs() < 0.001) {
      minV -= 1;
      maxV += 1;
    }
    final pad = (maxV - minV) * 0.15;
    minV -= pad;
    maxV += pad;

    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int g = 0; g <= 3; g++) {
      final y = top + h * g / 3;
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), grid);
    }

    Offset pt(int i) {
      final x = values.length == 1 ? left + w / 2 : left + w * i / (values.length - 1);
      final y = top + h * (1 - (values[i] - minV) / (maxV - minV));
      return Offset(x, y);
    }

    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (int i = 1; i < values.length; i++) {
      final a = pt(i - 1);
      final b = pt(i);
      final mx = (a.dx + b.dx) / 2;
      path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }

    final reveal = left + w * progress + (values.length == 1 ? w : 0);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, reveal + 4, size.height));

    final fill = Path.from(path)
      ..lineTo(pt(values.length - 1).dx, top + h)
      ..lineTo(pt(0).dx, top + h)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withAlpha(70), color.withAlpha(0)],
        ).createShader(Rect.fromLTWH(0, top, size.width, h)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    for (int i = 0; i < values.length; i++) {
      final p = pt(i);
      canvas.drawCircle(p, 5.5, Paint()..color = dotFill);
      canvas.drawCircle(
        p,
        5.5,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
    canvas.restore();

    if (progress > 0.9) {
      final last = pt(values.length - 1);
      _text(canvas, '${values.last.toStringAsFixed(values.last >= 100 ? 0 : 1)}$unit', Offset(last.dx - 6, last.dy - 16),
          TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color),
          maxWidth: 70);
    }
    if (labels.isNotEmpty) {
      _text(canvas, labels.first, Offset(left + 22, size.height - 8), TextStyle(fontSize: 11, color: textColor));
      if (labels.length > 1) {
        _text(canvas, labels.last, Offset(size.width - right - 22, size.height - 8), TextStyle(fontSize: 11, color: textColor));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => old.progress != progress || old.values != values || old.color != color;
}

// ---------------------------------------------------------------------------
// Progress ring
// ---------------------------------------------------------------------------

class RingProgress extends StatelessWidget {
  const RingProgress({
    super.key,
    required this.value,
    required this.label,
    this.caption,
    this.size = 120,
    this.color,
    this.labelColor,
    this.captionColor,
  });

  final double value; // 0..1
  final String label;
  final String? caption;
  final double size;
  final Color? color;

  /// Override when the ring sits on a coloured card instead of the normal page background.
  final Color? labelColor;
  final Color? captionColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final v = value.clamp(0.0, 1.0);
    return Semantics(
      label: '${caption ?? 'Progress'}: ${(v * 100).round()} percent',
      child: ExcludeSemantics(
        child: SizedBox(
          width: size,
          height: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: v),
            duration: motion(context, 1000),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => CustomPaint(
              painter: _RingPainter(t, color ?? scheme.success, scheme.hairline, size * 0.11),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(label, style: AppText.h1.copyWith(fontSize: size * 0.22, color: labelColor)),
                  if (caption != null)
                    Text(caption!, style: AppText.small.copyWith(color: captionColor ?? scheme.muted, fontSize: size * 0.1)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t, this.color, this.track, this.stroke);

  final double t;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (t <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * t,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.t != t || old.color != color;
}

// ---------------------------------------------------------------------------
// Celebration burst (workout complete)
// ---------------------------------------------------------------------------

class CelebrationBurst extends StatefulWidget {
  const CelebrationBurst({super.key, this.size = 220});

  final double size;

  @override
  State<CelebrationBurst> createState() => _CelebrationBurstState();
}

class _CelebrationBurstState extends State<CelebrationBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(painter: _BurstPainter(Curves.easeOutCubic.transform(_c.value))),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t);
  final double t;

  static const _colors = [AppColors.flame, AppColors.blue, AppColors.mint, Color(0xFFFFC53D), Color(0xFFB794F4)];

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final maxR = size.width / 2;
    for (int i = 0; i < 28; i++) {
      final angle = i * (math.pi * 2 / 28) + (i.isEven ? 0.08 : -0.08);
      final dist = maxR * (0.35 + 0.65 * ((i * 37) % 10) / 10) * t;
      final p = c + Offset(math.cos(angle), math.sin(angle)) * dist;
      final fade = (1 - t).clamp(0.0, 1.0);
      final paint = Paint()..color = _colors[i % _colors.length].withAlpha((255 * (0.25 + 0.75 * fade)).round());
      if (i % 3 == 0) {
        canvas.drawCircle(p, 4.5 * (1 - 0.4 * t), paint);
      } else {
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(angle + t * 3);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -2, 9, 4.5), const Radius.circular(2)), paint);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) => old.t != t;
}
