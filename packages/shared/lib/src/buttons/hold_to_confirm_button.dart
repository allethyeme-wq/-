import 'package:flutter/material.dart';

import '../generated/motion_tokens.g.dart';
import '../motion/haptics.dart';
import '../motion/motion_settings.dart';
import '../theme/theme_extension.dart';
import 'button_look.dart';

/// Press-and-hold confirmation for sensitive operations (e.g. deleting saved
/// content). A progress fill shows how long is left; releasing early cancels
/// and nothing is executed. A casual touch never confirms.
///
/// Screen-reader users get an explicit "long press" action instead of having
/// to physically hold the control.
class HoldToConfirmButton extends StatefulWidget {
  const HoldToConfirmButton({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.onCancelled,
    this.holdDurationMs,
    this.destructive = false,
    this.hint,
  });

  final String label;
  final VoidCallback onConfirmed;
  final VoidCallback? onCancelled;

  /// Requested hold time; clamped to the safe range from the design tokens.
  final int? holdDurationMs;
  final bool destructive;

  /// Short explanation of what will happen (shown under the label).
  final String? hint;

  @override
  State<HoldToConfirmButton> createState() => _HoldToConfirmButtonState();
}

class _HoldToConfirmButtonState extends State<HoldToConfirmButton> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: kHoldToConfirmMs.clampDuration(widget.holdDurationMs),
    )..addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_fired) {
      _fired = true;
      mishkatHaptic(MishkatMotion.of(context), MishkatHaptic.warning);
      widget.onConfirmed();
    }
  }

  void _start() {
    _fired = false;
    _controller.forward(from: 0);
  }

  void _release() {
    if (_fired) {
      _controller.value = 0;
      return;
    }
    // Release before completion: stop even if the first frame has not been
    // drawn yet (value is still 0 but the ticker is already running), so a
    // quick tap can never confirm.
    if (_controller.isAnimating || _controller.value > 0) {
      _controller.stop();
      _controller.animateBack(0, duration: const Duration(milliseconds: 150));
      widget.onCancelled?.call();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = context.mishkat;
    final p = spec.palette;
    final accent = widget.destructive ? p.danger : p.primary;
    final shape = mishkatButtonShape(spec.button, borderColor: accent, borderWidth: 1.5);

    return Semantics(
      button: true,
      label: widget.label,
      hint: widget.hint,
      onLongPress: () {
        _fired = true;
        widget.onConfirmed();
      },
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (_) => _start(),
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: shape, textDirection: Directionality.of(context)),
          child: DecoratedBox(
            decoration: ShapeDecoration(shape: shape, color: p.surfaceAlt),
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) => Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FractionallySizedBox(
                        widthFactor: _controller.value,
                        heightFactor: 1,
                        child: ColoredBox(color: accent.withAlpha(70)),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        widget.label,
                        style: TextStyle(color: p.textPrimary, fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      if (widget.hint != null)
                        Text(widget.hint!, style: TextStyle(color: p.textSecondary, fontSize: 12)),
                    ],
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
