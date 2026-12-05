import 'dart:convert';

import 'package:any_link_preview/any_link_preview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/models/drop_model.dart';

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

class DropsRepository {
  DropsRepository(this._client);

  final SupabaseClient _client;

  Future<ProfileSummary?> getCurrentProfile() async {
    final user = _client.auth.currentUser;
    final email = user?.email?.toLowerCase();
    if (user == null || email == null || email.isEmpty) return null;

    final existing = await _client
        .from('profiles')
        .select('id, email, display_name, avatar_url, role')
        .eq('email', email)
        .maybeSingle();

    if (existing != null) {
      return ProfileSummary.fromJson(existing);
    }

    final meta = user.userMetadata ?? {};
    final displayName = (meta['full_name'] as String?) ??
        (meta['name'] as String?) ??
        email.split('@').first;
    final avatarUrl =
        (meta['avatar_url'] as String?) ?? (meta['picture'] as String?);
    final role = email == EnvConfig.adminEmail ? 'admin' : 'member';

    try {
      final inserted = await _client
          .from('profiles')
          .upsert(
            {
              'email': email,
              'display_name': displayName,
              'avatar_url': avatarUrl,
              'role': role,
            },
            onConflict: 'email',
          )
          .select('id, email, display_name, avatar_url, role')
          .single();
      return ProfileSummary.fromJson(inserted);
    } catch (_) {
      return ProfileSummary(
        id: user.id,
        email: email,
        displayName: displayName,
        avatarUrl: avatarUrl,
        role: role,
      );
    }
  }

  Future<DropsPageResult> fetchPublishedDropsPage({
    int limit = 5,
    int offset = 0,
    String? source,
  }) async {
    final profile = await getCurrentProfile();
    final safeLimit = limit.clamp(1, 20);
    final safeOffset = offset < 0 ? 0 : offset;

    var filter = _client.from('drops').select('*').eq('status', 'published');
    if (source != null && source.isNotEmpty && source != 'all') {
      filter = filter.eq('source', source);
    }

    final rawDrops = await filter
        .order('published_at', ascending: false, nullsFirst: false)
        .order('created_at', ascending: false)
        .range(safeOffset, safeOffset + safeLimit);

    final dropRows = List<Map<String, dynamic>>.from(rawDrops as List);
    final hasMore = dropRows.length > safeLimit;
    final pageRows = hasMore ? dropRows.sublist(0, safeLimit) : dropRows;

    if (pageRows.isEmpty) {
      return DropsPageResult(
        drops: const [],
        hasMore: false,
        nextOffset: safeOffset,
      );
    }

    final dropIds = pageRows.map((row) => row['id'].toString()).toList();
    final results = await Future.wait([
      _client.from('reactions').select('*').inFilter('drop_id', dropIds),
      _client
          .from('comments')
          .select('id, drop_id')
          .inFilter('drop_id', dropIds),
      _client.from('profiles').select('id, email, display_name, avatar_url, role'),
    ]);

    final reactionRows = List<Map<String, dynamic>>.from(results[0] as List);
    final commentRows = List<Map<String, dynamic>>.from(results[1] as List);
    final profileRows = List<Map<String, dynamic>>.from(results[2] as List);

    final profilesById = {
      for (final p in profileRows) p['id'].toString(): ProfileSummary.fromJson(p),
    };

    final commentCounts = <String, int>{};
    for (final c in commentRows) {
      final did = c['drop_id'].toString();
      commentCounts[did] = (commentCounts[did] ?? 0) + 1;
    }

    final items = pageRows.map((row) {
      final id = row['id'].toString();
      final dropReactions =
          reactionRows.where((r) => r['drop_id'].toString() == id).toList();

      final summaries = DropItem.defaultEmojis.map((emoji) {
        final matching =
            dropReactions.where((r) => r['emoji']?.toString() == emoji).toList();
        final reactedByMe = profile != null &&
            matching.any((r) => r['user_id']?.toString() == profile.id);
        return ReactionSummary(
          emoji: emoji,
          count: matching.length,
          reactedByMe: reactedByMe,
        );
      }).toList();

      final submitterId = row['submitted_by']?.toString();
      return DropItem(
        id: id,
        title: row['title']?.toString() ?? '',
        url: row['url']?.toString() ?? '',
        source: row['source']?.toString() ?? 'rss',
        tags: (row['tags'] as List? ?? []).map((e) => e.toString()).toList(),
        summaryBullets: (row['summary_bullets'] as List? ?? [])
            .map((e) => e.toString())
            .toList(),
        viewCount: (row['view_count'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(row['created_at']?.toString() ?? '') ??
            DateTime.now().toUtc(),
        publishedAt: DateTime.tryParse(row['published_at']?.toString() ?? ''),
        ogImageUrl: row['og_image_url'] as String?,
        squadNote: row['squad_note'] as String?,
        submitter: submitterId != null ? profilesById[submitterId] : null,
        reactions: summaries,
        commentCount: commentCounts[id] ?? 0,
      );
    }).toList();

    return DropsPageResult(
      drops: items,
      hasMore: hasMore,
      nextOffset: safeOffset + items.length,
    );
  }

  Future<(DropItem?, List<CommentItem>)> fetchDropDetail(String dropId) async {
    final profile = await getCurrentProfile();
    final row = await _client
        .from('drops')
        .select('*')
        .eq('id', dropId)
        .maybeSingle();

    if (row == null) return (null, const <CommentItem>[]);

    final results = await Future.wait([
      _client.from('reactions').select('*').eq('drop_id', dropId),
      _client
          .from('comments')
          .select('*')
          .eq('drop_id', dropId)
          .order('created_at', ascending: true),
      _client.from('profiles').select('id, email, display_name, avatar_url, role'),
    ]);

    final reactionRows = List<Map<String, dynamic>>.from(results[0] as List);
    final commentRows = List<Map<String, dynamic>>.from(results[1] as List);
    final profileRows = List<Map<String, dynamic>>.from(results[2] as List);

    final profilesById = {
      for (final p in profileRows) p['id'].toString(): ProfileSummary.fromJson(p),
    };

    final reactions = DropItem.defaultEmojis.map((emoji) {
      final matching =
          reactionRows.where((r) => r['emoji']?.toString() == emoji).toList();
      final reactedByMe = profile != null &&
          matching.any((r) => r['user_id']?.toString() == profile.id);
      return ReactionSummary(
        emoji: emoji,
        count: matching.length,
        reactedByMe: reactedByMe,
      );
    }).toList();

    final comments = commentRows.map((c) {
      final uid = c['user_id']?.toString() ?? '';
      return CommentItem(
        id: c['id'].toString(),
        dropId: dropId,
        content: c['content']?.toString() ?? '',
        createdAt: DateTime.tryParse(c['created_at']?.toString() ?? '') ??
            DateTime.now().toUtc(),
        author: profilesById[uid] ??
            const ProfileSummary(
              id: '',
              email: '',
              displayName: 'Community Member',
            ),
      );
    }).toList();

    final submitterId = row['submitted_by']?.toString();
    final drop = DropItem(
      id: dropId,
      title: row['title']?.toString() ?? '',
      url: row['url']?.toString() ?? '',
      source: row['source']?.toString() ?? 'rss',
      tags: (row['tags'] as List? ?? []).map((e) => e.toString()).toList(),
      summaryBullets: (row['summary_bullets'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      viewCount: (row['view_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(row['created_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      publishedAt: DateTime.tryParse(row['published_at']?.toString() ?? ''),
      ogImageUrl: row['og_image_url'] as String?,
      squadNote: row['squad_note'] as String?,
      submitter: submitterId != null ? profilesById[submitterId] : null,
      reactions: reactions,
      commentCount: comments.length,
    );

    return (drop, comments);
  }

  Future<List<ReactionSummary>?> toggleReaction(
    String dropId,
    String emoji,
  ) async {
    final profile = await getCurrentProfile();
    if (profile == null) return null;

    final existing = await _client
        .from('reactions')
        .select('id')
        .eq('drop_id', dropId)
        .eq('user_id', profile.id)
        .eq('emoji', emoji)
        .maybeSingle();

    if (existing != null) {
      await _client.from('reactions').delete().eq('id', existing['id']);
    } else {
      await _client.from('reactions').insert({
        'drop_id': dropId,
        'user_id': profile.id,
        'emoji': emoji,
      });
    }

    final reactionRows = List<Map<String, dynamic>>.from(
      await _client.from('reactions').select('*').eq('drop_id', dropId) as List,
    );
    return DropItem.defaultEmojis.map((e) {
      final matching =
          reactionRows.where((r) => r['emoji']?.toString() == e).toList();
      return ReactionSummary(
        emoji: e,
        count: matching.length,
        reactedByMe:
            matching.any((r) => r['user_id']?.toString() == profile.id),
      );
    }).toList();
  }

  Future<CommentItem?> postComment(String dropId, String content) async {
    final profile = await getCurrentProfile();
    if (profile == null) return null;

    final inserted = await _client
        .from('comments')
        .insert({
          'drop_id': dropId,
          'user_id': profile.id,
          'content': content.trim(),
        })
        .select('*')
        .single();

    return CommentItem(
      id: inserted['id'].toString(),
      dropId: dropId,
      content: inserted['content']?.toString() ?? content.trim(),
      createdAt:
          DateTime.tryParse(inserted['created_at']?.toString() ?? '') ??
              DateTime.now().toUtc(),
      author: profile,
    );
  }

  Future<OgPreviewData?> fetchOgPreview(String url) async {
    // Fast native on-device OG/Twitter/HTML metadata extraction with cache
    try {
      if (AnyLinkPreview.isValidLink(url)) {
        final metadata = await AnyLinkPreview.getMetadata(
          link: url,
          cache: const Duration(days: 3),
        );
        if (metadata != null &&
            metadata.title != null &&
            metadata.title!.trim().isNotEmpty) {
          return OgPreviewData(
            title: metadata.title!.trim(),
            siteName: metadata.siteName?.trim().isNotEmpty == true
                ? metadata.siteName!.trim()
                : Uri.parse(url).host.replaceFirst(RegExp(r'^www\.'), ''),
            image: metadata.image,
          );
        }
      }
    } catch (_) {}

    // Graceful fallback to web OG preview API
    try {
      final res = await http
          .post(
            Uri.parse('${EnvConfig.webAppUrl}/api/og-preview'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'url': url}),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final preview = body['preview'] as Map<String, dynamic>?;
      if (preview == null) return null;
      return OgPreviewData(
        title: preview['title']?.toString() ?? url,
        siteName: preview['siteName']?.toString() ?? Uri.parse(url).host,
        image: preview['image'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  Future<String> submitStory({
    required String url,
    String? title,
    String? squadNote,
    bool notifyInstantly = false,
    String? ogImageUrl,
  }) async {
    final profile = await getCurrentProfile();
    if (profile == null) {
      throw Exception('Please sign in first to submit a story.');
    }

    final cleanUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final finalTitle =
        (title != null && title.trim().isNotEmpty) ? title.trim() : Uri.parse(cleanUrl).host;

    await _client.from('drops').insert({
      'title': finalTitle,
      'url': cleanUrl,
      'source': 'friend',
      'tags': ['COMMUNITY', 'TECH'],
      'summary_bullets': [
        squadNote?.trim().isNotEmpty == true
            ? squadNote!.trim()
            : 'Shared by ${profile.displayName} for review.',
        'Queued for AI summarization and verification.',
        'Will appear at the top of Shorts once approved.',
      ],
      'ai_priority_score': notifyInstantly ? 92 : 82,
      'status': 'draft',
      'submitted_by': profile.id,
      'squad_note': squadNote?.trim().isNotEmpty == true ? squadNote!.trim() : null,
      'notify_instantly': notifyInstantly,
      'og_image_url': ogImageUrl,
    });

    return finalTitle;
  }

  Future<(List<ActivityItem>, int, int)> fetchActivityFeed() async {
    final results = await Future.wait([
      _client
          .from('comments')
          .select('id, drop_id, user_id, content, created_at')
          .order('created_at', ascending: false)
          .limit(15),
      _client
          .from('reactions')
          .select('id, drop_id, user_id, emoji, created_at')
          .order('created_at', ascending: false)
          .limit(15),
      _client.from('profiles').select('id, email, display_name, avatar_url, role'),
      _client.from('drops').select('id, title'),
    ]);

    final comments = List<Map<String, dynamic>>.from(results[0] as List);
    final reactions = List<Map<String, dynamic>>.from(results[1] as List);
    final profiles = List<Map<String, dynamic>>.from(results[2] as List);
    final drops = List<Map<String, dynamic>>.from(results[3] as List);

    final profileNames = {
      for (final p in profiles)
        p['id'].toString(): (p['display_name']?.toString() ?? 'Member'),
    };
    final dropTitles = {
      for (final d in drops) d['id'].toString(): (d['title']?.toString() ?? 'a story'),
    };

    final events = <ActivityItem>[
      for (final c in comments)
        ActivityItem(
          id: 'c-${c['id']}',
          type: 'comment',
          actorName: profileNames[c['user_id']?.toString()] ?? 'Member',
          detail:
              'commented on "${dropTitles[c['drop_id']?.toString()] ?? 'a story'}": "${c['content']}"',
          dropId: c['drop_id'].toString(),
          createdAt: DateTime.tryParse(c['created_at']?.toString() ?? '') ??
              DateTime.now().toUtc(),
        ),
      for (final r in reactions)
        ActivityItem(
          id: 'r-${r['id']}',
          type: 'reaction',
          emoji: r['emoji']?.toString() ?? '🔥',
          actorName: profileNames[r['user_id']?.toString()] ?? 'Member',
          detail:
              'reacted ${r['emoji'] ?? '🔥'} on "${dropTitles[r['drop_id']?.toString()] ?? 'a story'}"',
          dropId: r['drop_id'].toString(),
          createdAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ??
              DateTime.now().toUtc(),
        ),
    ];

    events.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final cutoff = DateTime.now().toUtc().subtract(const Duration(hours: 24));
    final activeActors = events
        .where((e) => e.createdAt.isAfter(cutoff))
        .map((e) => e.actorName)
        .toSet()
        .length;

    return (events.take(25).toList(), activeActors, profiles.length);
  }

  Future<bool> submitFeedback({
    required String category,
    required String message,
    int? rating,
    String? senderEmail,
  }) async {
    final user = _client.auth.currentUser;
    final senderName =
        (user?.userMetadata?['full_name'] as String?) ??
        (user?.userMetadata?['name'] as String?) ??
        'Daily Drop Reader';
    final resolvedEmail =
        (senderEmail != null && senderEmail.trim().isNotEmpty)
            ? senderEmail.trim()
            : user?.email;

    try {
      final res = await http
          .post(
            Uri.parse('${EnvConfig.webAppUrl}/api/feedback'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'category': category,
              'rating': rating,
              'message': message.trim(),
              'senderName': senderName,
              'senderEmail': resolvedEmail,
              'platform': 'android',
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        return true;
      }
    } catch (_) {}

    // Fallback: save directly into Supabase `public.feedback` so feedback is never lost
    await _client.from('feedback').insert({
      'category': category,
      'rating': rating,
      'message': message.trim(),
      'sender_name': senderName,
      'sender_email': resolvedEmail,
      'platform': 'android',
    });
    return true;
  }
}

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

final dropsRepositoryProvider = Provider<DropsRepository>((ref) {
  return DropsRepository(ref.watch(supabaseClientProvider));
});

final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(supabaseClientProvider).auth.onAuthStateChange;
});
