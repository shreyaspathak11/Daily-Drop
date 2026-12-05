import 'package:timeago/timeago.dart' as timeago;

import 'package:daily_drop/domain/entities/drop_entity.dart';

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
      createdAt: DateTime.tryParse(rawDrop['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      publishedAt: DateTime.tryParse(rawDrop['publishedAt']?.toString() ?? ''),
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
