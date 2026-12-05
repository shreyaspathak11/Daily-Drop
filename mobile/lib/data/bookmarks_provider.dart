import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timeago/timeago.dart' as timeago;

import 'package:daily_drop/core/models/drop_model.dart';

class SavedDropItem {
  const SavedDropItem({
    required this.drop,
    required this.savedAt,
  });

  final DropItem drop;
  final DateTime savedAt;

  String get savedRelativeTime =>
      timeago.format(savedAt.toUtc(), locale: 'en_short');

  Map<String, dynamic> toJson() {
    return {
      'savedAt': savedAt.toIso8601String(),
      'drop': {
        'id': drop.id,
        'title': drop.title,
        'url': drop.url,
        'source': drop.source,
        'tags': drop.tags,
        'summaryBullets': drop.summaryBullets,
        'viewCount': drop.viewCount,
        'createdAt': drop.createdAt.toIso8601String(),
        'publishedAt': drop.publishedAt?.toIso8601String(),
        'ogImageUrl': drop.ogImageUrl,
        'squadNote': drop.squadNote,
        'commentCount': drop.commentCount,
      },
    };
  }

  static SavedDropItem? fromJson(Map<String, dynamic> json) {
    final rawDrop = json['drop'];
    if (rawDrop is! Map<String, dynamic>) return null;
    final id = rawDrop['id']?.toString() ?? '';
    if (id.isEmpty) return null;

    final rawBullets = rawDrop['summaryBullets'];
    final rawTags = rawDrop['tags'];

    final drop = DropItem(
      id: id,
      title: rawDrop['title']?.toString() ?? '',
      url: rawDrop['url']?.toString() ?? '',
      source: rawDrop['source']?.toString() ?? 'rss',
      tags: rawTags is List ? rawTags.map((e) => e.toString()).toList() : const [],
      summaryBullets: rawBullets is List
          ? rawBullets.map((e) => e.toString()).toList()
          : const [],
      viewCount: (rawDrop['viewCount'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse(rawDrop['createdAt']?.toString() ?? '') ??
              DateTime.now(),
      publishedAt:
          DateTime.tryParse(rawDrop['publishedAt']?.toString() ?? ''),
      ogImageUrl: rawDrop['ogImageUrl']?.toString(),
      squadNote: rawDrop['squadNote']?.toString(),
      reactions: DropItem.defaultEmojis
          .map((e) => ReactionSummary(emoji: e, count: 0, reactedByMe: false))
          .toList(),
      commentCount: (rawDrop['commentCount'] as num?)?.toInt() ?? 0,
    );

    final savedAt =
        DateTime.tryParse(json['savedAt']?.toString() ?? '') ?? DateTime.now();

    return SavedDropItem(drop: drop, savedAt: savedAt);
  }
}

class BookmarksNotifier extends StateNotifier<List<SavedDropItem>> {
  BookmarksNotifier() : super(const []) {
    _hydrate();
  }

  static const String _storageKey = 'dd_saved_drops_v1';
  static const int _maxSaved = 150;

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final parsed = <SavedDropItem>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final entry = SavedDropItem.fromJson(item);
          if (entry != null) parsed.add(entry);
        }
      }
      state = parsed;
    } catch (_) {}
  }

  Future<void> _persist(List<SavedDropItem> entries) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        entries.take(_maxSaved).map((e) => e.toJson()).toList(),
      );
      await prefs.setString(_storageKey, encoded);
    } catch (_) {}
  }

  bool isBookmarked(String dropId) =>
      state.any((entry) => entry.drop.id == dropId);

  bool toggle(DropItem drop) {
    final exists = isBookmarked(drop.id);
    if (exists) {
      final next = state.where((entry) => entry.drop.id != drop.id).toList();
      state = next;
      _persist(next);
      return false;
    }

    final next = [
      SavedDropItem(drop: drop, savedAt: DateTime.now()),
      ...state,
    ].take(_maxSaved).toList();
    state = next;
    _persist(next);
    return true;
  }

  void remove(String dropId) {
    final next = state.where((entry) => entry.drop.id != dropId).toList();
    state = next;
    _persist(next);
  }
}

final bookmarksProvider =
    StateNotifierProvider<BookmarksNotifier, List<SavedDropItem>>((ref) {
  return BookmarksNotifier();
});
