import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';

class SupabaseRemoteDataSource {
  SupabaseRemoteDataSource(this.client);

  final SupabaseClient client;

  Future<ProfileSummary?> getCurrentProfile() async {
    final user = client.auth.currentUser;
    final email = user?.email?.toLowerCase();
    if (user == null || email == null || email.isEmpty) return null;

    final existing = await client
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
      final inserted = await client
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

  List<ReactionSummary> buildReactionSummaries({
    required List<Map<String, dynamic>> reactionRows,
    required String? currentProfileId,
  }) {
    return DropItem.defaultEmojis.map((emoji) {
      final matching =
          reactionRows.where((r) => r['emoji']?.toString() == emoji).toList();
      final reactedByMe = currentProfileId != null &&
          matching.any((r) => r['user_id']?.toString() == currentProfileId);
      return ReactionSummary(
        emoji: emoji,
        count: emoji == '👎' ? 0 : matching.length,
        reactedByMe: reactedByMe,
      );
    }).toList();
  }

  DropItem hydrateDropRow({
    required Map<String, dynamic> row,
    required Map<String, ProfileSummary> profilesById,
    required List<ReactionSummary> reactions,
    required int commentCount,
  }) {
    final submitterId = row['submitted_by']?.toString();
    return DropItem(
      id: row['id'].toString(),
      title: row['title']?.toString() ?? '',
      url: row['url']?.toString() ?? '',
      source: row['source']?.toString() ?? 'rss',
      tags: (row['tags'] as List? ?? []).map((e) => e.toString()).toList(),
      summaryBullets: (row['summary_bullets'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      viewCount: (row['view_count'] as num?)?.toInt() ?? 0,
      aiPriorityScore: (row['ai_priority_score'] as num?)?.toInt() ?? 75,
      createdAt: DateTime.tryParse(row['created_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      publishedAt: DateTime.tryParse(row['published_at']?.toString() ?? ''),
      ogImageUrl: row['og_image_url'] as String?,
      squadNote: row['squad_note'] as String?,
      submitter: submitterId != null ? profilesById[submitterId] : null,
      reactions: reactions,
      commentCount: commentCount,
    );
  }
}
