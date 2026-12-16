import 'package:daily_drop/domain/entities/game_entity.dart';

abstract class GameRepository {
  Future<DailyGameData> fetchTodayGame();

  Future<DailyGameStats> saveRunScore({
    required String editionDate,
    required int score,
    required int totalRounds,
    required List<bool> results,
  });
}
