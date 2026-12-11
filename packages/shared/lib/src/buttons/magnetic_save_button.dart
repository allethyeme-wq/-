import 'package:flutter/material.dart';

import '../generated/icon_registry.g.dart';
import '../generated/motion_tokens.g.dart';
import '../icons/mishkat_icon.dart';
import '../motion/haptics.dart';
import '../motion/motion_settings.dart';
import '../theme/theme_extension.dart';

/// Save / favourite / bookmark toggle. When saved, the symbol travels a short
/// distance towards the centre of the button and settles, then the button
/// switches to its "saved" state. Tapping again un-saves with the same motion.
class MagneticSaveButton extends StatelessWidget {
  const MagneticSaveButton({
    super.key,
    required this.saved,
    required this.onChanged,
    this.icon = MishkatIconId.favorite,
    this.size = 48,
    this.semanticLabel,
  });

  final bool saved;
  final ValueChanged<bool> onChanged;
  final MishkatIconId icon;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final spec = context.mishkat;
    final p = spec.palette;
    final motion = MishkatMotion.of(context);
    final activeColor = p.primary;
    final idleColor = p.textSecondary;

    return Semantics(
      button: true,
      toggled: saved,
      label: semanticLabel,
      onTap: () => onChanged(!saved),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          mishkatHaptic(motion, MishkatHaptic.light);
          onChanged(!saved);
        },
        child: SizedBox(
          width: size < 48 ? 48 : size,
          height: size < 48 ? 48 : size,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: saved ? 1.0 : 0.0),
            duration: motion.button,
            curve: kCurveSettle,
            builder: (context, t, _) {
              final double c = t.clamp(0.0, 1.0).toDouble();
              final double travel = (1.0 - c) * -8.0;
              final double scale = 0.88 + 0.12 * t;
              return Container(
                decoration: ShapeDecoration(
                  shape: const CircleBorder(),
                  color: Color.lerp(Colors.transparent, activeColor.withAlpha(36), c),
                ),
                alignment: Alignment.center,
                child: Transform.translate(
                  offset: Offset(0, saved ? travel : 0),
                  child: Transform.scale(
                    scale: scale,
                    child: MishkatIcon(
                      icon,
                      size: size * 0.5,
                      color: Color.lerp(idleColor, activeColor, c),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
