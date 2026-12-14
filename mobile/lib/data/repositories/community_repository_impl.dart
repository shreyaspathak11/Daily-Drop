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

  @override
  Future<CommentItem?> postComment(String dropId, String content) async {
    final profile = await _remote.getCurrentProfile();
    if (profile == null) return null;

    final inserted = await _remote.client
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
          .select('id, drop_id, user_id, content, created_at')
          .order('created_at', ascending: false)
          .limit(15),
      _remote.client
          .from('reactions')
          .select('id, drop_id, user_id, emoji, created_at')
          .order('created_at', ascending: false)
          .limit(15),
      _remote.client
          .from('profiles')
          .select('id, email, display_name, avatar_url, role'),
      _remote.client.from('drops').select('id, title'),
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
      for (final d in drops)
        d['id'].toString(): (d['title']?.toString() ?? 'a story'),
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
        if ((r['emoji']?.toString() ?? '') != '👎')
          ActivityItem(
            id: 'r-${r['id']}',
            type: 'reaction',
            emoji: r['emoji']?.toString() ?? '👍',
            actorName: profileNames[r['user_id']?.toString()] ?? 'Member',
            detail:
                'marked ${ReactionSummary(emoji: r['emoji']?.toString() ?? '👍', count: 0, reactedByMe: false).label} (${r['emoji'] ?? '👍'}) on "${dropTitles[r['drop_id']?.toString()] ?? 'a story'}"',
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
}
