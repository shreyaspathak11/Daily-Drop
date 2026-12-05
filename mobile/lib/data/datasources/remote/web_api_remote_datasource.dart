import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:daily_drop/core/constants/api_constants.dart';
import 'package:daily_drop/core/constants/app_constants.dart';
import 'package:daily_drop/core/errors/app_failure.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';

class WebApiRemoteDataSource {
  Future<OgPreviewData?> fetchOgPreview(String url) async {
    try {
      final res = await http
          .post(
            Uri.parse(ApiConstants.ogPreviewUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'url': url}),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final preview = body['preview'] as Map<String, dynamic>?;
      if (preview == null) return null;
      return OgPreviewData(
        title: preview['title']?.toString() ?? url,
        siteName: preview['siteName']?.toString() ?? Uri.parse(url).host,
        image: preview['image'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> submitFeedback({
    required String category,
    required String message,
    required String senderName,
    int? rating,
    String? senderEmail,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse(ApiConstants.feedbackUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'category': category,
              'rating': rating,
              'message': message.trim(),
              'senderName': senderName,
              'senderEmail': senderEmail,
              'platform': 'android',
            }),
          )
          .timeout(AppConstants.defaultHttpTimeout);
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<void> deleteAccount({required String accessToken}) async {
    final response = await http
        .delete(
          Uri.parse(ApiConstants.deleteAccountUrl),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $accessToken',
          },
        )
        .timeout(AppConstants.deleteAccountTimeout);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    String message = 'Could not delete account right now.';
    try {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (decoded['error'] is String) {
        message = decoded['error'] as String;
      }
    } catch (_) {}

    throw ServerFailure(message, statusCode: response.statusCode);
  }
}
