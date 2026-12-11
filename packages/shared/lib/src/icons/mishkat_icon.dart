import 'package:flutter/material.dart';

import '../generated/icon_registry.g.dart';

/// Renders the unified Mishkat icon for [id]. Every app function has its own
/// symbol; do not use ad-hoc icons or emoji in screens.
class MishkatIcon extends StatelessWidget {
  const MishkatIcon(this.id, {super.key, this.size = 24, this.color, this.semanticLabel});

  final MishkatIconId id;
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Icon(kIconRegistry[id], size: size, color: color, semanticLabel: semanticLabel);
  }
}
