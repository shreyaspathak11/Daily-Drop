import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:daily_drop/core/constants/app_constants.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/domain/entities/saved_drop_entity.dart';
import 'package:daily_drop/domain/repositories/bookmarks_repository.dart';

class BookmarksNotifier extends StateNotifier<List<SavedDropItem>> {
  BookmarksNotifier(this._repository) : super(_repository.loadSavedDrops());

  final BookmarksRepository _repository;

  bool isBookmarked(String dropId) =>
      state.any((entry) => entry.drop.id == dropId);

  bool toggle(DropItem drop) {
    final exists = isBookmarked(drop.id);
    if (exists) {
      final next = state.where((entry) => entry.drop.id != drop.id).toList();
      state = next;
      _repository.saveDrops(next);
      return false;
    }

    final next = [
      SavedDropItem(drop: drop, savedAt: DateTime.now()),
      ...state,
    ].take(AppConstants.maxSavedDrops).toList();
    state = next;
    _repository.saveDrops(next);
    return true;
  }

  void remove(String dropId) {
    final next = state.where((entry) => entry.drop.id != dropId).toList();
    state = next;
    _repository.saveDrops(next);
  }
}
