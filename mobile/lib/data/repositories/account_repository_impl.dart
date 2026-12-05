import 'package:daily_drop/core/errors/app_failure.dart';
import 'package:daily_drop/data/datasources/remote/supabase_remote_datasource.dart';
import 'package:daily_drop/data/datasources/remote/web_api_remote_datasource.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/domain/repositories/account_repository.dart';

class AccountRepositoryImpl implements AccountRepository {
  AccountRepositoryImpl(this._remote, this._webApi);

  final SupabaseRemoteDataSource _remote;
  final WebApiRemoteDataSource _webApi;

  @override
  Future<ProfileSummary?> getCurrentProfile() => _remote.getCurrentProfile();

  @override
  Future<void> deleteCurrentAccount() async {
    final session = _remote.client.auth.currentSession;
    if (session == null) {
      throw AuthFailure('No active session to delete.');
    }

    await _webApi.deleteAccount(accessToken: session.accessToken);
    await _remote.client.auth.signOut();
  }
}
