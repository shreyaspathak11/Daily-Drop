import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:daily_drop/core/models/preferences_model.dart';
import 'package:daily_drop/core/services/notification_service.dart';

final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPrefsProvider must be overridden in main()');
});

class PreferencesNotifier extends StateNotifier<UserPreferences> {
  PreferencesNotifier(this._prefs) : super(_load(_prefs));

  final SharedPreferences _prefs;

  static const _kTheme = 'dd_theme';
  static const _kTextSize = 'dd_text_size';
  static const _kImageQuality = 'dd_image_quality';
  static const _kAudioSpeed = 'dd_audio_speed';
  static const _kNotificationsEnabled = 'dd_notifications_enabled';
  static const _kOnboarded = 'dd_onboarded';
  static const _kSeenAuth = 'dd_auth_seen';

  static UserPreferences _load(SharedPreferences prefs) {
    final themeName = prefs.getString(_kTheme) ?? 'light';
    final textName = prefs.getString(_kTextSize) ?? 'medium';
    final imgName = prefs.getString(_kImageQuality) ?? 'hd';

    return UserPreferences(
      theme: AppThemeMode.values.firstWhere(
        (m) => m.name == themeName,
        orElse: () => AppThemeMode.light,
      ),
      textSize: TextSizeOption.values.firstWhere(
        (m) => m.name == textName,
        orElse: () => TextSizeOption.medium,
      ),
      imageQuality: ImageQualityOption.values.firstWhere(
        (m) => m.name == imgName,
        orElse: () => ImageQualityOption.hd,
      ),
      audioSpeed: prefs.getDouble(_kAudioSpeed) ?? 1.0,
      notificationsEnabled: prefs.getBool(_kNotificationsEnabled) ?? true,
      hasOnboarded: prefs.getBool(_kOnboarded) ?? false,
      hasSeenAuth: prefs.getBool(_kSeenAuth) ?? false,
    );
  }

  Future<void> setTheme(AppThemeMode mode) async {
    state = state.copyWith(theme: mode);
    await _prefs.setString(_kTheme, mode.name);
  }

  Future<void> setTextSize(TextSizeOption size) async {
    state = state.copyWith(textSize: size);
    await _prefs.setString(_kTextSize, size.name);
  }

  Future<void> setImageQuality(ImageQualityOption quality) async {
    state = state.copyWith(imageQuality: quality);
    await _prefs.setString(_kImageQuality, quality.name);
  }

  Future<void> setAudioSpeed(double speed) async {
    state = state.copyWith(audioSpeed: speed);
    await _prefs.setDouble(_kAudioSpeed, speed);
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    state = state.copyWith(notificationsEnabled: enabled);
    await _prefs.setBool(_kNotificationsEnabled, enabled);
    await NewsNotificationService.instance.setBackgroundCheckEnabled(enabled);
  }

  Future<void> markOnboarded() async {
    state = state.copyWith(hasOnboarded: true);
    await _prefs.setBool(_kOnboarded, true);
  }

  Future<void> markAuthSeen() async {
    state = state.copyWith(hasOnboarded: true, hasSeenAuth: true);
    await _prefs.setBool(_kOnboarded, true);
    await _prefs.setBool(_kSeenAuth, true);
  }
}

final preferencesProvider =
    StateNotifierProvider<PreferencesNotifier, UserPreferences>((ref) {
  return PreferencesNotifier(ref.watch(sharedPrefsProvider));
});

