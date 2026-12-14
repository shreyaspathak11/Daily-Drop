import 'package:timeago/timeago.dart' as timeago;

class ReactionSummary {
  const ReactionSummary({
    required this.emoji,
    required this.count,
    required this.reactedByMe,
  });

  final String emoji;
  final int count;
  final bool reactedByMe;

  ReactionSummary copyWith({
    int? count,
    bool? reactedByMe,
  }) {
    return ReactionSummary(
      emoji: emoji,
      count: count ?? this.count,
      reactedByMe: reactedByMe ?? this.reactedByMe,
    );
  }
}

class ProfileSummary {
  const ProfileSummary({
    required this.id,
    required this.email,
    required this.displayName,
    this.avatarUrl,
    this.role = 'member',
  });

  final String id;
  final String email;
  final String displayName;
  final String? avatarUrl;
  final String role;

  factory ProfileSummary.fromJson(Map<String, dynamic> json) {
    final email = (json['email'] as String? ?? '').toLowerCase();
    return ProfileSummary(
      id: json['id']?.toString() ?? '',
      email: email,
      displayName:
          (json['display_name'] as String?)?.trim().isNotEmpty == true
              ? json['display_name'] as String
              : (email.isNotEmpty ? email.split('@').first : 'Tech Reader'),
      avatarUrl: json['avatar_url'] as String?,
      role: json['role'] as String? ?? 'member',
    );
  }
}

class DropItem {
  const DropItem({
    required this.id,
    required this.title,
    required this.url,
    required this.source,
    required this.tags,
    required this.summaryBullets,
    required this.viewCount,
    required this.createdAt,
    required this.reactions,
    required this.commentCount,
    this.ogImageUrl,
    this.squadNote,
    this.publishedAt,
    this.submitter,
    this.aiPriorityScore = 75,
  });

  final String id;
  final String title;
  final String url;
  final String source;
  final List<String> tags;
  final List<String> summaryBullets;
  final int viewCount;
  final DateTime createdAt;
  final DateTime? publishedAt;
  final String? ogImageUrl;
  final String? squadNote;
  final ProfileSummary? submitter;
  final List<ReactionSummary> reactions;
  final int commentCount;
  final int aiPriorityScore;

  static const List<String> defaultEmojis = ['🔥', '🚀', '🤯', '👀'];

  static final RegExp _bulletPrefixPattern = RegExp(
    r'^(what happened|the news|results?|key results?|impact|why it matters)\s*[:\-—]\s*',
    caseSensitive: false,
  );

  List<String> get cleanBullets => summaryBullets
      .map((b) => b.trim().replaceFirst(_bulletPrefixPattern, '').trim())
      .where((b) => b.isNotEmpty)
      .toList();

  String get domain {
    try {
      return Uri.parse(url).host.replaceFirst(RegExp(r'^www\.'), '');
    } catch (_) {
      return 'source';
    }
  }

  String get sourceLabel => switch (source) {
        'anthropic' => 'ANTHROPIC',
        'reddit' => 'REDDIT',
        'rss' => 'AI NEWS',
        'hackernews' => 'HACKERNEWS',
        'github' => 'GITHUB',
        'arxiv' => 'ARXIV',
        'friend' => 'COMMUNITY',
        _ => source.toUpperCase(),
      };

  String get relativeTime {
    final target = publishedAt ?? createdAt;
    return timeago.format(target.toUtc(), locale: 'en_short');
  }

  DropItem copyWith({
    List<ReactionSummary>? reactions,
    int? commentCount,
  }) {
    return DropItem(
      id: id,
      title: title,
      url: url,
      source: source,
      tags: tags,
      summaryBullets: summaryBullets,
      viewCount: viewCount,
      createdAt: createdAt,
      publishedAt: publishedAt,
      ogImageUrl: ogImageUrl,
      squadNote: squadNote,
      submitter: submitter,
      reactions: reactions ?? this.reactions,
      commentCount: commentCount ?? this.commentCount,
    );
  }
}

class CommentItem {
  const CommentItem({
    required this.id,
    required this.dropId,
    required this.content,
    required this.createdAt,
    required this.author,
  });

  final String id;
  final String dropId;
  final String content;
  final DateTime createdAt;
  final ProfileSummary author;

  String get relativeTime =>
      timeago.format(createdAt.toUtc(), locale: 'en_short');
}

class ActivityItem {
  const ActivityItem({
    required this.id,
    required this.type,
    required this.actorName,
    required this.detail,
    required this.dropId,
    required this.createdAt,
    this.emoji,
  });

  final String id;
  final String type;
  final String actorName;
  final String detail;
  final String dropId;
  final DateTime createdAt;
  final String? emoji;

  String get relativeTime =>
      timeago.format(createdAt.toUtc(), locale: 'en_short');
}

class DropsPageResult {
  const DropsPageResult({
    required this.drops,
    required this.hasMore,
    required this.nextOffset,
  });

  final List<DropItem> drops;
  final bool hasMore;
  final int nextOffset;
}

class OgPreviewData {
  const OgPreviewData({
    required this.title,
    required this.siteName,
    this.image,
  });

  final String title;
  final String siteName;
  final String? image;
}
