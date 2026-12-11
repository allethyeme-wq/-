import 'package:flutter/material.dart';

import '../generated/icon_registry.g.dart';
import '../generated/motion_tokens.g.dart';
import '../icons/mishkat_icon.dart';
import '../motion/haptics.dart';
import '../motion/motion_settings.dart';
import '../theme/theme_extension.dart';

/// Slide-to-confirm for important, infrequent operations (finishing a video,
/// permanent deletion). If the slider is released before the threshold it
/// returns to the start and nothing happens. Direction follows the reading
/// direction (right-to-left in Arabic).
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.thresholdOverride,
    this.thumbIcon = MishkatIconId.next,
  });

  final String label;
  final VoidCallback onConfirmed;

  /// Optional remote override (0..1), clamped to the safe range.
  final double? thresholdOverride;
  final MishkatIconId thumbIcon;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm> with SingleTickerProviderStateMixin {
  static const double _thumb = 52;
  static const double _pad = 4;

  late final AnimationController _snap;
  double _dx = 0;
  double _snapFrom = 0;
  bool _confirmed = false;

  @override
  void initState() {
    super.initState();
    _snap = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
      ..addListener(() {
        setState(() => _dx = _snapFrom * (1 - Curves.easeOut.transform(_snap.value)));
      });
  }

  @override
  void dispose() {
    _snap.dispose();
    super.dispose();
  }

  double get _threshold {
    final t = widget.thresholdOverride ?? kSlideConfirmThreshold;
    return t.clamp(kSlideConfirmThresholdMin, kSlideConfirmThresholdMax).toDouble();
  }

  void _update(DragUpdateDetails d, double maxDx, TextDirection dir) {
    if (_confirmed) return;
    _snap.stop();
    final delta = dir == TextDirection.rtl ? -d.delta.dx : d.delta.dx;
    setState(() => _dx = (_dx + delta).clamp(0.0, maxDx).toDouble());
  }

  void _end(double maxDx) {
    if (_confirmed || maxDx <= 0) return;
    if (_dx / maxDx >= _threshold) {
      setState(() {
        _dx = maxDx;
        _confirmed = true;
      });
      mishkatHaptic(MishkatMotion.of(context), MishkatHaptic.success);
      widget.onConfirmed();
    } else {
      final motion = MishkatMotion.of(context);
      _snapFrom = _dx;
      _snap.duration = motion.reduced ? const Duration(milliseconds: 1) : const Duration(milliseconds: 220);
      _snap.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final spec = context.mishkat;
    final p = spec.palette;
    final dir = Directionality.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 300.0;
        final maxDx = width - _thumb - _pad * 2;
        final double progress = maxDx <= 0 ? 0.0 : (_dx / maxDx).clamp(0.0, 1.0).toDouble();

        return Semantics(
          button: true,
          label: widget.label,
          onTap: () {
            if (_confirmed) return;
            setState(() {
              _dx = maxDx;
              _confirmed = true;
            });
            widget.onConfirmed();
          },
          excludeSemantics: true,
          child: GestureDetector(
            onHorizontalDragUpdate: (d) => _update(d, maxDx, dir),
            onHorizontalDragEnd: (_) => _end(maxDx),
            onHorizontalDragCancel: () => _end(maxDx),
            child: Container(
              width: width,
              height: _thumb + _pad * 2,
              decoration: ShapeDecoration(
                shape: StadiumBorder(side: BorderSide(color: p.outline)),
                color: p.surfaceAlt,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  PositionedDirectional(
                    start: _pad,
                    top: _pad,
                    bottom: _pad,
                    width: _thumb + _dx,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: const StadiumBorder(),
                        color: p.primary.withAlpha((40 + 80 * progress).round()),
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: 1 - progress * 0.6,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: _thumb + 16),
                      child: Text(
                        widget.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.textPrimary, fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: _pad + _dx,
                    top: _pad,
                    child: Container(
                      width: _thumb,
                      height: _thumb,
                      decoration: ShapeDecoration(shape: const CircleBorder(), color: p.primary),
                      child: MishkatIcon(
                        _confirmed ? MishkatIconId.check : widget.thumbIcon,
                        color: p.onPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
