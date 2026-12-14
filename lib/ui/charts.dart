import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../logic/xp.dart';
import 'widgets.dart';

/// One colour per practice skill, the same on every chart.
Color skillColor(String s) => switch (s) {
  Skill.listen => brandA,
  Skill.speak => const Color(0xFF8E44AD),
  Skill.pron => brandB,
  Skill.dict => warn,
  Skill.vocab => good,
  _ => Colors.grey,
};

TextPainter _text(String s, TextStyle style, {double max = 200}) => TextPainter(
  text: TextSpan(text: s, style: style),
  textDirection: TextDirection.ltr,
  textAlign: TextAlign.center,
  maxLines: 2,
)..layout(maxWidth: max);

/// Spider chart of skills, each 0..100.
class RadarChart extends StatelessWidget {
  const RadarChart({
    super.key,
    required this.values,
    required this.labels,
    this.size = 260,
  });
  final List<double> values;
  final List<String> labels;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => CustomPaint(
          size: Size.infinite,
          painter: _RadarPainter(
            [for (final v in values) v * t],
            labels,
            cs.primary,
            cs.outlineVariant,
            cs.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.v, this.labels, this.color, this.grid, this.label);
  final List<double> v;
  final List<String> labels;
  final Color color, grid, label;

  @override
  void paint(Canvas canvas, Size size) {
    final n = v.length;
    if (n < 3) return;
    final c = size.center(Offset.zero);
    final r = math.min(size.width, size.height) / 2 - 34;
    Offset pt(int i, double f) {
      final a = -math.pi / 2 + 2 * math.pi * i / n;
      return c + Offset(math.cos(a), math.sin(a)) * r * f;
    }

    final gp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = grid.withValues(alpha: 0.6);
    for (final f in [0.25, 0.5, 0.75, 1.0]) {
      final path = Path()..moveTo(pt(0, f).dx, pt(0, f).dy);
      for (var i = 1; i < n; i++) {
        path.lineTo(pt(i, f).dx, pt(i, f).dy);
      }
      canvas.drawPath(path..close(), gp);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(c, pt(i, 1), gp);
    }
    final shape = Path();
    for (var i = 0; i < n; i++) {
      final p = pt(i, (v[i] / 100).clamp(0.02, 1));
      i == 0 ? shape.moveTo(p.dx, p.dy) : shape.lineTo(p.dx, p.dy);
    }
    shape.close();
    canvas.drawPath(shape, Paint()..color = color.withValues(alpha: 0.22));
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(
        pt(i, (v[i] / 100).clamp(0.02, 1)),
        3.5,
        Paint()..color = color,
      );
      final tp = _text(
        '${labels[i]}\n${v[i].round()}',
        TextStyle(fontSize: 11, color: label, fontWeight: FontWeight.w600),
        max: 90,
      );
      final p = pt(i, 1.18);
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_RadarPainter o) => o.v != v || o.color != color;
}

/// Columns split by skill, e.g. minutes per day.
class StackedBars extends StatelessWidget {
  const StackedBars({
    super.key,
    required this.columns,
    required this.labels,
    this.goal,
    this.height = 170,
    this.highlightLast = true,
  });

  /// Each column: skill -> value.
  final List<Map<String, double>> columns;
  final List<String> labels;
  final double? goal;
  final double height;
  final bool highlightLast;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final totals = [
      for (final c in columns) c.values.fold<double>(0, (a, b) => a + b),
    ];
    final hi = [goal ?? 0, ...totals].reduce(math.max);
    final top = hi <= 0 ? 1.0 : hi * 1.1;
    final step = (labels.length / 10).ceil();
    return SizedBox(
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  if (goal != null && goal! > 0)
                    Positioned.fill(
                      child: Align(
                        alignment: Alignment(0, 1 - 2 * goal! / top),
                        child: Container(
                          height: 1.5,
                          color: good.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < columns.length; i++)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: columns.length > 20 ? 1 : 3,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                for (final s in Skill.all.reversed)
                                  if ((columns[i][s] ?? 0) > 0)
                                    Container(
                                      height: math.max(
                                        1.5,
                                        (columns[i][s]! / top) *
                                            (height - 22) *
                                            t,
                                      ),
                                      color: skillColor(s).withValues(
                                        alpha:
                                            highlightLast &&
                                                i != columns.length - 1
                                            ? 0.85
                                            : 1,
                                      ),
                                    ),
                                if (totals[i] <= 0)
                                  Container(
                                    height: 3,
                                    decoration: BoxDecoration(
                                      color: cs.outlineVariant.withValues(
                                        alpha: 0.5,
                                      ),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (var i = 0; i < labels.length; i++)
                  Expanded(
                    child: Text(
                      i % step == 0 || i == labels.length - 1 ? labels[i] : '',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: TextStyle(
                        fontSize: 10,
                        color: cs.onSurfaceVariant,
                        fontWeight: i == labels.length - 1
                            ? FontWeight.w800
                            : FontWeight.w400,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Ring split into coloured parts with a figure in the middle.
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.parts,
    required this.center,
    this.sub = '',
    this.size = 140,
  });
  final List<(double, Color)> parts;
  final String center;
  final String sub;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => CustomPaint(
          painter: _DonutPainter(parts, t, cs.outlineVariant),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  center,
                  style: TextStyle(
                    fontSize: size * 0.15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (sub.isNotEmpty)
                  Text(
                    sub,
                    style: TextStyle(
                      fontSize: size * 0.085,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.parts, this.t, this.track);
  final List<(double, Color)> parts;
  final double t;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.13;
    final rect =
        Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      p..color = track.withValues(alpha: 0.35),
    );
    final total = parts.fold<double>(0, (a, b) => a + b.$1);
    if (total <= 0) return;
    var start = -math.pi / 2;
    final gap = parts.where((x) => x.$1 > 0).length > 1 ? 0.03 : 0.0;
    for (final (v, c) in parts) {
      if (v <= 0) continue;
      final sweep = math.pi * 2 * v / total * t;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(0.001, sweep - gap),
        false,
        p..color = c,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter o) => o.t != t || o.parts != parts;
}

/// Calendar of the last weeks, each day shaded by minutes practised.
class StudyHeatmap extends StatelessWidget {
  const StudyHeatmap({
    super.key,
    required this.minutesOn,
    required this.today,
    this.weeks = 18,
    this.goal = 30,
  });
  final double Function(DateTime day) minutesOn;
  final DateTime today;
  final int weeks;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final day0 = DateTime(today.year, today.month, today.day);
    // Columns are weeks starting Monday; the last column holds today.
    final monday = day0.subtract(Duration(days: day0.weekday - 1));
    final start = DateTime(
      monday.year,
      monday.month,
      monday.day - 7 * (weeks - 1),
    );
    Color shade(double m) {
      if (m < 1) return cs.outlineVariant.withValues(alpha: 0.3);
      final f = (m / goal).clamp(0.0, 1.0);
      return Color.lerp(brandA.withValues(alpha: 0.25), brandA, f)!;
    }

    const names = ['T2', '', 'T4', '', 'T6', '', 'CN'];
    return LayoutBuilder(
      builder: (context, box) {
        final cell = math.min(18.0, (box.maxWidth - 26) / weeks - 3);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                for (final n in names)
                  SizedBox(
                    height: cell + 3,
                    width: 24,
                    child: Text(
                      n,
                      style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
            for (var w = 0; w < weeks; w++)
              Column(
                children: [
                  for (var d = 0; d < 7; d++)
                    Builder(
                      builder: (context) {
                        final day = DateTime(
                          start.year,
                          start.month,
                          start.day + w * 7 + d,
                        );
                        final future = day.isAfter(day0);
                        final isToday = day == day0;
                        return Container(
                          width: cell,
                          height: cell,
                          margin: const EdgeInsets.all(1.5),
                          decoration: BoxDecoration(
                            color: future
                                ? Colors.transparent
                                : shade(minutesOn(day)),
                            borderRadius: BorderRadius.circular(cell * 0.25),
                            border: isToday
                                ? Border.all(color: cs.onSurface, width: 1.5)
                                : null,
                          ),
                        );
                      },
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

/// Small bars for each hour of the day.
class HourBars extends StatelessWidget {
  const HourBars({super.key, required this.seconds, this.height = 90});
  final List<int> seconds;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hi = seconds.fold<int>(0, math.max);
    final best = hi == 0 ? -1 : seconds.indexOf(hi);
    return SizedBox(
      height: height,
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var h = 0; h < 24; h++)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      height: hi == 0
                          ? 2
                          : math.max(2, seconds[h] / hi * (height - 18)),
                      decoration: BoxDecoration(
                        color: h == best
                            ? brandB
                            : brandB.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final h in [0, 6, 12, 18, 23])
                Expanded(
                  child: Text(
                    '${h}h',
                    textAlign: h == 0
                        ? TextAlign.left
                        : h == 23
                        ? TextAlign.right
                        : TextAlign.center,
                    style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One horizontal bar split into coloured parts.
class SplitBar extends StatelessWidget {
  const SplitBar({super.key, required this.parts, this.height = 14});
  final List<(double, Color)> parts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = parts.fold<double>(0, (a, b) => a + b.$1);
    final shown = [
      for (final p in parts)
        if (p.$1 > 0) p,
    ];
    final r = Radius.circular(height / 2);
    // Rounded ends without clipping, which is slow on some phones.
    return SizedBox(
      height: height,
      child: total <= 0
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: cs.outlineVariant.withValues(alpha: 0.4),
                borderRadius: BorderRadius.all(r),
              ),
            )
          : Row(
              children: [
                for (var i = 0; i < shown.length; i++)
                  Expanded(
                    flex: math.max(1, (shown[i].$1 / total * 1000).round()),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: shown[i].$2,
                        borderRadius: BorderRadius.horizontal(
                          left: i == 0 ? r : Radius.zero,
                          right: i == shown.length - 1 ? r : Radius.zero,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Coloured dot with a label, for chart legends.
class LegendDot extends StatelessWidget {
  const LegendDot({super.key, required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: const TextStyle(fontSize: 12))),
    ],
  );
}
