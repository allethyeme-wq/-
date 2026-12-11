// GENERATED CODE - DO NOT EDIT BY HAND.
// Source: design/tokens/motion.json
// Regenerate with: node packages/shared/tool/generate.mjs

import 'package:flutter/animation.dart' show Curve, Curves;

import '../motion/motion_range.dart';

const MotionRange kDurationMicro = MotionRange(150, 120, 180);
const MotionRange kDurationButton = MotionRange(220, 180, 250);
const MotionRange kDurationPage = MotionRange(280, 220, 350);
const MotionRange kDurationOverlay = MotionRange(250, 200, 300);
const MotionRange kDurationCelebrate = MotionRange(400, 300, 500);

const Curve kCurveStandard = Curves.easeOutCubic;
const Curve kCurveEnter = Curves.easeOut;
const Curve kCurveExit = Curves.easeIn;
const Curve kCurveSettle = Curves.easeOutBack;

const MotionRange kHoldToConfirmMs = MotionRange(700, 500, 1500);
const double kSlideConfirmThreshold = 0.92;
const double kSlideConfirmThresholdMin = 0.8;
const double kSlideConfirmThresholdMax = 0.98;
