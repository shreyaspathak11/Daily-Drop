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
    this.pendingNewDrops = const [],
    this.activeCategory = 'all',
    this.isLoadingInitial = true,
    this.isLoadingMore = false,
    this.isRefreshing = false,
    this.hasMore = true,
    this.nextOffset = 0,
    this.error,
  });

  final List<DropItem> drops;
  final List<DropItem> pendingNewDrops;
  final String activeCategory;
  final bool isLoadingInitial;
  final bool isLoadingMore;
  final bool isRefreshing;
  final bool hasMore;
  final int nextOffset;
  final String? error;

  ShortsFeedState copyWith({
    List<DropItem>? drops,
    List<DropItem>? pendingNewDrops,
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
      pendingNewDrops: pendingNewDrops ?? this.pendingNewDrops,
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

  static const int _initialPageSize = 15;
  static const int _pageSize = 6;
  static const String _kSeenIds = StorageKeys.seenDropIds;
  static const int _maxSeenHistory = 200;

  void _subscribeRealtime() {
    _channel = _client
        .channel('flutter-daily-drop-feed')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'drops',
          callback: (payload) async {
            await checkForNewDrops(notifyIfNewer: true);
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

  /// Tracks viewed drop IDs purely for analytics/history (never reorders the feed queue).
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

  /// Deterministic newest-first queue ordering (latest day + priority + newest timestamp).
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

  List<DropItem> _sortQueue(List<DropItem> raw) {
    if (raw.length <= 1) return raw;
    return List<DropItem>.from(raw)..sort(_compareNewestFirst);
  }

  Future<void> loadInitial({String? category}) async {
    final targetCat = category ?? state.activeCategory;
    state = state.copyWith(
      activeCategory: targetCat,
      isLoadingInitial: true,
      pendingNewDrops: const [],
      hasMore: true,
      nextOffset: 0,
      clearError: true,
    );

    try {
      final page = await _repo
          .fetchPublishedDropsPage(
            limit: _initialPageSize,
            offset: 0,
            source: targetCat,
          )
          .timeout(const Duration(seconds: 12));
      if (state.activeCategory != targetCat) return;

      final ordered = _sortQueue(page.drops);
      state = state.copyWith(
        drops: ordered,
        pendingNewDrops: const [],
        hasMore: page.hasMore,
        nextOffset: page.nextOffset,
        isLoadingInitial: false,
      );

      if (ordered.isNotEmpty) {
        NewsNotificationService.instance.markLatestSeen(ordered.first);
        markDropSeen(ordered.first.id);
      }
    } catch (_) {
      state = state.copyWith(
        isLoadingInitial: false,
        error: 'Could not load stories. Pull or tap refresh to retry.',
      );
    }
  }

  /// Explicit user-initiated refresh (resets cleanly to latest queue at top).
  Future<void> refreshLatest() async {
    if (state.isRefreshing) return;
    state = state.copyWith(isRefreshing: true, clearError: true);
    try {
      final page = await _repo
          .fetchPublishedDropsPage(
            limit: _initialPageSize,
            offset: 0,
            source: state.activeCategory,
          )
          .timeout(const Duration(seconds: 12));
      final ordered = _sortQueue(page.drops);
      state = state.copyWith(
        drops: ordered,
        pendingNewDrops: const [],
        hasMore: page.hasMore,
        nextOffset: page.nextOffset,
        isRefreshing: false,
        isLoadingInitial: false,
      );
      if (ordered.isNotEmpty) {
        await NewsNotificationService.instance.markLatestSeen(ordered.first);
      }
    } catch (_) {
      state = state.copyWith(isRefreshing: false);
    }
  }

  /// Non-disruptive background check (used when resuming after 5 hours or on Realtime insert).
  /// Stages newly arrived stories into `pendingNewDrops` without jumping the user's current page!
  Future<void> checkForNewDrops({bool notifyIfNewer = false}) async {
    // Always clear any stuck loading lock on resume so scrolling never freezes
    if (state.isLoadingMore) {
      state = state.copyWith(isLoadingMore: false);
    }
    if (state.drops.isEmpty) {
      await loadInitial();
      return;
    }

    try {
      final page = await _repo
          .fetchPublishedDropsPage(
            limit: _initialPageSize,
            offset: 0,
            source: state.activeCategory,
          )
          .timeout(const Duration(seconds: 10));

      final existingIds = state.drops.map((d) => d.id).toSet();
      final freshNew = _sortQueue(
        page.drops.where((d) => !existingIds.contains(d.id)).toList(),
      );

      if (freshNew.isNotEmpty) {
        state = state.copyWith(pendingNewDrops: freshNew);
        if (notifyIfNewer) {
          await NewsNotificationService.instance.notifyIfNewDrop(freshNew.first);
        }
      }
    } catch (_) {
      // Silently ignore offline/transient errors on resume
    }
  }

  /// Prepends staged new drops cleanly when user taps "↑ N New Drops".
  void applyPendingNewDrops() {
    if (state.pendingNewDrops.isEmpty) return;
    final staged = state.pendingNewDrops;
    final stagedIds = staged.map((d) => d.id).toSet();
    final remaining =
        state.drops.where((d) => !stagedIds.contains(d.id)).toList();
    state = state.copyWith(
      drops: [...staged, ...remaining],
      pendingNewDrops: const [],
      nextOffset: state.nextOffset + staged.length,
    );
    NewsNotificationService.instance.markLatestSeen(staged.first);
  }

  /// Appends older stories strictly to the end of the queue without reordering existing items.
  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoadingInitial) return;
    final targetCat = state.activeCategory;
    state = state.copyWith(isLoadingMore: true);
    try {
      final page = await _repo
          .fetchPublishedDropsPage(
            limit: _pageSize,
            offset: state.nextOffset,
            source: targetCat,
          )
          .timeout(const Duration(seconds: 10));
      if (state.activeCategory != targetCat) return;

      final existingIds = state.drops.map((d) => d.id).toSet();
      final uniqueOlder = _sortQueue(
        page.drops.where((d) => !existingIds.contains(d.id)).toList(),
      );
      state = state.copyWith(
        drops: [...state.drops, ...uniqueOlder],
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
          reactions: DropItem.applyOptimisticReactionToggle(
            drop.reactions,
            emoji,
          ),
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

  /// Updates comment count optimistically when a user posts inside the comments bottom sheet.
  void incrementCommentCount(String dropId) {
    state = state.copyWith(
      drops: state.drops
          .map(
            (d) => d.id == dropId
                ? d.copyWith(commentCount: d.commentCount + 1)
                : d,
          )
          .toList(),
    );
  }

  /// Ensures a specific drop (e.g. tapped from Activity or Saved) is present in the Home queue.
  /// Returns the index of the drop in `state.drops`, or -1 if not found.
  Future<int> ensureDropInFeed(String dropId) async {
    final existingIdx = state.drops.indexWhere((d) => d.id == dropId);
    if (existingIdx >= 0) return existingIdx;

    try {
      final (drop, _) = await _repo.fetchDropDetail(dropId);
      if (drop == null) return -1;
      final recheck = state.drops.indexWhere((d) => d.id == drop.id);
      if (recheck >= 0) return recheck;
      state = state.copyWith(drops: [drop, ...state.drops]);
      return 0;
    } catch (_) {
      return -1;
    }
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
