import 'package:daily_drop/domain/entities/drop_entity.dart';

abstract class CommunityRepository {
  Future<List<ReactionSummary>?> toggleReaction(String dropId, String emoji);

  Future<CommentItem?> postComment(String dropId, String content);

  Future<OgPreviewData?> fetchOgPreview(String url);

  Future<String> submitStory({
    required String url,
    String? title,
    String? squadNote,
    bool notifyInstantly = false,
    String? ogImageUrl,
  });

  Future<(List<ActivityItem>, int, int)> fetchActivityFeed();
}
