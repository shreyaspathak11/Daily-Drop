import 'package:flutter/material.dart';

/// Responsive screen-sizing utility inspired by MirrorConnect.
///
/// Provides proportional width, height, spacer, radius, and clamped text scaling
/// functions so layouts remain consistent across compact and large devices
/// without raw hardcoded pixel numbers.
class SizeConfig {
  SizeConfig._();

  static const double _designWidth = 375.0;
  static const double _designHeight = 812.0;

  static double _screenWidth = _designWidth;
  static double _screenHeight = _designHeight;
  static double _safeBlockHorizontal = _designWidth / 100;
  static double _safeBlockVertical = _designHeight / 100;

  static double get screenWidth => _screenWidth;
  static double get screenHeight => _screenHeight;

  static double get scaleWidth => (_screenWidth / _designWidth).clamp(0.85, 1.25);
  static double get scaleHeight => (_screenHeight / _designHeight).clamp(0.85, 1.25);

  /// Initializes responsive metrics from the current [BuildContext].
  /// Safe to call in MaterialApp.builder so orientation/resizing stays in sync.
  static void init(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    if (media == null || media.size.width <= 0 || media.size.height <= 0) {
      return;
    }
    _screenWidth = media.size.width;
    _screenHeight = media.size.height;

    final safeHorizontal = media.padding.left + media.padding.right;
    final safeVertical = media.padding.top + media.padding.bottom;
    final safeWidth = (_screenWidth - safeHorizontal).clamp(280.0, _screenWidth);
    final safeHeight = (_screenHeight - safeVertical).clamp(480.0, _screenHeight);

    _safeBlockHorizontal = safeWidth / 100;
    _safeBlockVertical = safeHeight / 100;
  }

  /// Percentage of safe screen width (e.g., 4.8 ~= 18px on a 375px wide screen).
  static double relativeWidth(double percent) => _safeBlockHorizontal * percent;

  /// Percentage of safe screen height (e.g., 2.0 ~= 15px on an 812px tall screen).
  static double relativeHeight(double percent) => _safeBlockVertical * percent;

  /// Responsive width scaled from 375px design pixels.
  static double w(double designPx) => designPx * scaleWidth;

  /// Responsive height scaled from 812px design pixels.
  static double h(double designPx) => designPx * scaleHeight;

  /// Responsive font size scaled cleanly from 375px design pixels.
  static double sp(double fontSize) => fontSize * scaleWidth;

  /// Responsive radius or icon size scaled cleanly from 375px design pixels.
  static double r(double size) => size * scaleWidth;

  /// Proportional vertical spacer widget (percentage of safe height).
  static Widget verticalSpacer(double percent) =>
      SizedBox(height: relativeHeight(percent));

  /// Proportional horizontal spacer widget (percentage of safe width).
  static Widget horizontalSpacer(double percent) =>
      SizedBox(width: relativeWidth(percent));
}
