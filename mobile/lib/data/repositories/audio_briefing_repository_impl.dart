import 'package:daily_drop/data/datasources/remote/audio_briefing_remote_datasource.dart';
import 'package:daily_drop/domain/repositories/audio_briefing_repository.dart';

class AudioBriefingRepositoryImpl implements AudioBriefingRepository {
  AudioBriefingRepositoryImpl(this._remote);

  final AudioBriefingRemoteDataSource _remote;

  @override
  Future<String?> fetchDailyTopBriefingScript() =>
      _remote.fetchTopBriefingScript();
}
