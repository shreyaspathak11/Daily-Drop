import 'package:daily_drop/domain/entities/drop_entity.dart';

abstract class CommunityRepository {
  Future<List<ReactionSummary>?> toggleReaction(String dropId, String emoji);

  Future<(List<CommentItem>, bool)> fetchDropCommentsPage(
    String dropId, {
    int limit = 12,
    int offset = 0,
  });

  Future<CommentItem?> postComment(
    String dropId,
    String content, {
    String? parentId,
  });

  Future<(int, bool)?> toggleCommentLike(String commentId);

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
