import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daily_drop/data/datasources/local/shared_prefs_local_datasource.dart';
import 'package:daily_drop/data/datasources/remote/audio_briefing_remote_datasource.dart';
import 'package:daily_drop/data/datasources/remote/supabase_remote_datasource.dart';
import 'package:daily_drop/data/datasources/remote/web_api_remote_datasource.dart';
import 'package:daily_drop/data/providers/bookmarks_notifier.dart';
import 'package:daily_drop/data/providers/preferences_notifier.dart';
import 'package:daily_drop/data/repositories/account_repository_impl.dart';
import 'package:daily_drop/data/repositories/audio_briefing_repository_impl.dart';
import 'package:daily_drop/data/repositories/bookmarks_repository_impl.dart';
import 'package:daily_drop/data/repositories/community_repository_impl.dart';
import 'package:daily_drop/data/repositories/drops_repository_impl.dart';
import 'package:daily_drop/data/repositories/feedback_repository_impl.dart';
import 'package:daily_drop/data/repositories/game_repository_impl.dart';
import 'package:daily_drop/data/repositories/preferences_repository_impl.dart';
import 'package:daily_drop/domain/entities/preferences_entity.dart';
import 'package:daily_drop/domain/entities/saved_drop_entity.dart';
import 'package:daily_drop/domain/repositories/account_repository.dart';
import 'package:daily_drop/domain/repositories/audio_briefing_repository.dart';
import 'package:daily_drop/domain/repositories/bookmarks_repository.dart';
import 'package:daily_drop/domain/repositories/community_repository.dart';
import 'package:daily_drop/domain/repositories/drops_repository.dart';
import 'package:daily_drop/domain/repositories/feedback_repository.dart';
import 'package:daily_drop/domain/repositories/game_repository.dart';
import 'package:daily_drop/domain/repositories/preferences_repository.dart';

// ==================== CORE INFRASTRUCTURE PROVIDERS ====================

final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPrefsProvider must be overridden in main()');
});

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(supabaseClientProvider).auth.onAuthStateChange;
});

// ==================== DATASOURCE PROVIDERS ====================

final sharedPrefsLocalDataSourceProvider =
    Provider<SharedPrefsLocalDataSource>((ref) {
  return SharedPrefsLocalDataSource(ref.watch(sharedPrefsProvider));
});

final supabaseRemoteDataSourceProvider =
    Provider<SupabaseRemoteDataSource>((ref) {
  return SupabaseRemoteDataSource(ref.watch(supabaseClientProvider));
});

final webApiRemoteDataSourceProvider = Provider<WebApiRemoteDataSource>((ref) {
  return WebApiRemoteDataSource();
});

final audioBriefingRemoteDataSourceProvider =
    Provider<AudioBriefingRemoteDataSource>((ref) {
  return AudioBriefingRemoteDataSource(ref.watch(supabaseClientProvider));
});

// ==================== DOMAIN REPOSITORY PROVIDERS ====================

final dropsRepositoryProvider = Provider<DropsRepository>((ref) {
  return DropsRepositoryImpl(ref.watch(supabaseRemoteDataSourceProvider));
});

final communityRepositoryProvider = Provider<CommunityRepository>((ref) {
  return CommunityRepositoryImpl(
    ref.watch(supabaseRemoteDataSourceProvider),
    ref.watch(webApiRemoteDataSourceProvider),
  );
});

final feedbackRepositoryProvider = Provider<FeedbackRepository>((ref) {
  return FeedbackRepositoryImpl(
    ref.watch(supabaseRemoteDataSourceProvider),
    ref.watch(webApiRemoteDataSourceProvider),
  );
});

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return AccountRepositoryImpl(
    ref.watch(supabaseRemoteDataSourceProvider),
    ref.watch(webApiRemoteDataSourceProvider),
  );
});

final audioBriefingRepositoryProvider =
    Provider<AudioBriefingRepository>((ref) {
  return AudioBriefingRepositoryImpl(
    ref.watch(audioBriefingRemoteDataSourceProvider),
    ref.watch(sharedPrefsProvider),
  );
});

final preferencesRepositoryProvider = Provider<PreferencesRepository>((ref) {
  return PreferencesRepositoryImpl(
    ref.watch(sharedPrefsLocalDataSourceProvider),
  );
});

final bookmarksRepositoryProvider = Provider<BookmarksRepository>((ref) {
  return BookmarksRepositoryImpl(
    ref.watch(sharedPrefsLocalDataSourceProvider),
  );
});

final gameRepositoryProvider = Provider<GameRepository>((ref) {
  return GameRepositoryImpl(
    ref.watch(supabaseRemoteDataSourceProvider),
    ref.watch(sharedPrefsProvider),
  );
});

// ==================== SHARED STATE PROVIDERS ====================

final preferencesProvider =
    StateNotifierProvider<PreferencesNotifier, UserPreferences>((ref) {
  return PreferencesNotifier(ref.watch(preferencesRepositoryProvider));
});

final bookmarksProvider =
    StateNotifierProvider<BookmarksNotifier, List<SavedDropItem>>((ref) {
  return BookmarksNotifier(ref.watch(bookmarksRepositoryProvider));
});
