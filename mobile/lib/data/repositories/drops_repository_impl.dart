import 'package:daily_drop/data/datasources/remote/supabase_remote_datasource.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/domain/repositories/drops_repository.dart';

class DropsRepositoryImpl implements DropsRepository {
  DropsRepositoryImpl(this._remote);

  final SupabaseRemoteDataSource _remote;

  @override
  Future<DropsPageResult> fetchPublishedDropsPage({
    int limit = 5,
    int offset = 0,
    String? source,
  }) async {
    final profile = await _remote.getCurrentProfile();
    final safeLimit = limit.clamp(1, 20);
    final safeOffset = offset < 0 ? 0 : offset;

    var filter =
        _remote.client.from('drops').select('*').eq('status', 'published');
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
      _remote.client.from('reactions').select('*').inFilter('drop_id', dropIds),
      _remote.client
          .from('comments')
          .select('id, drop_id')
          .inFilter('drop_id', dropIds),
      _remote.client
          .from('profiles')
          .select('id, email, display_name, avatar_url, role'),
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
      return _remote.hydrateDropRow(
        row: row,
        profilesById: profilesById,
        reactions: _remote.buildReactionSummaries(
          reactionRows: dropReactions,
          currentProfileId: profile?.id,
        ),
        commentCount: commentCounts[id] ?? 0,
      );
    }).toList();

    return DropsPageResult(
      drops: items,
      hasMore: hasMore,
      nextOffset: safeOffset + items.length,
    );
  }

  @override
  Future<(DropItem?, List<CommentItem>)> fetchDropDetail(String dropId) async {
    final profile = await _remote.getCurrentProfile();
    final row = await _remote.client
        .from('drops')
        .select('*')
        .eq('id', dropId)
        .maybeSingle();

    if (row == null) return (null, const <CommentItem>[]);

    final results = await Future.wait([
      _remote.client.from('reactions').select('*').eq('drop_id', dropId),
      _remote.client
          .from('comments')
          .select('*')
          .eq('drop_id', dropId)
          .order('created_at', ascending: true),
      _remote.client
          .from('profiles')
          .select('id, email, display_name, avatar_url, role'),
    ]);

    final reactionRows = List<Map<String, dynamic>>.from(results[0] as List);
    final commentRows = List<Map<String, dynamic>>.from(results[1] as List);
    final profileRows = List<Map<String, dynamic>>.from(results[2] as List);

    final profilesById = {
      for (final p in profileRows) p['id'].toString(): ProfileSummary.fromJson(p),
    };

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

    final drop = _remote.hydrateDropRow(
      row: row,
      profilesById: profilesById,
      reactions: _remote.buildReactionSummaries(
        reactionRows: reactionRows,
        currentProfileId: profile?.id,
      ),
      commentCount: comments.length,
    );

    return (drop, comments);
  }
}
