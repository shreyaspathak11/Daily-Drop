import 'package:daily_drop/data/datasources/local/shared_prefs_local_datasource.dart';
import 'package:daily_drop/domain/entities/saved_drop_entity.dart';
import 'package:daily_drop/domain/repositories/bookmarks_repository.dart';

class BookmarksRepositoryImpl implements BookmarksRepository {
  BookmarksRepositoryImpl(this._local);

  final SharedPrefsLocalDataSource _local;

  @override
  List<SavedDropItem> loadSavedDrops() => _local.loadSavedDrops();

  @override
  Future<void> saveDrops(List<SavedDropItem> entries) =>
      _local.saveDrops(entries);
}
