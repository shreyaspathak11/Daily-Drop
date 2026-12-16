import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/domain/repositories/community_repository.dart';

class ActivityFeedState {
  const ActivityFeedState({
    this.events = const [],
    this.activeToday = 0,
    this.memberCount = 0,
    this.isLoading = false,
    this.hasLoaded = false,
    this.lastFetchedAt,
  });

  final List<ActivityItem> events;
  final int activeToday;
  final int memberCount;
  final bool isLoading;
  final bool hasLoaded;
  final DateTime? lastFetchedAt;

  ActivityFeedState copyWith({
    List<ActivityItem>? events,
    int? activeToday,
    int? memberCount,
    bool? isLoading,
    bool? hasLoaded,
    DateTime? lastFetchedAt,
  }) {
    return ActivityFeedState(
      events: events ?? this.events,
      activeToday: activeToday ?? this.activeToday,
      memberCount: memberCount ?? this.memberCount,
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      lastFetchedAt: lastFetchedAt ?? this.lastFetchedAt,
    );
  }
}

class ActivityFeedController extends StateNotifier<ActivityFeedState> {
  ActivityFeedController(this._communityRepo)
      : super(const ActivityFeedState());

  final CommunityRepository _communityRepo;
  static const Duration _staleDuration = Duration(minutes: 2);
  bool _inFlight = false;

  Future<void> loadIfNeeded({bool force = false}) async {
    if (_inFlight) return;
    final last = state.lastFetchedAt;
    final isFresh = state.hasLoaded &&
        last != null &&
        DateTime.now().difference(last) < _staleDuration;
    if (!force && isFresh) return;

    _inFlight = true;
    // Never flash a full-screen loader when cached items are already visible
    if (!state.hasLoaded && state.events.isEmpty) {
      state = state.copyWith(isLoading: true);
    }

    try {
      final (events, active, total) = await _communityRepo
          .fetchActivityFeed()
          .timeout(const Duration(seconds: 10));
      state = state.copyWith(
        events: events,
        activeToday: active,
        memberCount: total,
        isLoading: false,
        hasLoaded: true,
        lastFetchedAt: DateTime.now(),
      );
    } catch (_) {
      state = state.copyWith(isLoading: false, hasLoaded: true);
    } finally {
      _inFlight = false;
    }
  }
}

final activityFeedProvider =
    StateNotifierProvider<ActivityFeedController, ActivityFeedState>((ref) {
  return ActivityFeedController(ref.watch(communityRepositoryProvider));
});
