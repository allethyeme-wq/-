import 'package:flutter/material.dart';

import '../generated/icon_registry.g.dart';
import '../generated/motion_tokens.g.dart';
import '../icons/mishkat_icon.dart';
import '../motion/haptics.dart';
import '../motion/motion_settings.dart';
import '../theme/theme_extension.dart';
import 'button_look.dart';

enum LiquidButtonStatus { idle, busy, success }

/// Primary action button ("start reading", "create Quran video"). Squishes
/// gently under the finger and returns smoothly; the status shows progress and
/// success with a clear change of state (not only colour).
class LiquidButton extends StatefulWidget {
  const LiquidButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.status = LiquidButtonStatus.idle,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final MishkatIconId? icon;
  final LiquidButtonStatus status;
  final String? semanticLabel;

  @override
  State<LiquidButton> createState() => _LiquidButtonState();
}

class _LiquidButtonState extends State<LiquidButton> {
  bool _down = false;

  bool get _enabled => widget.onPressed != null && widget.status == LiquidButtonStatus.idle;

  void _setDown(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  void _tap() {
    mishkatHaptic(MishkatMotion.of(context), MishkatHaptic.light);
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final spec = context.mishkat;
    final motion = MishkatMotion.of(context);
    final fg = buttonForeground(spec);
    final decoration = buttonDecoration(spec, effects: motion.showDecorations, enabled: _enabled);

    Widget lead;
    switch (widget.status) {
      case LiquidButtonStatus.busy:
        lead = SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
        );
      case LiquidButtonStatus.success:
        lead = MishkatIcon(MishkatIconId.check, color: fg, size: 22);
      case LiquidButtonStatus.idle:
        lead = widget.icon == null ? const SizedBox.shrink() : MishkatIcon(widget.icon!, color: fg, size: 22);
    }

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.semanticLabel ?? widget.label,
      onTap: _enabled ? _tap : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setDown(true) : null,
        onTapUp: _enabled ? (_) => _setDown(false) : null,
        onTapCancel: _enabled ? () => _setDown(false) : null,
        onTap: _enabled ? _tap : null,
        child: Opacity(
          opacity: widget.onPressed == null ? 0.5 : 1,
          child: AnimatedContainer(
            duration: motion.micro,
            curve: kCurveStandard,
            transformAlignment: Alignment.center,
            transform: Matrix4.diagonal3Values(_down ? 1.03 : 1.0, _down ? 0.95 : 1.0, 1.0),
            constraints: const BoxConstraints(minHeight: 52, minWidth: 120),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            decoration: decoration,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (widget.status != LiquidButtonStatus.idle || widget.icon != null) ...<Widget>[
                  lead,
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    style: TextStyle(color: fg, fontSize: 16, fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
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
