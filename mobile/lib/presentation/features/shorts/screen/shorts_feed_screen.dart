import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/guide/navigation_guide_sheet.dart';
import 'package:daily_drop/core/widgets/guide/section_guide_tip_card.dart';
import 'package:daily_drop/core/widgets/sign_in_prompt_dialog.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/domain/entities/preferences_entity.dart';
import 'package:daily_drop/presentation/features/audio_briefing/controller/audio_controller.dart';
import 'package:daily_drop/presentation/features/audio_briefing/widgets/audio_briefing_sheet.dart';
import 'package:daily_drop/presentation/features/game/controller/game_controller.dart';
import 'package:daily_drop/presentation/features/shell/screen/main_shell_screen.dart';
import 'package:daily_drop/presentation/features/shorts/controller/shorts_controller.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/comments_bottom_sheet.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/end_of_feed_page.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/short_reel_page.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/short_reel_skeleton.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/shorts_status_view.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/sign_in_gate_page.dart';

class ShortsFeedScreen extends ConsumerStatefulWidget {
  const ShortsFeedScreen({
    super.key,
    this.embeddedInShell = false,
    this.initialDropId,
  });

  final bool embeddedInShell;
  final String? initialDropId;

  @override
  ConsumerState<ShortsFeedScreen> createState() => _ShortsFeedScreenState();
}

class _ShortsFeedScreenState extends ConsumerState<ShortsFeedScreen>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  final ValueNotifier<double> _pageNotifier = ValueNotifier<double>(0.0);
  int _activePageIndex = 0;
  DateTime? _pausedAt;
  String? _handledInitialDropId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController.addListener(_onPageScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Pre-warm today's Catch the Drop game in Riverpod so opening it is instant
      ref.read(dailyGameProvider.notifier).loadIfNeeded();
      if (widget.initialDropId != null && widget.initialDropId!.isNotEmpty) {
        _handledInitialDropId = widget.initialDropId;
        _jumpToDrop(widget.initialDropId!);
      }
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
  void didUpdateWidget(covariant ShortsFeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final incoming = widget.initialDropId;
    if (incoming != null &&
        incoming.isNotEmpty &&
        incoming != _handledInitialDropId) {
      _handledInitialDropId = incoming;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _jumpToDrop(incoming);
      });
    }
  }

  Future<void> _jumpToDrop(String dropId) async {
    final idx =
        await ref.read(shortsFeedProvider.notifier).ensureDropInFeed(dropId);
    if (!mounted || idx < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;
      _pageController.animateToPage(
        idx,
        duration: MotionCurves.pageTransition,
        curve: MotionCurves.smoothOut,
      );
    });
  }

  void _onPageScroll() {
    if (_pageController.hasClients && _pageController.page != null) {
      _pageNotifier.value = _pageController.page!;
    }
  }

  void _precacheUpcomingImages(List<DropItem> drops, int fromIndex) {
    if (!mounted) return;
    if (ref.read(preferencesProvider).imageQuality ==
        ImageQualityOption.textOnly) {
      return;
    }
    for (var offset = 1; offset <= 2; offset++) {
      final targetIdx = fromIndex + offset;
      if (targetIdx < 0 || targetIdx >= drops.length) continue;
      final drop = drops[targetIdx];
      final url = (drop.ogImageUrl != null && drop.ogImageUrl!.isNotEmpty)
          ? drop.ogImageUrl!
          : '${EnvConfig.webAppUrl}/api/drops/${drop.id}/cover';
      precacheImage(CachedNetworkImageProvider(url), context)
          .catchError((_) {});
    }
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
    _pageController.removeListener(_onPageScroll);
    _pageController.dispose();
    _pageNotifier.dispose();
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
    final controller = ref.read(shortsFeedProvider.notifier);

    ref.listen<ShortsFeedState>(shortsFeedProvider, (prev, next) {
      if ((prev == null || prev.drops.isEmpty) && next.drops.isNotEmpty) {
        _precacheUpcomingImages(next.drops, _activePageIndex);
      }
    });

    if (widget.embeddedInShell) {
      ref.listen<int>(feedScrollToTopSignalProvider, (_, __) => _scrollToTop());
      ref.listen<String?>(feedJumpToDropSignalProvider, (_, dropId) {
        if (dropId == null || dropId.isEmpty) return;
        ref.read(feedJumpToDropSignalProvider.notifier).state = null;
        _jumpToDrop(dropId);
      });
    }

    const freeGuestLimit = 2;
    final visibleDrops = isSignedIn
        ? feed.drops
        : feed.drops.take(freeGuestLimit).toList();
    final totalPages = visibleDrops.length + 1;
    final hasStoryUnderHeader = !feed.isLoadingInitial &&
        visibleDrops.isNotEmpty &&
        _activePageIndex < visibleDrops.length;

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
                    allowImplicitScrolling: true,
                    physics: const BouncingScrollPhysics(),
                    itemCount: totalPages,
                    onPageChanged: (index) {
                      MotionCurves.tapTick();
                      _activePageIndex = index;
                      if (widget.embeddedInShell) {
                        final hasStory = index < visibleDrops.length;
                        if (ref.read(feedHasStoryUnderHeaderProvider) !=
                            hasStory) {
                          ref
                              .read(feedHasStoryUnderHeaderProvider.notifier)
                              .state = hasStory;
                        }
                      }
                      if (index >= 0 && index < visibleDrops.length) {
                        controller.markDropSeen(visibleDrops[index].id);
                        _precacheUpcomingImages(visibleDrops, index);
                      }
                      if (isSignedIn &&
                          feed.hasMore &&
                          index >= visibleDrops.length - 4) {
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

                      return RepaintBoundary(
                        child: ShortReelPage(
                          key: ValueKey<String>(drop.id),
                          drop: drop,
                          preferences: prefs,
                          pageListenable: _pageNotifier,
                          pageIndex: index,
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
                          onOpenChat: () => showCommentsBottomSheet(
                            context,
                            drop: drop,
                            onCommentAdded: () =>
                                controller.incrementCommentCount(drop.id),
                          ),
                        ),
                      );
                    },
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
                            color: palette.isLight
                                ? Colors.white.withValues(alpha: 0.96)
                                : palette.background == DailyDropColors.amoledBg
                                    ? DailyDropColors.amoledBg
                                        .withValues(alpha: 0.95)
                                    : const Color(0xFF0B1426)
                                        .withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: palette.isLight
                                  ? const Color(0xFF0284C7)
                                      .withValues(alpha: 0.35)
                                  : const Color(0xFF38BDF8)
                                      .withValues(alpha: 0.55),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: palette.isLight
                                    ? const Color(0xFF0F172A)
                                        .withValues(alpha: 0.14)
                                    : const Color(0xFF0EA5E9)
                                        .withValues(alpha: 0.32),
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
                                color: palette.isLight
                                    ? const Color(0xFF0284C7)
                                    : const Color(0xFF67E8F9),
                              ),
                              SizedBox(width: SizeConfig.w(5)),
                              Text(
                                '${feed.pendingNewDrops.length} New ${feed.pendingNewDrops.length == 1 ? 'Drop' : 'Drops'}',
                                style: TextStyle(
                                  fontSize: SizeConfig.sp(12),
                                  fontWeight: FontWeight.w700,
                                  color: palette.isLight
                                      ? const Color(0xFF0F172A)
                                      : const Color(0xFFE0F2FE),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
