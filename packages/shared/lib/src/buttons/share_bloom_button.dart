import 'package:flutter/material.dart';

import '../generated/icon_registry.g.dart';
import '../icons/mishkat_icon.dart';
import '../motion/haptics.dart';
import '../motion/motion_settings.dart';
import '../theme/theme_extension.dart';

/// Share trigger with a light "bloom" ring. It only triggers [onShare]; the
/// caller shows a confirmation only after the operating system reports that
/// sharing actually completed (never claim success earlier).
class ShareBloomButton extends StatefulWidget {
  const ShareBloomButton({
    super.key,
    required this.onShare,
    this.size = 48,
    this.semanticLabel,
  });

  final VoidCallback onShare;
  final double size;
  final String? semanticLabel;

  @override
  State<ShareBloomButton> createState() => _ShareBloomButtonState();
}

class _ShareBloomButtonState extends State<ShareBloomButton> with SingleTickerProviderStateMixin {
  late final AnimationController _bloom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );

  @override
  void dispose() {
    _bloom.dispose();
    super.dispose();
  }

  void _tap() {
    final motion = MishkatMotion.of(context);
    if (motion.showDecorations) _bloom.forward(from: 0);
    mishkatHaptic(motion, MishkatHaptic.light);
    widget.onShare();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final side = widget.size < 48 ? 48.0 : widget.size;

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      onTap: _tap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: SizedBox(
          width: side,
          height: side,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: <Widget>[
              AnimatedBuilder(
                animation: _bloom,
                builder: (context, _) {
                  final t = _bloom.value;
                  if (t == 0 || t == 1) return const SizedBox.shrink();
                  return IgnorePointer(
                    child: Opacity(
                      opacity: 1 - t,
                      child: Transform.scale(
                        scale: 1 + t * 0.9,
                        child: Container(
                          width: side * 0.8,
                          height: side * 0.8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: p.primary, width: 2),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              MishkatIcon(MishkatIconId.share, color: p.primary, size: side * 0.5),
            ],
          ),
        ),
      ),
    );
  }
}
