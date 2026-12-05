import 'package:daily_drop/domain/entities/preferences_entity.dart';

abstract class PreferencesRepository {
  UserPreferences loadPreferences();

  Future<void> saveTheme(AppThemeMode mode);

  Future<void> saveTextSize(TextSizeOption size);

  Future<void> saveImageQuality(ImageQualityOption quality);

  Future<void> saveAudioSpeed(double speed);

  Future<void> saveNotificationsEnabled(bool enabled);

  Future<void> markOnboarded();

  Future<void> markAuthSeen();
}
