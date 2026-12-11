import 'package:flutter/material.dart';

import '../generated/icon_registry.g.dart';
import '../generated/motion_tokens.g.dart';
import '../icons/mishkat_icon.dart';
import '../motion/haptics.dart';
import '../motion/motion_settings.dart';
import '../theme/theme_extension.dart';
import '../theme/theme_spec.dart';
import 'glass_container.dart';

@immutable
class LiquidNavItem {
  const LiquidNavItem({required this.icon, required this.label});

  final MishkatIconId icon;
  final String label;
}

/// Bottom navigation with an indicator that glides to the active section.
/// The bar's shape follows the theme; the way it is used never changes.
/// RTL-aware: the first item is on the right in Arabic.
class LiquidNavBar extends StatelessWidget {
  const LiquidNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onChanged,
  });

  final List<LiquidNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onChanged;

  ShapeBorder _shape(NavShapeKind kind, Color outline) {
    final side = BorderSide(color: outline);
    switch (kind) {
      case NavShapeKind.pill:
        return RoundedRectangleBorder(borderRadius: BorderRadius.circular(32), side: side);
      case NavShapeKind.rounded:
        return RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: side);
      case NavShapeKind.bevel:
        return BeveledRectangleBorder(borderRadius: BorderRadius.circular(16), side: side);
    }
  }

  @override
  Widget build(BuildContext context) {
    final spec = context.mishkat;
    final p = spec.palette;
    final motion = MishkatMotion.of(context);
    final shape = _shape(spec.nav.shape, p.outline.withAlpha(120));
    final indicatorShape = _shape(spec.nav.shape, Colors.transparent);

    final bar = LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = items.isEmpty ? 0.0 : constraints.maxWidth / items.length;
        return SizedBox(
          height: 64,
          child: Stack(
            children: <Widget>[
              AnimatedPositionedDirectional(
                duration: motion.button,
                curve: kCurveStandard,
                start: itemWidth * currentIndex,
                width: itemWidth,
                top: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: ShapeDecoration(shape: indicatorShape, color: p.primary.withAlpha(40)),
                ),
              ),
              Row(
                children: <Widget>[
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: _NavItem(
                        item: items[i],
                        selected: i == currentIndex,
                        onTap: () {
                          if (i == currentIndex) return;
                          mishkatHaptic(motion, MishkatHaptic.selection);
                          onChanged(i);
                        },
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );

    final padded = Padding(padding: const EdgeInsets.all(6), child: bar);
    if (spec.nav.glass) {
      return GlassContainer(shape: shape, child: padded);
    }
    return DecoratedBox(
      decoration: ShapeDecoration(shape: shape, color: p.surface),
      child: padded,
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.item, required this.selected, required this.onTap});

  final LiquidNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final color = selected ? p.primary : p.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            MishkatIcon(item.icon, color: color, size: selected ? 26 : 24),
            const SizedBox(height: 2),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
