import 'package:daily_drop/domain/entities/drop_entity.dart';

abstract class AccountRepository {
  Future<ProfileSummary?> getCurrentProfile();

  Future<void> deleteCurrentAccount();
}
