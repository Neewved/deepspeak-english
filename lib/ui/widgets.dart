import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../logic/scoring.dart';

const brandA = Color(0xFF5B5BF7);
const brandB = Color(0xFF00B3A4);
const good = Color(0xFF1E9E5A);
const warn = Color(0xFFE59A12);
const bad = Color(0xFFE0483E);

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: brandA,
    brightness: b,
    surface: dark ? const Color(0xFF111218) : const Color(0xFFF7F7FC),
  );
  final radius = BorderRadius.circular(20);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'BeVietnamPro',
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'BeVietnamPro',
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? scheme.surfaceContainer : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: dark ? 0.25 : 0.6),
        ),
      ),
      margin: EdgeInsets.zero,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: dark ? scheme.surfaceContainerLow : Colors.white,
      indicatorColor: scheme.primaryContainer,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'BeVietnamPro',
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w500,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontFamily: 'BeVietnamPro',
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}

Color scoreColor(double v) => v >= 85 ? good : (v >= 60 ? warn : bad);

/// Big gradient banner used at the top of main screens.
class HeroBanner extends StatelessWidget {
  const HeroBanner({super.key, required this.child, this.colors});
  final Widget child;
  final List<Color>? colors;

  static final _radius = BorderRadius.circular(28);

  @override
  Widget build(BuildContext context) {
    // Soft light spots are drawn as gradients over the banner, so nothing
    // has to be clipped (clipping plus blur crashed some Android GPUs).
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: _radius,
        gradient: LinearGradient(
          colors: colors ?? const [brandA, Color(0xFF7B4DFF), brandB],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: _radius,
          gradient: RadialGradient(
            center: const Alignment(1.0, -1.1),
            radius: 0.9,
            colors: [
              Colors.white.withValues(alpha: 0.16),
              Colors.white.withValues(alpha: 0),
            ],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: _radius,
            gradient: RadialGradient(
              center: const Alignment(-1.0, 1.2),
              radius: 0.7,
              colors: [
                Colors.white.withValues(alpha: 0.10),
                Colors.white.withValues(alpha: 0),
              ],
            ),
          ),
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: IconTheme.merge(
                  data: const IconThemeData(color: Colors.white),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular progress with a label in the middle.
class ScoreRing extends StatelessWidget {
  const ScoreRing({
    super.key,
    required this.value,
    required this.label,
    this.size = 84,
    this.color,
    this.sub,
    this.track,
  });

  /// 0..1
  final double value;
  final String label;
  final String? sub;
  final double size;
  final Color? color;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => CustomPaint(
          painter: _RingPainter(v, c, track ?? c.withValues(alpha: 0.15)),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: size * 0.22,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                if (sub != null)
                  Text(
                    sub!,
                    style: TextStyle(
                      fontSize: size * 0.11,
                      color: (color ?? Colors.grey).withValues(alpha: 0.8),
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

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.color, this.track);
  final double v;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.1;
    final rect =
        Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, p..color = track);
    if (v > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * v,
        false,
        p..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.v != v || old.color != color || old.track != track;
}

/// Small labelled figure.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.color,
  });
  final IconData icon;
  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: c, size: 22),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The target sentence with each word coloured by how it was said.
class MarkedText extends StatelessWidget {
  const MarkedText({
    super.key,
    required this.marks,
    this.onWordTap,
    this.fontSize = 22,
  });
  final List<WordMark> marks;
  final void Function(WordMark)? onWordTap;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.onSurface;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final m in marks)
          GestureDetector(
            onTap: onWordTap == null ? null : () => onWordTap!(m),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: switch (m.status) {
                  WordStatus.correct => Colors.transparent,
                  WordStatus.close => warn.withValues(alpha: 0.15),
                  WordStatus.wrong => bad.withValues(alpha: 0.15),
                  WordStatus.missing => bad.withValues(alpha: 0.08),
                },
                borderRadius: BorderRadius.circular(6),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    m.display,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w600,
                      color: switch (m.status) {
                        WordStatus.correct => good,
                        WordStatus.close => warn,
                        WordStatus.wrong => bad,
                        WordStatus.missing => base.withValues(alpha: 0.45),
                      },
                      decoration: m.status == WordStatus.missing
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  if (m.status == WordStatus.wrong && m.heard != null)
                    Text(
                      '“${m.heard}”',
                      style: TextStyle(fontSize: fontSize * 0.5, color: bad),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Speed chips 0.6x .. 1.4x.
class SpeedPicker extends StatelessWidget {
  const SpeedPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.options = const [0.6, 0.8, 1.0, 1.2, 1.4],
  });
  final double value;
  final ValueChanged<double> onChanged;
  final List<double> options;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      children: [
        for (final o in options)
          ChoiceChip(
            label: Text('${o.toStringAsFixed(1)}×'),
            selected: (value - o).abs() < 0.05,
            onSelected: (_) => onChanged(o),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}

/// A pulsing microphone button that shows the input level.
class MicButton extends StatefulWidget {
  const MicButton({
    super.key,
    required this.listening,
    required this.level,
    required this.onTap,
    this.size = 84,
    this.enabled = true,
  });
  final bool listening;
  final double level;
  final VoidCallback onTap;
  final double size;
  final bool enabled;

  @override
  State<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<MicButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.listening) _c.repeat();
  }

  @override
  void didUpdateWidget(MicButton old) {
    super.didUpdateWidget(old);
    if (widget.listening && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.listening && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.listening
        ? bad
        : Theme.of(context).colorScheme.primary;
    final lv = ((widget.level + 2) / 12).clamp(0.0, 1.0);
    return GestureDetector(
      onTap: widget.enabled ? widget.onTap : null,
      child: SizedBox(
        width: widget.size * 1.6,
        height: widget.size * 1.6,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Stack(
            alignment: Alignment.center,
            children: [
              if (widget.listening)
                Container(
                  width: widget.size * (1.05 + 0.5 * lv + 0.1 * _c.value),
                  height: widget.size * (1.05 + 0.5 * lv + 0.1 * _c.value),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.18),
                  ),
                ),
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.enabled ? color : Colors.grey,
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(
                  widget.listening ? Icons.stop_rounded : Icons.mic_rounded,
                  color: Colors.white,
                  size: widget.size * 0.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Simple line chart for progress history.
class LineChart extends StatelessWidget {
  const LineChart({
    super.key,
    required this.values,
    this.color = brandA,
    this.height = 140,
    this.minY,
    this.maxY,
    this.unit = '',
  });
  final List<double> values;
  final Color color;
  final double height;
  final double? minY, maxY;
  final String unit;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'Chưa có dữ liệu',
            style: TextStyle(color: Theme.of(context).colorScheme.outline),
          ),
        ),
      );
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _LinePainter(
          values,
          color,
          minY,
          maxY,
          unit,
          Theme.of(context).colorScheme.outlineVariant,
          Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(
    this.v,
    this.color,
    this.minY,
    this.maxY,
    this.unit,
    this.grid,
    this.label,
  );
  final List<double> v;
  final Color color;
  final double? minY, maxY;
  final String unit;
  final Color grid, label;

  @override
  void paint(Canvas canvas, Size size) {
    var lo = minY ?? v.reduce(math.min);
    var hi = maxY ?? v.reduce(math.max);
    if (hi - lo < 1) {
      hi += 1;
      lo -= 1;
    }
    const left = 34.0, bottom = 6.0, top = 8.0;
    final w = size.width - left, h = size.height - bottom - top;
    final gp = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = top + h * i / 2;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), gp);
      final val = hi - (hi - lo) * i / 2;
      final tp = TextPainter(
        text: TextSpan(
          text: val.toStringAsFixed(0),
          style: TextStyle(fontSize: 10, color: label),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }
    Offset pt(int i) => Offset(
      left + (v.length == 1 ? w / 2 : w * i / (v.length - 1)),
      top + h * (1 - (v[i] - lo) / (hi - lo)),
    );
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < v.length; i++) {
      path.lineTo(pt(i).dx, pt(i).dy);
    }
    final fill = Path.from(path)
      ..lineTo(pt(v.length - 1).dx, top + h)
      ..lineTo(pt(0).dx, top + h)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.25), color.withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(0, top, size.width, h)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = color;
    for (var i = 0; i < v.length; i++) {
      canvas.drawCircle(pt(i), 3, dot);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.v != v || old.color != color;
}

/// Simple bar chart (minutes per day).
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    this.goal = 0,
  });
  final List<double> values;
  final List<String> labels;
  final double goal;

  @override
  Widget build(BuildContext context) {
    final hi = [goal, ...values].reduce(math.max).clamp(1, double.infinity);
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (values[i] > 0)
                      Text(
                        values[i].toStringAsFixed(0),
                        style: const TextStyle(fontSize: 9),
                      ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 500),
                      height: 110 * values[i] / hi,
                      decoration: BoxDecoration(
                        color: goal > 0 && values[i] >= goal
                            ? good
                            : cs.primary,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      labels[i],
                      style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

void showSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
