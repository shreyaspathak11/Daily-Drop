import 'package:flutter/services.dart';

/// Tactile multi-pulse haptic feedback helper for Catch the Drop.
/// Uses native iOS/Android HapticFeedback channels with zero extra packages.
class GameHaptics {
  GameHaptics._();

  /// Subtle tick when grabbing/pulling a falling droplet toward the glass.
  static Future<void> grab() async {
    await HapticFeedback.selectionClick();
  }

  /// Crisp splash double-pulse on catching a drop.
  static Future<void> catchDrop({required bool correct}) async {
    if (correct) {
      await HapticFeedback.mediumImpact();
      await Future<void>.delayed(const Duration(milliseconds: 55));
      await HapticFeedback.lightImpact();
    } else {
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 70));
      await HapticFeedback.mediumImpact();
    }
  }

  /// Snappy pop burst pulse when swiping across a drop.
  static Future<void> burstDrop({required bool correct}) async {
    if (correct) {
      await HapticFeedback.lightImpact();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await HapticFeedback.mediumImpact();
    } else {
      await HapticFeedback.heavyImpact();
    }
  }

  /// Heavy dull thud when a drop hits the glass untouched.
  static Future<void> miss() async {
    await HapticFeedback.heavyImpact();
  }

  /// Micro-detent click when rotating the 3D Story Wheel to another card.
  static Future<void> wheelTick() async {
    await HapticFeedback.selectionClick();
  }

  /// Rising triple-pulse when moving up the Top 10 Leaderboard.
  static Future<void> rankClimb() async {
    await HapticFeedback.lightImpact();
    await Future<void>.delayed(const Duration(milliseconds: 55));
    await HapticFeedback.mediumImpact();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await HapticFeedback.lightImpact();
  }

  /// Celebration haptic cadence on game completion (extra pulse if glass is full).
  static Future<void> victory({required bool isPerfect}) async {
    await HapticFeedback.lightImpact();
    await Future<void>.delayed(const Duration(milliseconds: 70));
    await HapticFeedback.mediumImpact();
    if (isPerfect) {
      await Future<void>.delayed(const Duration(milliseconds: 80));
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 75));
      await HapticFeedback.lightImpact();
    }
  }

  /// Elemental surge crescendo when evolving to a new Storm Avatar rank.
  static Future<void> evolve() async {
    await HapticFeedback.lightImpact();
    await Future<void>.delayed(const Duration(milliseconds: 65));
    await HapticFeedback.mediumImpact();
    await Future<void>.delayed(const Duration(milliseconds: 70));
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 85));
    await HapticFeedback.heavyImpact();
  }
}

