import 'package:shared_preferences/shared_preferences.dart';

import 'package:daily_drop/core/constants/storage_keys.dart';
import 'package:daily_drop/data/datasources/remote/audio_briefing_remote_datasource.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';
import 'package:daily_drop/domain/repositories/audio_briefing_repository.dart';

class AudioBriefingRepositoryImpl implements AudioBriefingRepository {
  AudioBriefingRepositoryImpl(this._remote, this._prefs);

  final AudioBriefingRemoteDataSource _remote;
  final SharedPreferences _prefs;

  @override
  Future<String?> fetchDailyTopBriefingScript() async {
    final today = DropGameEngine.todayIstDate();
    final cachedDate = _prefs.getString(StorageKeys.dailyAudioBriefingDate);
    final cachedScript = _prefs.getString(StorageKeys.dailyAudioBriefingScript);

    // Fast path: today's script is already stored locally (0ms instant start!)
    if (cachedDate == today &&
        cachedScript != null &&
        cachedScript.trim().isNotEmpty) {
      return cachedScript;
    }

    final remoteScript = await _remote.fetchTopBriefingScript();
    if (remoteScript != null && remoteScript.trim().isNotEmpty) {
      await _prefs.setString(StorageKeys.dailyAudioBriefingDate, today);
      await _prefs.setString(
        StorageKeys.dailyAudioBriefingScript,
        remoteScript.trim(),
      );
      return remoteScript.trim();
    }

    return cachedScript;
  }
}
