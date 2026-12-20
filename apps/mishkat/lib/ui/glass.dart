import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

/// Glass design language ("زجاج مِشكاة"): ambient colour behind, translucent blurred surfaces on top,
/// hairline light edges. Blur is real (BackdropFilter) but small and capped for iPhone/Android performance;
/// it is switched off under reduced motion and the surface stays readable without it (tint is 55–65% opaque).
bool isDarkPalette(MishkatPalette p) => p.background.computeLuminance() < 0.3;

/// Soft static colour field painted behind every page so the glass has something to refract.
/// Painted once (radial gradients, no blur filter) inside a RepaintBoundary: no per-frame cost.
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({super.key, this.child});
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    return Stack(fit: StackFit.expand, children: <Widget>[
      RepaintBoundary(child: CustomPaint(painter: _BackdropPainter(p.background, p.primary, p.accent, isDarkPalette(p)))),
      if (child != null) child!,
    ]);
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter(this.bg, this.primary, this.accent, this.dark);
  final Color bg, primary, accent;
  final bool dark;

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = bg);
    void blob(Offset o, double r, Color col, double a) {
      c.drawCircle(
          o,
          r,
          Paint()
            ..shader = RadialGradient(colors: <Color>[col.withValues(alpha: a), col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: o, radius: r)));
    }

    final k = dark ? 0.34 : 0.22;
    blob(Offset(s.width * 0.9, s.height * 0.06), s.shortestSide * 0.95, primary, k);
    blob(Offset(s.width * 0.05, s.height * 0.42), s.shortestSide * 0.85, accent, k * 0.8);
    blob(Offset(s.width * 0.85, s.height * 0.86), s.shortestSide * 0.9, primary, k * 0.7);
  }

  @override
  bool shouldRepaint(_BackdropPainter o) => o.bg != bg || o.primary != primary || o.accent != accent || o.dark != dark;
}

/// Translucent blurred surface with a light edge. [shape] carries the theme's silhouette.
class GlassSurface extends StatelessWidget {
  const GlassSurface({super.key, required this.shape, required this.child, this.enabled = true, this.tint, this.sigma = 14});
  final ShapeBorder shape;
  final Widget child;
  final bool enabled;
  final Color? tint;
  final double sigma;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final p = context.mishkat.palette;
    final dark = isDarkPalette(p);
    final reduced = MishkatMotion.of(context).reduced;
    final base = (tint ?? p.surface).withValues(alpha: dark ? 0.55 : 0.64);
    final baseDeco = ShapeDecoration(
      shape: shape,
      color: base,
      shadows: <BoxShadow>[BoxShadow(color: p.primary.withValues(alpha: dark ? 0.0 : 0.07), blurRadius: 18, offset: const Offset(0, 8))],
    );
    final sheenDeco = ShapeDecoration(
      shape: shape,
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: <Color>[Colors.white.withValues(alpha: dark ? 0.10 : 0.50), Colors.white.withValues(alpha: dark ? 0.02 : 0.10)],
      ),
    );
    final body = DecoratedBox(decoration: baseDeco, child: DecoratedBox(decoration: sheenDeco, child: Material(type: MaterialType.transparency, child: child)));
    return ClipPath(
      clipper: ShapeBorderClipper(shape: shape),
      child: reduced ? body : BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma), child: body),
    );
  }
}

/// Hairline light edge used by glass surfaces (follows the theme's outline mode).
Color glassEdge(MishkatPalette p) => isDarkPalette(p) ? Colors.white.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.85);

class GlassNavItem {
  const GlassNavItem({required this.key, required this.icon, required this.label, required this.onTap, this.selected = false});
  final Key key;
  final Widget icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
}

/// Floating glass tab bar. Only the selected item shows its label (others use tooltip + semantics).
class GlassNavBar extends StatelessWidget {
  const GlassNavBar({super.key, required this.items});
  final List<GlassNavItem> items;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(32), side: BorderSide(color: glassEdge(p)));
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
        child: GlassSurface(
          shape: shape,
          sigma: 18,
          child: SizedBox(
            height: 64,
            child: Row(children: <Widget>[
              for (final it in items)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: it.selected,
                    label: it.label,
                    child: Tooltip(
                      message: it.label,
                      child: InkResponse(
                        key: it.key,
                        onTap: it.onTap,
                        radius: 34,
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            padding: EdgeInsets.symmetric(horizontal: it.selected ? 14 : 8, vertical: 8),
                            decoration: BoxDecoration(
                              color: it.selected ? p.primary.withValues(alpha: 0.16) : Colors.transparent,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                              IconTheme(data: IconThemeData(color: it.selected ? p.primary : p.textSecondary, size: 24), child: it.icon),
                              if (it.selected) ...<Widget>[
                                const SizedBox(width: 6),
                                Flexible(
                                    child: Text(it.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: p.primary, fontWeight: FontWeight.w700, fontSize: 13))),
                              ],
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
