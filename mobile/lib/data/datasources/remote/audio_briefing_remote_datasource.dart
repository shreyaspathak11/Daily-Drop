import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daily_drop/core/constants/api_constants.dart';
import 'package:daily_drop/core/services/log_service.dart';

class AudioBriefingRemoteDataSource {
  AudioBriefingRemoteDataSource(this._client);

  final SupabaseClient _client;

  Future<String?> fetchTopBriefingScript() async {
    // 1. Fast path: read today's pre-generated briefing from Supabase
    try {
      final rows = await _client
          .from('audio_briefings')
          .select('script_text, source_hash, created_at')
          .eq('briefing_type', 'top_news')
          .order('created_at', ascending: false)
          .limit(1);

      if (rows.isNotEmpty) {
        final script = (rows.first['script_text'] as String?)?.trim() ?? '';
        if (script.isNotEmpty) {
          return script;
        }
      }
    } catch (error, stackTrace) {
      LogService.instance.warning(
        'Could not read cached audio briefing from Supabase',
        error: error,
        stackTrace: stackTrace,
      );
    }

    // 2. Fallback: request daily edition from agent-service
    try {
      final response = await http
          .get(Uri.parse(ApiConstants.topBriefingUrl))
          .timeout(const Duration(seconds: 16));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final script = (data['script_text'] as String?)?.trim() ?? '';
        if (script.isNotEmpty) {
          return script;
        }
      }
    } catch (error, stackTrace) {
      LogService.instance.warning(
        'Could not fetch audio briefing from agent-service',
        error: error,
        stackTrace: stackTrace,
      );
    }

    return null;
  }
}
