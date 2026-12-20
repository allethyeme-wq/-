import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'glass.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

/// Decorative pattern for hero panels. Each occasion theme has its own ornament id (themes.json), so the same
/// panel looks different per theme in structure, not only in colour.
class OrnamentPainter extends CustomPainter {
  const OrnamentPainter(this.ornament, this.color);
  final String ornament;
  final Color color;

  double _r(int i) => ((i * 7919 + 104729) % 1000) / 1000; // deterministic pseudo-random in [0,1)

  @override
  void paint(Canvas canvas, Size s) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final fill = Paint()..color = color;
    switch (ornament) {
      case 'stars':
        for (var i = 0; i < 26; i++) {
          _star4(canvas, Offset(_r(i) * s.width, _r(i + 50) * s.height), 3 + _r(i + 9) * 6, fill);
        }
      case 'night_sky':
        for (var i = 0; i < 38; i++) {
          canvas.drawCircle(Offset(_r(i + 3) * s.width, _r(i + 71) * s.height), 0.8 + _r(i) * 1.6, fill);
        }
        _crescent(canvas, Offset(s.width * 0.86, s.height * 0.26), 20, fill);
      case 'lanterns':
        for (var i = 0; i < 6; i++) {
          final x = s.width * (0.1 + i * 0.16);
          final h = 14 + _r(i) * 30;
          canvas.drawLine(Offset(x, 0), Offset(x, h), stroke);
          final body = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, h + 12), width: 14, height: 22), const Radius.circular(5));
          canvas.drawRRect(body, stroke);
          canvas.drawLine(Offset(x, h + 1), Offset(x, h + 23), stroke);
        }
      case 'confetti':
        for (var i = 0; i < 30; i++) {
          canvas.save();
          canvas.translate(_r(i + 5) * s.width, _r(i + 33) * s.height);
          canvas.rotate(_r(i) * math.pi);
          if (i.isEven) {
            canvas.drawRect(const Rect.fromLTWH(0, 0, 8, 3.5), fill);
          } else {
            canvas.drawCircle(Offset.zero, 2.6, fill);
          }
          canvas.restore();
        }
      case 'sand_dunes':
        for (var k = 0; k < 4; k++) {
          final p = Path()..moveTo(0, s.height);
          for (double x = 0; x <= s.width; x += 6) {
            p.lineTo(x, s.height * (0.52 + k * 0.13) + math.sin(x / (46 + k * 12) + k) * (9 + k * 3));
          }
          p.lineTo(s.width, s.height);
          canvas.drawPath(p, stroke);
        }
      case 'arches':
        const w = 44.0;
        for (double x = 0; x < s.width + w; x += w) {
          final p = Path()
            ..moveTo(x, s.height)
            ..lineTo(x, s.height - 26)
            ..arcToPoint(Offset(x + w, s.height - 26), radius: const Radius.circular(w / 2), clockwise: true)
            ..lineTo(x + w, s.height);
          canvas.drawPath(p, stroke);
        }
      case 'sunset_rays':
        final c = Offset(s.width * 0.88, s.height * 0.12);
        for (var i = 0; i < 16; i++) {
          final a = math.pi / 2 + i * (math.pi / 2 / 15);
          canvas.drawLine(c + Offset(math.cos(a) * 26, math.sin(a) * 26), c + Offset(math.cos(a) * s.width, math.sin(a) * s.width), stroke);
        }
        canvas.drawCircle(c, 20, stroke);
      case 'crescent_path':
        for (var i = 0; i < 7; i++) {
          _crescent(canvas, Offset(s.width * (0.08 + i * 0.14), s.height * (0.78 - i * 0.1)), 6 + i * 1.6, fill);
        }
      default: // none / geometric: eight-point star lattice (the Mishkat base)
        const step = 46.0;
        for (double y = 0; y < s.height + step; y += step) {
          for (double x = 0; x < s.width + step; x += step) {
            final c = Offset(x + (y / step).floor() % 2 * step / 2, y);
            final p = Path();
            for (var i = 0; i < 8; i++) {
              final r = i.isEven ? 16.0 : 8.0;
              final a = i * math.pi / 4 - math.pi / 8;
              final pt = c + Offset(r * math.cos(a), r * math.sin(a));
              i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
            }
            p.close();
            canvas.drawPath(p, stroke);
          }
        }
    }
  }

  void _star4(Canvas c, Offset o, double r, Paint p) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final rr = i.isEven ? r : r * 0.35;
      final a = i * math.pi / 4;
      final pt = o + Offset(rr * math.cos(a), rr * math.sin(a));
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    c.drawPath(path..close(), p);
  }

  void _crescent(Canvas c, Offset o, double r, Paint p) {
    final a = Path()..addOval(Rect.fromCircle(center: o, radius: r));
    final b = Path()..addOval(Rect.fromCircle(center: o + Offset(r * 0.45, -r * 0.1), radius: r * 0.85));
    c.drawPath(Path.combine(PathOperation.difference, a, b), p);
  }

  @override
  bool shouldRepaint(OrnamentPainter old) => old.ornament != ornament || old.color != color;
}

ShapeBorder _surface(MishkatThemeSpec spec, {Color? border}) => spec.isBase
    ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: BorderSide(color: border ?? Colors.transparent))
    : mishkatSurfaceShape(spec.button, borderColor: border, borderWidth: border == null ? 0 : 1);

/// Gradient hero with the theme's ornament; shape follows the theme's button template.
class HeroPanel extends StatelessWidget {
  const HeroPanel({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.minHeight = 0});
  final Widget child;
  final EdgeInsets padding;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final spec = context.mishkat;
    final p = spec.palette;
    final decorative = MishkatMotion.of(context).decorative;
    final shape = _surface(spec);
    return Container(
      decoration: ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: <Color>[p.primary, p.primaryEnd]),
        shadows: <BoxShadow>[BoxShadow(color: p.primary.withValues(alpha: 0.28), blurRadius: 22, offset: const Offset(0, 10))],
      ),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: DecoratedBox(
          decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.center, colors: <Color>[Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0)])),
          child: CustomPaint(
          foregroundPainter: decorative ? OrnamentPainter(spec.ornament, p.onPrimary.withValues(alpha: 0.13)) : null,
          child: ConstrainedBox(constraints: BoxConstraints(minHeight: minHeight), child: Padding(padding: padding, child: child)),
        ),
        ),
      ),
    );
  }
}

/// Icon in a badge whose silhouette follows the theme template.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.size = 42, this.filled = false});
  final IconData icon;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final spec = context.mishkat;
    final p = spec.palette;
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        shape: spec.isBase ? const CircleBorder() : mishkatIconBadgeShape(spec.button),
        color: filled ? p.primary : p.primary.withValues(alpha: 0.12),
      ),
      child: Icon(icon, size: size * 0.52, color: filled ? p.onPrimary : p.primary),
    );
  }
}

/// A titled card: icon badge + title row, then content. Shape/outline follow the theme template.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, this.icon, required this.child, this.accent = false, this.padding = const EdgeInsets.all(18)});
  final String? title;
  final IconData? icon;
  final Widget child;
  final bool accent;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final spec = context.mishkat;
    final p = spec.palette;
    final tt = Theme.of(context).textTheme;
    final shape = _surface(spec, border: accent ? p.accent.withValues(alpha: 0.5) : glassEdge(p));
    return GlassSurface(
      shape: shape,
      tint: accent ? Color.lerp(p.surface, p.accent, 0.18) : null,
      child: Padding(
        padding: padding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: <Widget>[
                if (icon != null) ...<Widget>[IconBadge(icon!, size: 34), const SizedBox(width: 10)],
                Expanded(child: Text(title!, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: p.textPrimary))),
              ]),
            ),
          child,
        ]),
      ),
    );
  }
}

/// Small rounded status chip (e.g. "قيد التدقيق", "موثّق").
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.icon, this.tone = ChipTone.neutral});
  final String label;
  final IconData? icon;
  final ChipTone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final c = switch (tone) { ChipTone.good => p.primary, ChipTone.warn => p.accent, ChipTone.neutral => p.textSecondary };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
        if (icon != null) ...<Widget>[Icon(icon, size: 14, color: p.textPrimary), const SizedBox(width: 5)],
        Flexible(child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: p.textPrimary, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

enum ChipTone { good, warn, neutral }

/// Staggered entrance (fade + rise); no-op under reduced motion.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (MishkatMotion.of(context).reduced) return child;
    final delay = (index * 60).clamp(0, 420);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + delay),
      curve: Interval(delay / (380 + delay), 1, curve: Curves.easeOutCubic),
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 18), child: c)),
      child: child,
    );
  }
}

/// Tappable surface with the theme's press feel (bounce for soft shapes, snap for bevel).
class PressCard extends StatefulWidget {
  const PressCard({super.key, required this.child, required this.onTap, this.color});
  final Widget child;
  final VoidCallback onTap;
  final Color? color;

  @override
  State<PressCard> createState() => _PressCardState();
}

class _PressCardState extends State<PressCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final spec = context.mishkat;
    final feel = mishkatPressFeel(spec.button);
    final shape = _surface(spec, border: glassEdge(spec.palette));
    return AnimatedScale(
      scale: _down ? feel.scale : 1,
      duration: feel.duration,
      curve: feel.curve,
      child: GlassSurface(
        shape: shape,
        tint: widget.color,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            customBorder: shape,
            onTap: widget.onTap,
            onHighlightChanged: (v) => setState(() => _down = v),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
