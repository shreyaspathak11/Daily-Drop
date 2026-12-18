import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/guide/navigation_guide_sheet.dart';
import 'package:daily_drop/core/widgets/guide/section_guide_tip_card.dart';
import 'package:daily_drop/core/widgets/sign_in_prompt_dialog.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/presentation/features/audio_briefing/controller/audio_controller.dart';
import 'package:daily_drop/presentation/features/audio_briefing/widgets/audio_briefing_sheet.dart';
import 'package:daily_drop/presentation/features/game/controller/game_controller.dart';
import 'package:daily_drop/presentation/features/game/widgets/catch_the_drop_sheet.dart';
import 'package:daily_drop/presentation/features/shell/screen/main_shell_screen.dart';
import 'package:daily_drop/presentation/features/shorts/controller/shorts_controller.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/end_of_feed_page.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/short_reel_page.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/short_reel_skeleton.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/shorts_bottom_nav_bar.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/shorts_status_view.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/shorts_top_overlay_bar.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/sign_in_gate_page.dart';

class ShortsFeedScreen extends ConsumerStatefulWidget {
  const ShortsFeedScreen({super.key, this.embeddedInShell = false});

  final bool embeddedInShell;

  @override
  ConsumerState<ShortsFeedScreen> createState() => _ShortsFeedScreenState();
}

class _ShortsFeedScreenState extends ConsumerState<ShortsFeedScreen>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  double _currentPage = 0.0;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController.addListener(() {
      if (_pageController.hasClients && _pageController.page != null) {
        setState(() => _currentPage = _pageController.page!);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Pre-warm today's Catch the Drop game in Riverpod so opening it is instant
      ref.read(dailyGameProvider.notifier).loadIfNeeded();
      final user = ref.read(supabaseClientProvider).auth.currentUser;
      if (user == null) return;
      final prefs = ref.read(sharedPrefsProvider);
      final seenKey = '${navGuideSeenKey}_${user.id}';
      if (prefs.getBool(seenKey) != true) {
        prefs.setBool(seenKey, true);
        showNavigationGuideSheet(context);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final pausedAt = _pausedAt;
      _pausedAt = null;
      if (pausedAt != null &&
          DateTime.now().difference(pausedAt) >= const Duration(minutes: 2)) {
        // Non-disruptive check: never jumps the user off their current story!
        ref.read(shortsFeedProvider.notifier).checkForNewDrops();
        ref.read(dailyGameProvider.notifier).loadIfNeeded();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        0,
        duration: const Duration(milliseconds: 460),
        curve: MotionCurves.smoothOut,
      );
    }
  }

  void _openAudioSheet(
    AudioBriefingMode mode, {
    String? singleDropId,
    bool autoPlay = true,
  }) {
    if (ref.read(supabaseClientProvider).auth.currentUser == null) {
      showSignInPromptDialog(context);
      return;
    }

    final feed = ref.read(shortsFeedProvider);
    if (feed.drops.isEmpty) return;

    final audio = ref.read(audioBriefingProvider.notifier);
    audio.preparePlaylist(
      drops: feed.drops,
      mode: mode,
      singleDropId: singleDropId,
      speed: ref.read(preferencesProvider).audioSpeed,
    );
    if (autoPlay) audio.playCurrent();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioBriefingSheet(
        onJumpToDrop: (dropId) {
          final idx = ref
              .read(shortsFeedProvider)
              .drops
              .indexWhere((d) => d.id == dropId);
          if (idx >= 0 && _pageController.hasClients) {
            _pageController.animateToPage(
              idx,
              duration: MotionCurves.pageTransition,
              curve: MotionCurves.smoothOut,
            );
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final feed = ref.watch(shortsFeedProvider);
    final prefs = ref.watch(preferencesProvider);
    final savedDrops = ref.watch(bookmarksProvider);
    final bookmarksNotifier = ref.read(bookmarksProvider.notifier);
    final authAsync = ref.watch(authStateProvider);
    final isSignedIn = (authAsync.valueOrNull?.session?.user ??
            ref.read(supabaseClientProvider).auth.currentUser) !=
        null;
    final audioState = ref.watch(audioBriefingProvider);
    final gameStreak =
        ref.watch(dailyGameProvider.select((s) => s.stats.streak));
    final controller = ref.read(shortsFeedProvider.notifier);

    if (widget.embeddedInShell) {
      ref.listen<int>(feedScrollToTopSignalProvider, (_, __) => _scrollToTop());
      ref.listen<String?>(feedJumpToDropSignalProvider, (_, dropId) {
        if (dropId == null) return;
        ref.read(feedJumpToDropSignalProvider.notifier).state = null;
        final idx = ref
            .read(shortsFeedProvider)
            .drops
            .indexWhere((d) => d.id == dropId);
        if (idx >= 0 && _pageController.hasClients) {
          _pageController.animateToPage(
            idx,
            duration: MotionCurves.pageTransition,
            curve: MotionCurves.smoothOut,
          );
        }
      });
    }

    const freeGuestLimit = 2;
    final visibleDrops = isSignedIn
        ? feed.drops
        : feed.drops.take(freeGuestLimit).toList();
    final totalPages = visibleDrops.length + 1;
    final hasStoryUnderHeader = !feed.isLoadingInitial &&
        visibleDrops.isNotEmpty &&
        _currentPage < visibleDrops.length - 0.5;

    if (widget.embeddedInShell &&
        ref.read(feedHasStoryUnderHeaderProvider) != hasStoryUnderHeader) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(feedHasStoryUnderHeaderProvider.notifier).state =
              hasStoryUnderHeader;
        }
      });
    }

    return Scaffold(
      backgroundColor: palette.background,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                if (feed.isLoadingInitial)
                  const ShortReelSkeleton()
                else if (feed.error != null && feed.drops.isEmpty)
                  ShortsStatusView(
                    message: feed.error!,
                    actionLabel: 'Retry',
                    isError: true,
                    onAction: controller.refreshLatest,
                  )
                else if (feed.drops.isEmpty)
                  ShortsStatusView(
                    message: 'No published stories yet.',
                    actionLabel: 'Refresh',
                    onAction: controller.refreshLatest,
                  )
                else
                  PageView.builder(
                    controller: _pageController,
                    scrollDirection: Axis.vertical,
                    physics: const BouncingScrollPhysics(),
                    itemCount: totalPages,
                    onPageChanged: (index) {
                      MotionCurves.tapTick();
                      if (index >= 0 && index < visibleDrops.length) {
                        controller.markDropSeen(visibleDrops[index].id);
                      }
                      if (isSignedIn &&
                          feed.hasMore &&
                          index >= visibleDrops.length - 2) {
                        controller.loadMore();
                      }
                    },
                    itemBuilder: (context, index) {
                      if (index >= visibleDrops.length) {
                        if (!isSignedIn) {
                          return SignInGatePage(
                            onSignIn: () => context.push(RouteNames.login),
                            onGoToTop: _scrollToTop,
                          );
                        }
                        if (feed.hasMore) {
                          return const ShortReelSkeleton();
                        }
                        return EndOfFeedPage(
                          isRefreshing: feed.isRefreshing,
                          onGoToTop: _scrollToTop,
                          onCheckNewDrops: () async {
                            await controller.refreshLatest();
                            _scrollToTop();
                          },
                        );
                      }

                      final drop = visibleDrops[index];
                      final delta = (index - _currentPage).clamp(-1.0, 1.0);

                      return ShortReelPage(
                        drop: drop,
                        preferences: prefs,
                        parallaxOffset: delta,
                        isBookmarked:
                            savedDrops.any((s) => s.drop.id == drop.id),
                        onToggleBookmark: () {
                          final nowSaved = bookmarksNotifier.toggle(drop);
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                behavior: SnackBarBehavior.floating,
                                duration: const Duration(seconds: 2),
                                content: Text(
                                  nowSaved
                                      ? 'Saved to your reading vault'
                                      : 'Removed from Saved',
                                ),
                                action: nowSaved
                                    ? SnackBarAction(
                                        label: 'View',
                                        onPressed: () =>
                                            context.go(RouteNames.saved),
                                      )
                                    : null,
                              ),
                            );
                        },
                        onToggleReaction: (emoji) async {
                          final ok =
                              await controller.toggleReaction(drop.id, emoji);
                          if (!ok && context.mounted) {
                            context.push(RouteNames.login);
                          }
                        },
                        onOpenAudio: () => _openAudioSheet(
                          AudioBriefingMode.single,
                          singleDropId: drop.id,
                          autoPlay: true,
                        ),
                        onOpenTranscript: () => _openAudioSheet(
                          AudioBriefingMode.single,
                          singleDropId: drop.id,
                          autoPlay: false,
                        ),
                        onOpenChat: () =>
                            context.push(RouteNames.dropDetailPath(drop.id)),
                      );
                    },
                  ),
                if (!widget.embeddedInShell)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ShortsTopOverlayBar(
                      hasStoryUnderHeader: hasStoryUnderHeader,
                      gameStreak: gameStreak,
                      onAudioTap: () => _openAudioSheet(AudioBriefingMode.top5),
                      onGameTap: () => showCatchTheDropSheet(
                        context,
                        onJumpToDrop: (dropId) {
                          final idx = ref
                              .read(shortsFeedProvider)
                              .drops
                              .indexWhere((d) => d.id == dropId);
                          if (idx >= 0 && _pageController.hasClients) {
                            _pageController.animateToPage(
                              idx,
                              duration: MotionCurves.pageTransition,
                              curve: MotionCurves.smoothOut,
                            );
                          } else {
                            context.push(RouteNames.dropDetailPath(dropId));
                          }
                        },
                      ),
                      onTitleTap: () {
                        controller.refreshLatest();
                        _scrollToTop();
                      },
                      onSettingsTap: () => context.push(RouteNames.settings),
                    ),
                  ),
                if (feed.pendingNewDrops.isNotEmpty && visibleDrops.isNotEmpty)
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + SizeConfig.h(56),
                    left: 0,
                    right: 0,
                    child: Center(
                      child: GestureDetector(
                        onTap: () {
                          MotionCurves.impactLight();
                          controller.applyPendingNewDrops();
                          _scrollToTop();
                        },
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: SizeConfig.w(14),
                            vertical: SizeConfig.h(7),
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B1426).withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFF38BDF8).withValues(alpha: 0.55),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF0EA5E9).withValues(alpha: 0.32),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.arrow_upward_rounded,
                                size: SizeConfig.r(14),
                                color: const Color(0xFF67E8F9),
                              ),
                              SizedBox(width: SizeConfig.w(5)),
                              Text(
                                '${feed.pendingNewDrops.length} New ${feed.pendingNewDrops.length == 1 ? 'Drop' : 'Drops'}',
                                style: TextStyle(
                                  fontSize: SizeConfig.sp(12),
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFFE0F2FE),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (!widget.embeddedInShell &&
                    (audioState.isPlaying || audioState.hasActiveSession))
                  Positioned(
                    left: SizeConfig.relativeWidth(4.2),
                    right: SizeConfig.relativeWidth(4.2),
                    bottom: SizeConfig.h(8),
                    child: AudioMiniPlayerBar(
                      onExpand: () {
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const AudioBriefingSheet(),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          if (!widget.embeddedInShell)
            ShortsBottomNavBar(
              hasSavedDrops: savedDrops.isNotEmpty,
              onFeedTap: _scrollToTop,
              onSavedTap: () => context.go(RouteNames.saved),
              onContributeTap: () => context.go(RouteNames.submit),
              onActivityTap: () => context.go(RouteNames.activity),
            ),
        ],
      ),
    );
  }
}
