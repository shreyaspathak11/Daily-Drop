import 'package:any_link_preview/any_link_preview.dart';

import 'package:daily_drop/core/errors/app_failure.dart';
import 'package:daily_drop/data/datasources/remote/supabase_remote_datasource.dart';
import 'package:daily_drop/data/datasources/remote/web_api_remote_datasource.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/domain/repositories/community_repository.dart';

class CommunityRepositoryImpl implements CommunityRepository {
  CommunityRepositoryImpl(this._remote, this._webApi);

  final SupabaseRemoteDataSource _remote;
  final WebApiRemoteDataSource _webApi;

  @override
  Future<List<ReactionSummary>?> toggleReaction(
    String dropId,
    String emoji,
  ) async {
    final profile = await _remote.getCurrentProfile();
    if (profile == null) return null;

    final existing = await _remote.client
        .from('reactions')
        .select('id')
        .eq('drop_id', dropId)
        .eq('user_id', profile.id)
        .eq('emoji', emoji)
        .maybeSingle();

    if (existing != null) {
      await _remote.client
          .from('reactions')
          .delete()
          .eq('id', existing['id']);
    } else {
      await _remote.client.from('reactions').insert({
        'drop_id': dropId,
        'user_id': profile.id,
        'emoji': emoji,
      });
    }

    final reactionRows = List<Map<String, dynamic>>.from(
      await _remote.client.from('reactions').select('*').eq('drop_id', dropId)
          as List,
    );
    return _remote.buildReactionSummaries(
      reactionRows: reactionRows,
      currentProfileId: profile.id,
    );
  }

  static final RegExp _manualMentionPattern = RegExp(r'(^|\s)@[\w.-]{1,40}\b');

  String _stripManualMentions(String raw) {
    return raw
        .replaceAllMapped(_manualMentionPattern, (m) => m.group(1) ?? '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @override
  Future<(List<CommentItem>, bool)> fetchDropCommentsPage(
    String dropId, {
    int limit = 12,
    int offset = 0,
  }) async {
    final profile = await _remote.getCurrentProfile();
    final safeLimit = limit.clamp(1, 30);
    final safeOffset = offset < 0 ? 0 : offset;

    final rawList = await _remote.client
        .from('comments')
        .select('*')
        .eq('drop_id', dropId)
        .order('created_at', ascending: true)
        .range(safeOffset, safeOffset + safeLimit);

    final rows = List<Map<String, dynamic>>.from(rawList as List);
    final hasMore = rows.length > safeLimit;
    final pageRows = hasMore ? rows.sublist(0, safeLimit) : rows;
    if (pageRows.isEmpty) {
      return (const <CommentItem>[], false);
    }

    final commentIds = pageRows.map((r) => r['id'].toString()).toList();
    final results = await Future.wait([
      _remote.client
          .from('public_profiles')
          .select('id, display_name, avatar_url'),
      _remote.client
          .from('comment_likes')
          .select('comment_id, user_id')
          .inFilter('comment_id', commentIds),
    ]);

    final profileRows = List<Map<String, dynamic>>.from(results[0] as List);
    final likeRows = List<Map<String, dynamic>>.from(results[1] as List);

    final profilesById = {
      for (final p in profileRows)
        p['id'].toString(): ProfileSummary.fromJson(p),
    };

    final likeCounts = <String, int>{};
    final likedIds = <String>{};
    for (final l in likeRows) {
      final cid = l['comment_id'].toString();
      likeCounts[cid] = (likeCounts[cid] ?? 0) + 1;
      if (profile != null && l['user_id']?.toString() == profile.id) {
        likedIds.add(cid);
      }
    }

    final items = pageRows.map((c) {
      final cid = c['id'].toString();
      final uid = c['user_id']?.toString() ?? '';
      return CommentItem(
        id: cid,
        dropId: dropId,
        content: c['content']?.toString() ?? '',
        createdAt: DateTime.tryParse(c['created_at']?.toString() ?? '') ??
            DateTime.now().toUtc(),
        author: profilesById[uid] ??
            const ProfileSummary(
              id: '',
              email: '',
              displayName: 'Member',
            ),
        parentId: c['parent_id']?.toString(),
        replyToUserId: c['reply_to_user_id']?.toString(),
        replyToName: c['reply_to_name']?.toString(),
        likeCount: likeCounts[cid] ?? 0,
        likedByMe: likedIds.contains(cid),
      );
    }).toList();

    return (items, hasMore);
  }

  @override
  Future<CommentItem?> postComment(
    String dropId,
    String content, {
    String? parentId,
  }) async {
    final profile = await _remote.getCurrentProfile();
    if (profile == null) return null;

    final cleaned = _stripManualMentions(content);
    if (cleaned.isEmpty) return null;

    String? resolvedParentId;
    String? replyToUserId;
    String? replyToName;

    if (parentId != null && parentId.isNotEmpty) {
      final target = await _remote.client
          .from('comments')
          .select('id, user_id, parent_id')
          .eq('id', parentId)
          .eq('drop_id', dropId)
          .maybeSingle();

      if (target != null) {
        resolvedParentId =
            target['parent_id']?.toString() ?? target['id']?.toString();
        replyToUserId = target['user_id']?.toString();
        if (replyToUserId != null && replyToUserId.isNotEmpty) {
          final targetProfile = await _remote.client
              .from('public_profiles')
              .select('display_name')
              .eq('id', replyToUserId)
              .maybeSingle();
          replyToName = targetProfile?['display_name']?.toString() ?? 'Member';
        }
      }
    }

    final inserted = await _remote.client
        .from('comments')
        .insert({
          'drop_id': dropId,
          'user_id': profile.id,
          'content': cleaned,
          if (resolvedParentId != null) 'parent_id': resolvedParentId,
          if (replyToUserId != null) 'reply_to_user_id': replyToUserId,
          if (replyToName != null) 'reply_to_name': replyToName,
        })
        .select('*')
        .single();

    return CommentItem(
      id: inserted['id'].toString(),
      dropId: dropId,
      content: inserted['content']?.toString() ?? cleaned,
      createdAt:
          DateTime.tryParse(inserted['created_at']?.toString() ?? '') ??
              DateTime.now().toUtc(),
      author: profile,
      parentId: inserted['parent_id']?.toString(),
      replyToUserId: inserted['reply_to_user_id']?.toString(),
      replyToName: inserted['reply_to_name']?.toString(),
      likeCount: 0,
      likedByMe: false,
    );
  }

  @override
  Future<(int, bool)?> toggleCommentLike(String commentId) async {
    final profile = await _remote.getCurrentProfile();
    if (profile == null) return null;

    final existing = await _remote.client
        .from('comment_likes')
        .select('id')
        .eq('comment_id', commentId)
        .eq('user_id', profile.id)
        .maybeSingle();

    final bool likedNow;
    if (existing != null) {
      await _remote.client
          .from('comment_likes')
          .delete()
          .eq('id', existing['id']);
      likedNow = false;
    } else {
      await _remote.client.from('comment_likes').insert({
        'comment_id': commentId,
        'user_id': profile.id,
      });
      likedNow = true;
    }

    final rows = List<Map<String, dynamic>>.from(
      await _remote.client
          .from('comment_likes')
          .select('id')
          .eq('comment_id', commentId) as List,
    );
    return (rows.length, likedNow);
  }

  @override
  Future<OgPreviewData?> fetchOgPreview(String url) async {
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

    return _webApi.fetchOgPreview(url);
  }

  @override
  Future<String> submitStory({
    required String url,
    String? title,
    String? squadNote,
    bool notifyInstantly = false,
    String? ogImageUrl,
  }) async {
    final profile = await _remote.getCurrentProfile();
    if (profile == null) {
      throw AuthFailure('Please sign in first to submit a story.');
    }

    final cleanUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final finalTitle = (title != null && title.trim().isNotEmpty)
        ? title.trim()
        : Uri.parse(cleanUrl).host;

    await _remote.client.from('drops').insert({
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
      'squad_note':
          squadNote?.trim().isNotEmpty == true ? squadNote!.trim() : null,
      'notify_instantly': notifyInstantly,
      'og_image_url': ogImageUrl,
    });

    return finalTitle;
  }

  @override
  Future<(List<ActivityItem>, int, int)> fetchActivityFeed() async {
    final results = await Future.wait([
      _remote.client
          .from('comments')
          .select('id, drop_id, created_at')
          .order('created_at', ascending: false)
          .limit(15),
      _remote.client
          .from('reactions')
          .select('id, drop_id, emoji, created_at')
          .order('created_at', ascending: false)
          .limit(20),
      _remote.client
          .from('drops')
          .select('id, title')
          .eq('status', 'published'),
    ]);

    final comments = List<Map<String, dynamic>>.from(results[0] as List);
    final reactions = List<Map<String, dynamic>>.from(results[1] as List);
    final drops = List<Map<String, dynamic>>.from(results[2] as List);

    final dropTitles = {
      for (final d in drops)
        d['id'].toString(): (d['title']?.toString() ?? 'a story'),
    };

    final events = <ActivityItem>[
      for (final c in comments)
        if (dropTitles.containsKey(c['drop_id']?.toString()))
          ActivityItem(
            id: 'c-${c['id']}',
            type: 'comment',
            actorName: 'Someone',
            detail:
                'Someone commented on "${dropTitles[c['drop_id']?.toString()]}"',
            dropId: c['drop_id'].toString(),
            createdAt: DateTime.tryParse(c['created_at']?.toString() ?? '') ??
                DateTime.now().toUtc(),
          ),
      for (final r in reactions)
        if ((r['emoji']?.toString() ?? '') != '👎' &&
            dropTitles.containsKey(r['drop_id']?.toString()))
          ActivityItem(
            id: 'r-${r['id']}',
            type: 'reaction',
            emoji: r['emoji']?.toString() ?? '👍',
            actorName: 'Someone',
            detail: 'Someone liked "${dropTitles[r['drop_id']?.toString()]}"',
            dropId: r['drop_id'].toString(),
            createdAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ??
                DateTime.now().toUtc(),
          ),
    ];

    events.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return (events.take(25).toList(), 0, 0);
  }
}
