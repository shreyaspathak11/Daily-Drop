import 'package:daily_drop/data/datasources/remote/supabase_remote_datasource.dart';
import 'package:daily_drop/data/datasources/remote/web_api_remote_datasource.dart';
import 'package:daily_drop/domain/repositories/feedback_repository.dart';

class FeedbackRepositoryImpl implements FeedbackRepository {
  FeedbackRepositoryImpl(this._remote, this._webApi);

  final SupabaseRemoteDataSource _remote;
  final WebApiRemoteDataSource _webApi;

  @override
  Future<bool> submitFeedback({
    required String category,
    required String message,
    int? rating,
    String? senderEmail,
  }) async {
    final user = _remote.client.auth.currentUser;
    final senderName =
        (user?.userMetadata?['full_name'] as String?) ??
        (user?.userMetadata?['name'] as String?) ??
        'Daily Drop Reader';
    final resolvedEmail =
        (senderEmail != null && senderEmail.trim().isNotEmpty)
            ? senderEmail.trim()
            : user?.email;

    final delivered = await _webApi.submitFeedback(
      category: category,
      message: message,
      senderName: senderName,
      rating: rating,
      senderEmail: resolvedEmail,
    );
    if (delivered) return true;

    await _remote.client.from('feedback').insert({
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
