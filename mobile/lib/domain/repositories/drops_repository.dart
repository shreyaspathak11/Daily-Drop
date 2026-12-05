import 'package:daily_drop/domain/entities/drop_entity.dart';

abstract class DropsRepository {
  Future<DropsPageResult> fetchPublishedDropsPage({
    int limit = 5,
    int offset = 0,
    String? source,
  });

  Future<(DropItem?, List<CommentItem>)> fetchDropDetail(String dropId);
}
