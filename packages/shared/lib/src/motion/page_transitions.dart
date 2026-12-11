import 'package:flutter/material.dart';

import '../generated/motion_tokens.g.dart';
import 'motion_settings.dart';

/// Unified page transition: a short fade with a small slide, ease-out.
/// Becomes instant when reduced motion is on. Never shown for the Mushaf
/// reading view, which uses its own calm page-turn (Phase 3).
class MishkatPageTransitionsBuilder extends PageTransitionsBuilder {
  const MishkatPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MishkatMotion.of(context).reduced) return child;
    final curved = CurvedAnimation(parent: animation, curve: kCurveEnter, reverseCurve: kCurveExit);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0.0, 0.03), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}

/// Theme-level setup of the transitions for every platform.
const PageTransitionsTheme kMishkatPageTransitions = PageTransitionsTheme(
  builders: <TargetPlatform, PageTransitionsBuilder>{
    TargetPlatform.android: MishkatPageTransitionsBuilder(),
    TargetPlatform.iOS: MishkatPageTransitionsBuilder(),
  },
);
