import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Calm, procedurally drawn moving backgrounds. They are our own drawings (no third-party footage, so no
/// licence questions) and every frame is a pure function of time [t] in seconds: the same painter feeds the
/// on-screen widget and the video renderer, so the video never depends on frame timing or the audio clock.
enum LiveScene { waves, rain, clouds, sunrise, sunset, stars, birds, wind }

const Map<LiveScene, String> kLiveSceneNames = <LiveScene, String>{
  LiveScene.waves: 'أمواج البحر',
  LiveScene.rain: 'المطر',
  LiveScene.clouds: 'الغيوم',
  LiveScene.sunrise: 'الشروق',
  LiveScene.sunset: 'الغروب',
  LiveScene.stars: 'النجوم',
  LiveScene.birds: 'الطيور',
  LiveScene.wind: 'الرياح والأشجار',
};

/// Global on/off (battery saver). Persisted by [LiveBackgrounds.load]/[LiveBackgrounds.save].
class LiveBackgrounds {
  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
  static const String _key = 'live_backgrounds';

  /// flutter_test sets FLUTTER_TEST; there the scenes stay still (a running ticker would stop pumpAndSettle)
  /// unless a test of the animation itself sets this.
  @visibleForTesting
  static bool forceAnimateInTests = false;
  static bool get _underTest => !forceAnimateInTests && Platform.environment.containsKey('FLUTTER_TEST');

  static void load(SharedPreferences p) => enabled.value = p.getBool(_key) ?? true;

  static Future<void> save(SharedPreferences p, bool v) async {
    enabled.value = v;
    await p.setBool(_key, v);
  }
}

/// Deterministic pseudo-random in [0,1) from an integer seed.
double _h(int n) {
  var x = (n * 374761393 + 668265263) & 0x7fffffff;
  x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff;
  x = x ^ (x >> 16);
  return (x & 0xffff) / 65536.0;
}

/// Paints [scene] at time [t] (seconds) over the whole [size]. No state, no randomness other than [_h].
void paintLiveScene(Canvas c, Size size, LiveScene scene, double t) {
  final w = size.width, h = size.height;
  final rect = Offset.zero & size;
  Paint grad(List<Color> cs, {List<double>? stops}) => Paint()
    ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cs, stops: stops).createShader(rect);

  switch (scene) {
    case LiveScene.waves:
      c.drawRect(rect, grad(const <Color>[Color(0xFF0B3C5D), Color(0xFF1B6A8F), Color(0xFF7FC8D9)], stops: const <double>[0, 0.55, 1]));
      for (var l = 0; l < 5; l++) {
        final base = h * (0.42 + l * 0.115);
        final amp = h * (0.012 + l * 0.004);
        final sp = 0.35 + l * 0.12;
        final path = Path()..moveTo(0, h);
        for (double x = 0; x <= w + 8; x += 8) {
          final y = base + math.sin(x / w * (5 + l) + t * sp + l * 1.7) * amp + math.sin(x / w * 11 - t * sp * 0.7) * amp * 0.35;
          path.lineTo(x, y);
        }
        path.lineTo(w, h);
        path.close();
        c.drawPath(path, Paint()..color = Color.lerp(const Color(0xFF3E9BB8), const Color(0xFF06263D), l / 4)!.withValues(alpha: 0.55));
      }
      break;
    case LiveScene.rain:
      c.drawRect(rect, grad(const <Color>[Color(0xFF1F2A36), Color(0xFF3A4B5C), Color(0xFF55697B)]));
      final p = Paint()..strokeCap = StrokeCap.round;
      for (var i = 0; i < 110; i++) {
        final sp = 0.55 + _h(i * 3 + 1) * 0.6;
        final len = h * (0.025 + _h(i * 3 + 2) * 0.03);
        final x0 = _h(i * 3) * (w + 60) - 30;
        final y = ((_h(i * 7 + 5) + t * sp * 0.9) % 1.0) * (h + len) - len;
        final x = x0 - y * 0.12;
        p
          ..color = Colors.white.withValues(alpha: 0.18 + 0.30 * sp / 1.15)
          ..strokeWidth = 1.0 + sp;
        c.drawLine(Offset(x, y), Offset(x - len * 0.12, y + len), p);
      }
      // Soft ground mist: fades in smoothly from transparent (no hard horizon line).
      c.drawRect(rect, grad(const <Color>[Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x14FFFFFF), Color(0x2EFFFFFF)], stops: const <double>[0, 0.5, 0.78, 1]));
      break;
    case LiveScene.clouds:
      c.drawRect(rect, grad(const <Color>[Color(0xFF3D7DC0), Color(0xFF8FBDE6), Color(0xFFD6E8F7)]));
      for (var i = 0; i < 7; i++) {
        final sp = 0.012 + _h(i + 40) * 0.018;
        final cw = w * (0.38 + _h(i + 10) * 0.35);
        final x = ((_h(i) + t * sp) % 1.0) * (w + cw * 2) - cw;
        final y = h * (0.1 + _h(i + 20) * 0.62);
        final soft = Paint()
          ..color = Colors.white.withValues(alpha: 0.5 + _h(i + 30) * 0.3)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, cw * 0.06);
        for (var k = 0; k < 5; k++) {
          final r = cw * (0.13 + _h(i * 9 + k) * 0.1);
          c.drawCircle(Offset(x + (k - 2) * cw * 0.17, y + math.sin(k * 1.3 + i) * cw * 0.04), r, soft);
        }
      }
      break;
    case LiveScene.sunrise:
    case LiveScene.sunset:
      final rise = scene == LiveScene.sunrise;
      // Slow breathing glow plus a very gradual rise/set that eases back (never jumps).
      final k = 0.5 + 0.5 * math.sin(t * 0.09 - math.pi / 2); // 0..1 slowly
      final sky = rise
          ? <Color>[Color.lerp(const Color(0xFF2B2A5E), const Color(0xFF5B6FB5), k)!, Color.lerp(const Color(0xFFB0607A), const Color(0xFFF2A65A), k)!, const Color(0xFFFFD58A)]
          : <Color>[Color.lerp(const Color(0xFF3A2150), const Color(0xFF6A3B7A), 1 - k)!, Color.lerp(const Color(0xFFD9573F), const Color(0xFFEE8A4A), 1 - k)!, const Color(0xFFFFC36B)];
      c.drawRect(rect, grad(sky, stops: const <double>[0, 0.62, 1]));
      final sunY = h * (rise ? 0.70 - 0.22 * k : 0.52 + 0.20 * k);
      final sunC = Offset(w * 0.5, sunY);
      final glow = Paint()
        ..shader = RadialGradient(colors: <Color>[const Color(0xFFFFF1C4).withValues(alpha: 0.95), const Color(0xFFFFB766).withValues(alpha: 0.35), const Color(0x00FFB766)], stops: const <double>[0.0, 0.35, 1])
            .createShader(Rect.fromCircle(center: sunC, radius: w * (0.62 + 0.03 * math.sin(t * 0.8))));
      c.drawCircle(sunC, w * 0.66, glow);
      c.drawCircle(sunC, w * 0.085, Paint()..color = const Color(0xFFFFF6DC));
      final hills = Path()..moveTo(0, h);
      for (double x = 0; x <= w + 8; x += 8) {
        hills.lineTo(x, h * 0.80 + math.sin(x / w * 3.1 + 0.6) * h * 0.03 + math.sin(x / w * 7.3) * h * 0.012);
      }
      hills.lineTo(w, h);
      hills.close();
      c.drawPath(hills, Paint()..color = const Color(0xFF1B1530).withValues(alpha: 0.92));
      break;
    case LiveScene.stars:
      c.drawRect(rect, grad(const <Color>[Color(0xFF050B1E), Color(0xFF0E1A3D), Color(0xFF223566)]));
      final p = Paint();
      for (var i = 0; i < 150; i++) {
        final drift = t * 0.004 * (0.4 + _h(i + 3));
        final x = ((_h(i * 2) + drift) % 1.0) * w;
        final y = _h(i * 2 + 1) * h * 0.92;
        final tw = 0.5 + 0.5 * math.sin(t * (0.6 + _h(i + 90) * 1.6) + i);
        final r = 0.6 + _h(i + 50) * 1.7;
        p.color = Colors.white.withValues(alpha: 0.25 + 0.7 * tw * (0.4 + _h(i + 70) * 0.6));
        c.drawCircle(Offset(x, y), r, p);
      }
      // One shooting star every ~9 s, brief and faint.
      final cycle = (t % 9.0) / 9.0;
      if (cycle < 0.09) {
        final f = cycle / 0.09;
        final id = (t ~/ 9);
        final sx = w * (0.15 + _h(id) * 0.6) + f * w * 0.25, sy = h * (0.05 + _h(id + 5) * 0.3) + f * h * 0.12;
        final line = Paint()
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(colors: <Color>[Colors.white.withValues(alpha: 0.9 * (1 - f)), Colors.transparent])
              .createShader(Rect.fromPoints(Offset(sx, sy), Offset(sx - w * 0.12, sy - h * 0.05)));
        c.drawLine(Offset(sx, sy), Offset(sx - w * 0.12, sy - h * 0.05), line);
      }
      break;
    case LiveScene.birds:
      c.drawRect(rect, grad(const <Color>[Color(0xFF5E9BD1), Color(0xFFA9D1EC), Color(0xFFF6E7C8)]));
      final cl = Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
      for (var i = 0; i < 3; i++) {
        final x = ((_h(i + 60) + t * 0.01) % 1.0) * (w + 300) - 150;
        c.drawOval(Rect.fromCenter(center: Offset(x, h * (0.18 + i * 0.2)), width: w * 0.6, height: h * 0.07), cl);
      }
      final bp = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF263A55).withValues(alpha: 0.85);
      for (var i = 0; i < 9; i++) {
        final sp = 0.028 + _h(i + 1) * 0.03;
        final size0 = w * (0.025 + _h(i + 2) * 0.03);
        final x = ((_h(i + 3) + t * sp) % 1.0) * (w + size0 * 6) - size0 * 3;
        final y = h * (0.15 + _h(i + 4) * 0.5) + math.sin(t * 0.5 + i) * h * 0.012;
        final flap = math.sin(t * (3.2 + _h(i + 5)) + i * 2.1);
        bp.strokeWidth = size0 * 0.16;
        final wing = size0 * (0.35 + 0.65 * flap);
        final path = Path()
          ..moveTo(x - size0, y - wing * 0.9)
          ..quadraticBezierTo(x - size0 * 0.45, y - wing * 0.1, x, y)
          ..quadraticBezierTo(x + size0 * 0.45, y - wing * 0.1, x + size0, y - wing * 0.9);
        c.drawPath(path, bp);
      }
      break;
    case LiveScene.wind:
      c.drawRect(rect, grad(const <Color>[Color(0xFF6FA8A0), Color(0xFFC9D9A5), Color(0xFFF3E2B3)]));
      c.drawRect(Rect.fromLTWH(0, h * 0.78, w, h * 0.22), Paint()..color = const Color(0xFF3E5E3A));
      final sway = math.sin(t * 0.9) * 0.6 + math.sin(t * 0.37 + 1) * 0.4; // gust
      for (var i = 0; i < 5; i++) {
        final bx = w * (0.08 + i * 0.22 + _h(i + 80) * 0.06);
        final th = h * (0.22 + _h(i + 81) * 0.14);
        final top = Offset(bx + sway * w * 0.025 * (0.6 + _h(i + 82)), h * 0.80 - th);
        final trunk = Paint()
          ..color = const Color(0xFF3B2B1F)
          ..strokeWidth = w * 0.016
          ..strokeCap = StrokeCap.round;
        c.drawLine(Offset(bx, h * 0.80), top, trunk);
        final leaf = Paint()..color = Color.lerp(const Color(0xFF2F5D3A), const Color(0xFF4E8A4A), _h(i + 83))!.withValues(alpha: 0.95);
        for (var k = 0; k < 5; k++) {
          final a = k * 1.26 + i;
          c.drawCircle(top + Offset(math.cos(a) * w * 0.05 + sway * w * 0.008 * k, math.sin(a) * w * 0.04 - w * 0.02), w * (0.06 + _h(i * 5 + k) * 0.025), leaf);
        }
      }
      final grass = Paint()
        ..color = const Color(0xFF2B4A2D)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 70; i++) {
        final gx = _h(i + 200) * w, gh = h * (0.015 + _h(i + 300) * 0.03);
        c.drawLine(Offset(gx, h * 0.80 + _h(i + 400) * h * 0.18), Offset(gx + sway * gh * 0.6, h * 0.80 + _h(i + 400) * h * 0.18 - gh), grass);
      }
      final lp = Paint()..color = const Color(0xFF7A9A3A).withValues(alpha: 0.8);
      for (var i = 0; i < 12; i++) {
        final x = ((_h(i + 500) + t * (0.05 + _h(i + 501) * 0.05)) % 1.0) * (w + 40) - 20;
        final y = h * (0.2 + _h(i + 502) * 0.55) + math.sin(t * 1.3 + i) * h * 0.02;
        c.save();
        c.translate(x, y);
        c.rotate(t * 1.5 + i);
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: 9, height: 4), lp);
        c.restore();
      }
      break;
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.scene, this.t) : super(repaint: t);
  final LiveScene scene;
  final ValueNotifier<double> t;
  @override
  void paint(Canvas canvas, Size size) => paintLiveScene(canvas, size, scene, t.value);
  @override
  bool shouldRepaint(_ScenePainter old) => old.scene != scene;
}

/// A [scene] filling its parent. Animates only while [animate], the global switch and the OS/app motion
/// settings all allow it; otherwise it shows one fixed frame (no ticker runs, so no battery cost).
class LiveBackground extends StatefulWidget {
  const LiveBackground({super.key, required this.scene, this.animate = true, this.child});
  final LiveScene scene;
  final bool animate;
  final Widget? child;
  @override
  State<LiveBackground> createState() => _LiveBackgroundState();
}

class _LiveBackgroundState extends State<LiveBackground> with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _t = ValueNotifier<double>(_stillFrame);
  static const double _stillFrame = 4.0;
  Ticker? _ticker;
  bool _running = false;

  void _sync(bool want) {
    if (want == _running) return;
    _running = want;
    if (want) {
      _ticker ??= createTicker((d) => _t.value = _stillFrame + d.inMicroseconds / 1e6);
      _ticker!.start();
    } else {
      _ticker?.stop();
      _t.value = _stillFrame;
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    final osReduced = (media?.disableAnimations ?? false) || (media?.accessibleNavigation ?? false);
    return ValueListenableBuilder<bool>(
      valueListenable: LiveBackgrounds.enabled,
      builder: (context, on, _) {
        final want = on && widget.animate && !osReduced && !LiveBackgrounds._underTest && TickerMode.of(context);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _sync(want);
        });
        return ClipRect(
          child: RepaintBoundary(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 700),
            child: CustomPaint(
              key: ValueKey<LiveScene>(widget.scene),
              painter: _ScenePainter(widget.scene, _t),
              child: widget.child == null ? const SizedBox.expand() : SizedBox.expand(child: widget.child),
            ),
          ),
          ),
        );
      },
    );
  }
}
