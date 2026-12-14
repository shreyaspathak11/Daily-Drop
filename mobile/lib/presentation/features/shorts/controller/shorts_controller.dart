import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daily_drop/core/constants/storage_keys.dart';
import 'package:daily_drop/core/services/notification_service.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/domain/repositories/community_repository.dart';
import 'package:daily_drop/domain/repositories/drops_repository.dart';

class ShortsFeedState {
  const ShortsFeedState({
    this.drops = const [],
    this.activeCategory = 'all',
    this.isLoadingInitial = true,
    this.isLoadingMore = false,
    this.isRefreshing = false,
    this.hasMore = true,
    this.nextOffset = 0,
    this.error,
  });

  final List<DropItem> drops;
  final String activeCategory;
  final bool isLoadingInitial;
  final bool isLoadingMore;
  final bool isRefreshing;
  final bool hasMore;
  final int nextOffset;
  final String? error;

  ShortsFeedState copyWith({
    List<DropItem>? drops,
    String? activeCategory,
    bool? isLoadingInitial,
    bool? isLoadingMore,
    bool? isRefreshing,
    bool? hasMore,
    int? nextOffset,
    String? error,
    bool clearError = false,
  }) {
    return ShortsFeedState(
      drops: drops ?? this.drops,
      activeCategory: activeCategory ?? this.activeCategory,
      isLoadingInitial: isLoadingInitial ?? this.isLoadingInitial,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      hasMore: hasMore ?? this.hasMore,
      nextOffset: nextOffset ?? this.nextOffset,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class ShortsFeedController extends StateNotifier<ShortsFeedState> {
  ShortsFeedController(
    this._repo,
    this._communityRepo,
    this._client,
    this._prefs,
  ) : super(const ShortsFeedState()) {
    loadInitial();
    _subscribeRealtime();
  }

  final DropsRepository _repo;
  final CommunityRepository _communityRepo;
  final SupabaseClient _client;
  final SharedPreferences _prefs;
  RealtimeChannel? _channel;

  static const int _initialPageSize = 18;
  static const int _pageSize = 6;
  static const String _kSeenIds = StorageKeys.seenDropIds;
  static const int _maxSeenHistory = 200;

  void _subscribeRealtime() {
    _channel = _client
        .channel('flutter-daily-drop-feed')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'drops',
          callback: (payload) async {
            await refreshLatest(notifyIfNewer: true);
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    if (_channel != null) {
      _client.removeChannel(_channel!);
    }
    super.dispose();
  }

  Set<String> _getSeenIds() {
    return (_prefs.getStringList(_kSeenIds) ?? const <String>[]).toSet();
  }

  /// Records a story as viewed so subsequent app launches surface fresh unread news on top.
  Future<void> markDropSeen(String dropId) async {
    if (dropId.isEmpty) return;
    final list = List<String>.from(
      _prefs.getStringList(_kSeenIds) ?? const <String>[],
    );
    if (list.contains(dropId)) return;
    list.add(dropId);
    if (list.length > _maxSeenHistory) {
      list.removeRange(0, list.length - _maxSeenHistory);
    }
    await _prefs.setStringList(_kSeenIds, list);
  }

  String _istDayKey(DateTime dt) {
    final ist = dt.toUtc().add(const Duration(hours: 5, minutes: 30));
    return '${ist.year}-${ist.month.toString().padLeft(2, '0')}-${ist.day.toString().padLeft(2, '0')}';
  }

  int _compareNewestFirst(DropItem a, DropItem b) {
    final aTime = (a.publishedAt ?? a.createdAt).toUtc();
    final bTime = (b.publishedAt ?? b.createdAt).toUtc();
    final dayCmp = _istDayKey(bTime).compareTo(_istDayKey(aTime));
    if (dayCmp != 0) return dayCmp;

    final priorityCmp = b.aiPriorityScore.compareTo(a.aiPriorityScore);
    if (priorityCmp != 0) return priorityCmp;

    final cmp = bTime.compareTo(aTime);
    if (cmp != 0) return cmp;
    return b.createdAt.toUtc().compareTo(a.createdAt.toUtc());
  }

  /// Strict newest-first ordering with unseen stories always prioritized on top.
  /// If the user has already read every story in the current window, rotates fresh recent stories
  /// so opening the app still feels fresh instead of repeating the exact same first card.
  List<DropItem> _rankLatestWithFreshness(List<DropItem> raw) {
    if (raw.length <= 1) return raw;
    final sorted = List<DropItem>.from(raw)..sort(_compareNewestFirst);
    final seen = _getSeenIds();

    final unseen = sorted.where((d) => !seen.contains(d.id)).toList();
    final alreadySeen = sorted.where((d) => seen.contains(d.id)).toList();

    if (unseen.isNotEmpty) {
      return [...unseen, ...alreadySeen];
    }

    // All stories in the latest batch were already viewed:
    // keep the newest pool at the top, rotated freshly for this launch so card 0 varies.
    final recentWindow = min(alreadySeen.length, 8);
    final recentPool = alreadySeen.sublist(0, recentWindow);
    final rest = alreadySeen.sublist(recentWindow);
    final shift = Random().nextInt(recentPool.length);
    final rotatedRecent = [
      ...recentPool.sublist(shift),
      ...recentPool.sublist(0, shift),
    ];
    return [...rotatedRecent, ...rest];
  }

  Future<void> loadInitial({String? category}) async {
    final targetCat = category ?? state.activeCategory;
    state = state.copyWith(
      activeCategory: targetCat,
      isLoadingInitial: true,
      hasMore: true,
      nextOffset: 0,
      clearError: true,
    );

    try {
      final page = await _repo.fetchPublishedDropsPage(
        limit: _initialPageSize,
        offset: 0,
        source: targetCat,
      );
      if (state.activeCategory != targetCat) return;

      final ranked = _rankLatestWithFreshness(page.drops);
      state = state.copyWith(
        drops: ranked,
        hasMore: page.hasMore,
        nextOffset: page.nextOffset,
        isLoadingInitial: false,
      );

      if (page.drops.isNotEmpty) {
        final newest = (List<DropItem>.from(page.drops)
              ..sort(_compareNewestFirst))
            .first;
        NewsNotificationService.instance.markLatestSeen(newest);
      }
      if (ranked.isNotEmpty) {
        markDropSeen(ranked.first.id);
      }
    } catch (_) {
      state = state.copyWith(
        isLoadingInitial: false,
        error: 'Could not load stories. Pull or tap refresh to retry.',
      );
    }
  }

  Future<void> refreshLatest({bool notifyIfNewer = false}) async {
    if (state.isRefreshing) return;
    state = state.copyWith(isRefreshing: true, clearError: true);
    try {
      final page = await _repo.fetchPublishedDropsPage(
        limit: _initialPageSize,
        offset: 0,
        source: state.activeCategory,
      );
      final ranked = _rankLatestWithFreshness(page.drops);
      state = state.copyWith(
        drops: ranked,
        hasMore: page.hasMore,
        nextOffset: page.nextOffset,
        isRefreshing: false,
        isLoadingInitial: false,
      );
      if (page.drops.isNotEmpty) {
        final newest = (List<DropItem>.from(page.drops)
              ..sort(_compareNewestFirst))
            .first;
        if (notifyIfNewer) {
          await NewsNotificationService.instance.notifyIfNewDrop(newest);
        } else {
          await NewsNotificationService.instance.markLatestSeen(newest);
        }
      }
    } catch (_) {
      state = state.copyWith(isRefreshing: false);
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoadingInitial) return;
    final targetCat = state.activeCategory;
    state = state.copyWith(isLoadingMore: true);
    try {
      final page = await _repo.fetchPublishedDropsPage(
        limit: _pageSize,
        offset: state.nextOffset,
        source: targetCat,
      );
      if (state.activeCategory != targetCat) return;
      final existingIds = state.drops.map((d) => d.id).toSet();
      final uniqueNew =
          page.drops.where((d) => !existingIds.contains(d.id)).toList()
            ..sort(_compareNewestFirst);
      state = state.copyWith(
        drops: [...state.drops, ...uniqueNew],
        hasMore: page.hasMore,
        nextOffset: page.nextOffset,
        isLoadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  /// Returns `false` if user is not signed in (caller should route to Sign In).
  Future<bool> toggleReaction(String dropId, String emoji) async {
    if (_client.auth.currentUser == null) {
      return false;
    }

    state = state.copyWith(
      drops: state.drops.map((drop) {
        if (drop.id != dropId) return drop;
        return drop.copyWith(
          reactions: drop.reactions.map((r) {
            if (r.emoji != emoji) return r;
            final next = !r.reactedByMe;
            return r.copyWith(
              reactedByMe: next,
              count: (r.count + (next ? 1 : -1)).clamp(0, 99999),
            );
          }).toList(),
        );
      }).toList(),
    );

    final updated = await _communityRepo.toggleReaction(dropId, emoji);
    if (updated != null) {
      state = state.copyWith(
        drops: state.drops
            .map((d) => d.id == dropId ? d.copyWith(reactions: updated) : d)
            .toList(),
      );
    }
    return true;
  }
}

final shortsFeedProvider =
    StateNotifierProvider<ShortsFeedController, ShortsFeedState>((ref) {
  return ShortsFeedController(
    ref.watch(dropsRepositoryProvider),
    ref.watch(communityRepositoryProvider),
    ref.watch(supabaseClientProvider),
    ref.watch(sharedPrefsProvider),
  );
});
