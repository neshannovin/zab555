import 'dart:math';
import 'package:flutter/material.dart';
import '../core/store.dart';

// =====================================================================
//  v3 «کهکشان» (Galaxy) theme – a living deep-space backdrop:
//   • deep-space gradient + three drifting nebula clouds (violet, magenta,
//     cyan) that breathe slowly
//   • a 3-layer parallax starfield (≈220 stars) with independent twinkle
//   • a rotating two-arm spiral galaxy and a ringed neon planet
//   • shooting stars every few seconds
//   • touch anywhere → a «warp burst» of rings and sparks at your finger
//  Everything is one CustomPainter inside a RepaintBoundary, so the UI on
//  top stays smooth. The motion can be switched off (Space.animate).
// =====================================================================

class Space {
  static const void0 = Color(0xFF04030D);
  static const deep = Color(0xFF0A0826);
  static const violet = Color(0xFF8B5CFF);
  static const magenta = Color(0xFFFF3DCB);
  static const cyan = Color(0xFF22E3FF);
  static const gold = Color(0xFFFFD166);
  static const ink = Color(0xFFEDEBFF);
  static const inkSoft = Color(0xFFB7B2E6);
  static const glass = Color(0xC4131036);
  static const glassStrong = Color(0xEE120F33);
  static const hero = [Color(0xFF3B1BB3), Color(0xFF8B5CFF), Color(0xFFFF3DCB)];

  static final ValueNotifier<bool> animate = ValueNotifier<bool>(true);
  static void load() => animate.value = Store.p.getBool('space_anim') ?? true;
  static void setAnimate(bool v) {
    animate.value = v;
    Store.p.setBool('space_anim', v);
  }
}

class _Star {
  final double x, y, r, phase, speed;
  final int layer;
  final Color color;
  const _Star(this.x, this.y, this.r, this.phase, this.speed, this.layer, this.color);
}

class _Burst {
  final Offset at;
  final double born;
  _Burst(this.at, this.born);
}

class SpaceBackdrop extends StatefulWidget {
  final Widget child;
  const SpaceBackdrop({super.key, required this.child});
  @override
  State<SpaceBackdrop> createState() => _SpaceBackdropState();
}

class _SpaceBackdropState extends State<SpaceBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController ctrl;
  late final List<_Star> stars;
  final bursts = <_Burst>[];
  final watch = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    final rnd = Random(42);
    const tints = [Colors.white, Color(0xFFCFC8FF), Color(0xFFBFF6FF), Color(0xFFFFE3F6), Color(0xFFFFF2C2)];
    stars = List.generate(220, (i) {
      final layer = i % 3;
      return _Star(rnd.nextDouble(), rnd.nextDouble(), (layer == 0 ? 0.6 : (layer == 1 ? 1.0 : 1.6)) * (0.6 + rnd.nextDouble() * 0.8), rnd.nextDouble() * pi * 2,
          0.6 + rnd.nextDouble() * 2.2, layer, tints[rnd.nextInt(tints.length)]);
    });
    ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 60));
    Space.animate.addListener(_sync);
    _sync();
  }

  void _sync() {
    if (Space.animate.value) {
      ctrl.repeat();
    } else {
      ctrl.stop();
    }
  }

  @override
  void dispose() {
    Space.animate.removeListener(_sync);
    ctrl.dispose();
    super.dispose();
  }

  double get _t => watch.elapsedMilliseconds / 1000.0;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) {
        if (!Space.animate.value) return;
        bursts.add(_Burst(e.localPosition, _t));
        if (bursts.length > 6) bursts.removeAt(0);
      },
      child: Stack(children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: ctrl,
              builder: (context, _) => CustomPaint(painter: _SpacePainter(stars, Space.animate.value ? _t : 12.0, bursts)),
            ),
          ),
        ),
        Positioned.fill(child: widget.child),
      ]),
    );
  }
}

class _SpacePainter extends CustomPainter {
  final List<_Star> stars;
  final double t;
  final List<_Burst> bursts;
  _SpacePainter(this.stars, this.t, this.bursts);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    final rect = Offset.zero & size;
    // deep space
    canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Space.void0, Space.deep, Color(0xFF120A33)]).createShader(rect));
    // nebulae
    void nebula(double cx, double cy, double r, Color c, int a) {
      final o = Offset(cx, cy);
      canvas.drawCircle(
          o,
          r,
          Paint()
            ..shader = RadialGradient(colors: [c.withAlpha(a), c.withAlpha(a ~/ 3), c.withAlpha(0)], stops: const [0, 0.45, 1]).createShader(Rect.fromCircle(center: o, radius: r)));
    }

    final m = max(w, h);
    nebula(w * (0.22 + 0.05 * sin(t * 0.05)), h * (0.18 + 0.04 * cos(t * 0.04)), m * (0.55 + 0.04 * sin(t * 0.3)), Space.violet, 70);
    nebula(w * (0.85 + 0.04 * cos(t * 0.045)), h * (0.42 + 0.05 * sin(t * 0.035)), m * (0.45 + 0.03 * cos(t * 0.25)), Space.magenta, 46);
    nebula(w * (0.35 + 0.05 * sin(t * 0.03)), h * (0.88 + 0.03 * cos(t * 0.05)), m * 0.5, Space.cyan, 34);

    // spiral galaxy (top-right)
    final gc = Offset(w * 0.82, h * 0.13);
    final gr = min(w, h) * 0.16;
    final rot = t * 0.06;
    final gp = Paint();
    for (var arm = 0; arm < 2; arm++) {
      for (var i = 0; i < 140; i++) {
        final k = i / 140.0;
        final ang = rot + arm * pi + k * 4.2;
        final rr = gr * k;
        final jitter = sin(i * 12.9898 + arm * 78.233) * gr * 0.05;
        final p = gc + Offset(cos(ang) * (rr + jitter), sin(ang) * (rr + jitter) * 0.45);
        gp.color = Color.lerp(const Color(0xFFFFF4D6), Space.violet, k)!.withAlpha((210 * (1 - k)).round().clamp(20, 210));
        canvas.drawCircle(p, 1.4 * (1 - k) + 0.4, gp);
      }
    }
    canvas.drawCircle(
        gc,
        gr * 0.25,
        Paint()
          ..shader = RadialGradient(colors: [const Color(0xFFFFF4D6).withAlpha(230), Space.violet.withAlpha(0)]).createShader(Rect.fromCircle(center: gc, radius: gr * 0.25)));

    // stars (parallax drift + twinkle)
    final sp = Paint();
    for (final s in stars) {
      final drift = t * (0.002 + s.layer * 0.004);
      final x = ((s.x + drift) % 1.0) * w;
      final y = ((s.y + drift * 0.35) % 1.0) * h;
      final tw = 0.55 + 0.45 * sin(t * s.speed + s.phase);
      sp.color = s.color.withAlpha((255 * tw).round().clamp(30, 255));
      canvas.drawCircle(Offset(x, y), s.r, sp);
      if (s.layer == 2 && tw > 0.9) {
        final g = Paint()
          ..color = s.color.withAlpha(90)
          ..strokeWidth = 0.8;
        canvas.drawLine(Offset(x - s.r * 3, y), Offset(x + s.r * 3, y), g);
        canvas.drawLine(Offset(x, y - s.r * 3), Offset(x, y + s.r * 3), g);
      }
    }

    // ringed planet (bottom-left)
    final pc = Offset(w * 0.1, h * 0.8 + 6 * sin(t * 0.4));
    final pr = min(w, h) * 0.11;
    final ring = Rect.fromCenter(center: pc, width: pr * 3.3, height: pr * 0.9);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = pr * 0.12
      ..shader = const LinearGradient(colors: [Space.cyan, Space.violet, Space.magenta]).createShader(ring);
    canvas.save();
    canvas.translate(pc.dx, pc.dy);
    canvas.rotate(-0.35);
    canvas.translate(-pc.dx, -pc.dy);
    canvas.drawArc(ring, pi, pi, false, ringPaint..color = Colors.white.withAlpha(150)); // back half
    canvas.drawCircle(
        pc,
        pr,
        Paint()
          ..shader = RadialGradient(center: const Alignment(-0.4, -0.5), colors: [const Color(0xFF9EF0FF), const Color(0xFF5B3BE8), const Color(0xFF1A0E4A)], stops: const [0, 0.55, 1])
              .createShader(Rect.fromCircle(center: pc, radius: pr)));
    canvas.drawCircle(pc, pr * 1.25, Paint()..shader = RadialGradient(colors: [Space.cyan.withAlpha(60), Space.cyan.withAlpha(0)]).createShader(Rect.fromCircle(center: pc, radius: pr * 1.25)));
    canvas.drawArc(ring, 0, pi, false, ringPaint); // front half
    canvas.restore();

    // shooting stars
    for (var k = 0; k < 2; k++) {
      final period = 7.0 + k * 4;
      final ph = ((t + k * 3.1) % period) / period;
      if (ph < 0.12) {
        final q = ph / 0.12;
        final sx = w * (0.15 + 0.5 * k) + q * w * 0.45;
        final sy = h * (0.05 + 0.12 * k) + q * h * 0.22;
        final tail = Offset(sx - w * 0.12, sy - h * 0.06);
        canvas.drawLine(
            tail,
            Offset(sx, sy),
            Paint()
              ..strokeWidth = 2
              ..strokeCap = StrokeCap.round
              ..shader = LinearGradient(colors: [Colors.white.withAlpha(0), Colors.white.withAlpha((230 * (1 - q)).round())]).createShader(Rect.fromPoints(tail, Offset(sx, sy))));
      }
    }

    // warp bursts
    for (final b in bursts) {
      final age = t - b.born;
      if (age < 0 || age > 1.2) continue;
      final q = age / 1.2;
      for (var i = 0; i < 3; i++) {
        final r = 12 + (q * 110) * (1 - i * 0.22);
        canvas.drawCircle(
            b.at,
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.2 * (1 - q)
              ..color = [Space.cyan, Space.violet, Space.magenta][i].withAlpha((200 * (1 - q)).round()));
      }
      final spark = Paint()..color = Colors.white.withAlpha((255 * (1 - q)).round());
      for (var i = 0; i < 12; i++) {
        final a = i * pi / 6 + b.born;
        canvas.drawCircle(b.at + Offset(cos(a), sin(a)) * (q * 90), 2 * (1 - q) + 0.5, spark);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SpacePainter old) => true;
}

/// Small rocket+planet icon used on the theme picker tile.
class GalaxyIcon extends StatelessWidget {
  final double size;
  const GalaxyIcon({super.key, this.size = 28});
  @override
  Widget build(BuildContext context) => Text('🪐', style: TextStyle(fontSize: size));
}
