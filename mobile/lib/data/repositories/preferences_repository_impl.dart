import 'package:daily_drop/core/constants/storage_keys.dart';
import 'package:daily_drop/core/services/notification_service.dart';
import 'package:daily_drop/data/datasources/local/shared_prefs_local_datasource.dart';
import 'package:daily_drop/domain/entities/preferences_entity.dart';
import 'package:daily_drop/domain/repositories/preferences_repository.dart';

class PreferencesRepositoryImpl implements PreferencesRepository {
  PreferencesRepositoryImpl(this._local);

  final SharedPrefsLocalDataSource _local;

  @override
  UserPreferences loadPreferences() => _local.loadPreferences();

  @override
  Future<void> saveTheme(AppThemeMode mode) =>
      _local.saveString(StorageKeys.theme, mode.name);

  @override
  Future<void> saveTextSize(TextSizeOption size) =>
      _local.saveString(StorageKeys.textSize, size.name);

  @override
  Future<void> saveImageQuality(ImageQualityOption quality) =>
      _local.saveString(StorageKeys.imageQuality, quality.name);

  @override
  Future<void> saveAudioSpeed(double speed) =>
      _local.saveDouble(StorageKeys.audioSpeed, speed);

  @override
  Future<void> saveNotificationsEnabled(bool enabled) async {
    await _local.saveBool(StorageKeys.notificationsEnabled, enabled);
    await NewsNotificationService.instance.setBackgroundCheckEnabled(enabled);
  }

  @override
  Future<void> markOnboarded() => _local.saveBool(StorageKeys.hasOnboarded, true);

  @override
  Future<void> markAuthSeen() async {
    await _local.saveBool(StorageKeys.hasOnboarded, true);
    await _local.saveBool(StorageKeys.hasSeenAuth, true);
  }
}
