import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:daily_drop/core/constants/app_constants.dart';
import 'package:daily_drop/core/constants/storage_keys.dart';
import 'package:daily_drop/core/services/log_service.dart';
import 'package:daily_drop/domain/entities/preferences_entity.dart';
import 'package:daily_drop/domain/entities/saved_drop_entity.dart';

class SharedPrefsLocalDataSource {
  SharedPrefsLocalDataSource(this._prefs);

  final SharedPreferences _prefs;

  UserPreferences loadPreferences() {
    final themeName = _prefs.getString(StorageKeys.theme) ?? 'light';
    final textName = _prefs.getString(StorageKeys.textSize) ?? 'medium';
    final imgName = _prefs.getString(StorageKeys.imageQuality) ?? 'hd';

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
      audioSpeed: _prefs.getDouble(StorageKeys.audioSpeed) ?? 1.0,
      notificationsEnabled:
          _prefs.getBool(StorageKeys.notificationsEnabled) ?? true,
      hasOnboarded: _prefs.getBool(StorageKeys.hasOnboarded) ?? false,
      hasSeenAuth: _prefs.getBool(StorageKeys.hasSeenAuth) ?? false,
    );
  }

  Future<void> saveString(String key, String value) =>
      _prefs.setString(key, value);

  Future<void> saveDouble(String key, double value) =>
      _prefs.setDouble(key, value);

  Future<void> saveBool(String key, bool value) => _prefs.setBool(key, value);

  List<SavedDropItem> loadSavedDrops() {
    try {
      final raw = _prefs.getString(StorageKeys.savedDrops);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final parsed = <SavedDropItem>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final entry = SavedDropItem.fromJson(item);
          if (entry != null) parsed.add(entry);
        }
      }
      return parsed;
    } catch (error, stackTrace) {
      LogService.instance.warning(
        'Failed loading saved drops from local storage',
        error: error,
        stackTrace: stackTrace,
      );
      return const [];
    }
  }

  Future<void> saveDrops(List<SavedDropItem> entries) async {
    try {
      final encoded = jsonEncode(
        entries
            .take(AppConstants.maxSavedDrops)
            .map((e) => e.toJson())
            .toList(),
      );
      await _prefs.setString(StorageKeys.savedDrops, encoded);
    } catch (error, stackTrace) {
      LogService.instance.warning(
        'Failed persisting saved drops to local storage',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}
