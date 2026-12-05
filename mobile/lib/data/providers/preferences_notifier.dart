import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:daily_drop/domain/entities/preferences_entity.dart';
import 'package:daily_drop/domain/repositories/preferences_repository.dart';

class PreferencesNotifier extends StateNotifier<UserPreferences> {
  PreferencesNotifier(this._repository) : super(_repository.loadPreferences());

  final PreferencesRepository _repository;

  Future<void> setTheme(AppThemeMode mode) async {
    state = state.copyWith(theme: mode);
    await _repository.saveTheme(mode);
  }

  Future<void> setTextSize(TextSizeOption size) async {
    state = state.copyWith(textSize: size);
    await _repository.saveTextSize(size);
  }

  Future<void> setImageQuality(ImageQualityOption quality) async {
    state = state.copyWith(imageQuality: quality);
    await _repository.saveImageQuality(quality);
  }

  Future<void> setAudioSpeed(double speed) async {
    state = state.copyWith(audioSpeed: speed);
    await _repository.saveAudioSpeed(speed);
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    state = state.copyWith(notificationsEnabled: enabled);
    await _repository.saveNotificationsEnabled(enabled);
  }

  Future<void> markOnboarded() async {
    state = state.copyWith(hasOnboarded: true);
    await _repository.markOnboarded();
  }

  Future<void> markAuthSeen() async {
    state = state.copyWith(hasOnboarded: true, hasSeenAuth: true);
    await _repository.markAuthSeen();
  }
}
