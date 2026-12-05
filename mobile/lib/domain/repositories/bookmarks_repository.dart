import 'package:daily_drop/domain/entities/saved_drop_entity.dart';

abstract class BookmarksRepository {
  List<SavedDropItem> loadSavedDrops();

  Future<void> saveDrops(List<SavedDropItem> entries);
}
