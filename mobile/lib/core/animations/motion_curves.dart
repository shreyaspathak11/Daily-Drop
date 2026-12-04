import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class MotionCurves {
  static const Curve smoothOut = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve crispSpring = Cubic(0.16, 1.0, 0.3, 1.0);

  static const Duration fast = Duration(milliseconds: 180);
  static const Duration normal = Duration(milliseconds: 320);
  static const Duration pageTransition = Duration(milliseconds: 360);

  static void tapTick() {
    HapticFeedback.selectionClick();
  }

  static void impactLight() {
    HapticFeedback.lightImpact();
  }
}

