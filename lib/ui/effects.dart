/// Motion and cheer: confetti, floating XP, counters, entrances, haptics.
///
/// Every animation here ends by itself (no endless loops), so screens settle
/// and the battery is spared. Nothing is clipped or blurred, which some
/// Android GPUs could not draw.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'widgets.dart';

/// Small vibrations for taps, right answers and big moments.
class Haptics {
  static void tap() => HapticFeedback.selectionClick();
  static void right() => HapticFeedback.lightImpact();
  static void wrong() => HapticFeedback.mediumImpact();
  static void big() => HapticFeedback.heavyImpact();
}

bool _still(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

const confettiColors = [
  brandA,
  brandB,
  good,
  warn,
  bad,
  Color(0xFFFF7AC6),
  Color(0xFF7B4DFF),
  Color(0xFFFFD23F),
];

/// Bursts confetti over the whole screen for a couple of seconds.
void showConfetti(BuildContext context, {int pieces = 90}) {
  if (_still(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: ConfettiBurst(pieces: pieces, onDone: () => entry.remove()),
    ),
  );
  overlay.insert(entry);
}

class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, this.pieces = 90, this.onDone, this.seed});
  final int pieces;
  final VoidCallback? onDone;
  final int? seed;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _Piece {
  _Piece(math.Random r)
    : x = 0.5 + (r.nextDouble() - 0.5) * 0.3,
      vx = (r.nextDouble() - 0.5) * 1.3,
      vy = -0.9 - r.nextDouble() * 0.9,
      spin = (r.nextDouble() - 0.5) * 14,
      size = 6 + r.nextDouble() * 7,
      color = confettiColors[r.nextInt(confettiColors.length)],
      round = r.nextInt(3) == 0;
  final double x, vx, vy, spin, size;
  final Color color;
  final bool round;
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..forward().whenComplete(() => widget.onDone?.call());
  late final List<_Piece> _pieces;

  @override
  void initState() {
    super.initState();
    final r = math.Random(widget.seed);
    _pieces = List.generate(widget.pieces, (_) => _Piece(r));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: CustomPaint(painter: _ConfettiPainter(_c, _pieces)),
  );
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.pieces) : super(repaint: t);
  final Animation<double> t;
  final List<_Piece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    final s = t.value * 2.6; // seconds
    final fade = t.value < 0.75 ? 1.0 : (1 - t.value) / 0.25;
    final paint = Paint();
    for (final p in pieces) {
      // Thrown up from the middle, then falling with a little air drag.
      final x = (p.x + p.vx * s * 0.45) * size.width;
      final y = (0.42 + p.vy * s * 0.55 + 0.55 * s * s * 0.5) * size.height;
      if (y > size.height + 20) continue;
      paint.color = p.color.withValues(alpha: fade.clamp(0, 1));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * s);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2.4, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.45,
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}

/// "+20 XP" rising and fading near the top of the screen.
void showXpFloat(BuildContext context, int xp, {String? label}) {
  if (xp <= 0) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final top = MediaQuery.of(context).padding.top + 90;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Positioned(
      top: top,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1400),
          onEnd: entry.remove,
          builder: (context, t, child) => Opacity(
            opacity: t < 0.15 ? t / 0.15 : (t > 0.7 ? (1 - t) / 0.3 : 1),
            child: Transform.translate(
              offset: Offset(0, -50 * Curves.easeOut.transform(t)),
              child: Transform.scale(
                scale:
                    0.8 + 0.3 * Curves.elasticOut.transform(math.min(1, t * 2)),
                child: child,
              ),
            ),
          ),
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: XpChip(xp: xp, label: label),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
}

class XpChip extends StatelessWidget {
  const XpChip({super.key, required this.xp, this.label});
  final int xp;
  final String? label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFFFB627), Color(0xFFFF7A2F)],
      ),
      borderRadius: BorderRadius.circular(30),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33FF7A2F),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bolt, color: Colors.white, size: 22),
          const SizedBox(width: 4),
          Text(
            label == null ? '+$xp XP' : '+$xp XP · $label',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    ),
  );
}

/// A number that counts up (or down) to its new value.
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({
    super.key,
    required this.value,
    this.style,
    this.suffix = '',
    this.duration = const Duration(milliseconds: 700),
  });
  final int value;
  final TextStyle? style;
  final String suffix;
  final Duration duration;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: value.toDouble()),
    duration: _still(context) ? Duration.zero : duration,
    curve: Curves.easeOutCubic,
    builder: (context, v, _) => Text('${v.round()}$suffix', style: style),
  );
}

/// Fades and slides a child in when it first appears; [index] staggers it.
class Entrance extends StatelessWidget {
  const Entrance({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (_still(context)) return child;
    final delay = math.min(index, 8) * 70;
    final total = 380 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 24 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Gently grows and shrinks a few times to draw the eye, then rests.
class Pulse extends StatefulWidget {
  const Pulse({
    super.key,
    required this.child,
    this.times = 3,
    this.scale = 1.06,
    this.active = true,
  });
  final Widget child;
  final int times;
  final double scale;
  final bool active;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  int _left = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _start();
  }

  @override
  void didUpdateWidget(Pulse old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _start();
  }

  void _start() {
    if (!widget.active || _still(context) || _c.isAnimating) return;
    _left = widget.times;
    _run();
  }

  void _run() {
    if (!mounted || _left <= 0) return;
    _left--;
    _c.forward(from: 0).whenComplete(_run);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) {
      final k = math.sin(_c.value * math.pi);
      return Transform.scale(scale: 1 + (widget.scale - 1) * k, child: child);
    },
    child: widget.child,
  );
}

/// Wiggles a few times, like a present that wants to be opened.
class Wiggle extends StatefulWidget {
  const Wiggle({super.key, required this.child, this.active = true});
  final Widget child;
  final bool active;

  @override
  State<Wiggle> createState() => _WiggleState();
}

class _WiggleState extends State<Wiggle> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.active && !_still(context) && !_c.isAnimating) {
      _c.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(Wiggle old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active && !_still(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) {
      // Three short shakes, each followed by a rest.
      final phase = (_c.value * 3) % 1;
      final a = phase < 0.4 ? math.sin(phase / 0.4 * math.pi * 4) * 0.12 : 0.0;
      return Transform.rotate(angle: a * (1 - _c.value * 0.5), child: child);
    },
    child: widget.child,
  );
}

/// A flame that flickers for a moment when the streak is alive.
class StreakFlame extends StatelessWidget {
  const StreakFlame({super.key, required this.lit, this.size = 22});
  final bool lit;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      Icons.local_fire_department,
      size: size,
      color: lit ? const Color(0xFFFF8A00) : Colors.grey,
    );
    return lit ? Pulse(times: 4, scale: 1.18, child: icon) : icon;
  }
}

/// The combo counter shown during review: "🔥 7 liền".
class ComboBadge extends StatelessWidget {
  const ComboBadge({super.key, required this.combo});
  final int combo;

  @override
  Widget build(BuildContext context) {
    final show = combo >= 2;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      transitionBuilder: (child, a) => ScaleTransition(
        scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
        child: FadeTransition(opacity: a, child: child),
      ),
      child: !show
          ? const SizedBox(key: ValueKey(0), height: 32)
          : Container(
              key: ValueKey(combo),
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: combo >= 10
                      ? const [Color(0xFFFF3D71), Color(0xFFFF8A00)]
                      : const [Color(0xFFFF8A00), Color(0xFFFFC23F)],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🔥', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 4),
                  Text(
                    'Combo $combo',
                    key: const Key('combo'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
