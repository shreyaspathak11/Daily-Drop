import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daily_drop/core/models/drop_model.dart';
import 'package:daily_drop/core/services/notification_service.dart';
import 'package:daily_drop/data/drops_repository.dart';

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
  ShortsFeedController(this._repo, this._client)
      : super(const ShortsFeedState()) {
    loadInitial();
    _subscribeRealtime();
  }

  final DropsRepository _repo;
  final SupabaseClient _client;
  RealtimeChannel? _channel;
  static const int _pageSize = 5;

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
        limit: _pageSize,
        offset: 0,
        source: targetCat,
      );
      if (state.activeCategory != targetCat) return;
      state = state.copyWith(
        drops: page.drops,
        hasMore: page.hasMore,
        nextOffset: page.nextOffset,
        isLoadingInitial: false,
      );
      if (page.drops.isNotEmpty) {
        NewsNotificationService.instance.markLatestSeen(page.drops.first);
      }
    } catch (err) {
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
        limit: _pageSize,
        offset: 0,
        source: state.activeCategory,
      );
      state = state.copyWith(
        drops: page.drops,
        hasMore: page.hasMore,
        nextOffset: page.nextOffset,
        isRefreshing: false,
        isLoadingInitial: false,
      );
      if (page.drops.isNotEmpty) {
        if (notifyIfNewer) {
          await NewsNotificationService.instance.notifyIfNewDrop(
            page.drops.first,
          );
        } else {
          await NewsNotificationService.instance.markLatestSeen(
            page.drops.first,
          );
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
          page.drops.where((d) => !existingIds.contains(d.id)).toList();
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

    // Optimistic update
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

    final updated = await _repo.toggleReaction(dropId, emoji);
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
    ref.watch(supabaseClientProvider),
  );
});

