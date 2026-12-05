import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/drop_loader.dart';
import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/widgets/sign_in_prompt_dialog.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/presentation/features/audio_briefing/widgets/audio_briefing_sheet.dart';
import 'package:daily_drop/presentation/features/audio_briefing/controller/audio_controller.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/end_of_feed_page.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/short_reel_page.dart';
import 'package:daily_drop/presentation/features/shorts/controller/shorts_controller.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/sign_in_gate_page.dart';

class ShortsFeedScreen extends ConsumerStatefulWidget {
  const ShortsFeedScreen({super.key});

  @override
  ConsumerState<ShortsFeedScreen> createState() => _ShortsFeedScreenState();
}

class _ShortsFeedScreenState extends ConsumerState<ShortsFeedScreen> {
  final PageController _pageController = PageController();
  double _currentPage = 0.0;

  @override
  void initState() {
    super.initState();
    _pageController.addListener(() {
      if (_pageController.hasClients && _pageController.page != null) {
        setState(() => _currentPage = _pageController.page!);
      }
    });
  }

  @override
  void dispose() {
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
    final user = ref.read(supabaseClientProvider).auth.currentUser;
    if (user == null) {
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
    if (autoPlay) {
      audio.playCurrent();
    }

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
    final controller = ref.read(shortsFeedProvider.notifier);

    const freeGuestLimit = 2;
    final visibleDrops = isSignedIn
        ? feed.drops
        : feed.drops.take(freeGuestLimit).toList();
    final totalPages = visibleDrops.length + 1;
    final hasStoryUnderHeader =
        !feed.isLoadingInitial &&
        visibleDrops.isNotEmpty &&
        _currentPage < visibleDrops.length - 0.5;
    final headerInkColor = hasStoryUnderHeader
        ? Colors.white
        : palette.textPrimary;

    return Scaffold(
      backgroundColor: palette.background,
      body: Column(
        children: [
          // FULL-BLEED VERTICAL REELS DECK + TRANSPARENT INSTAGRAM-STYLE HEADER
          Expanded(
            child: Stack(
              children: [
                if (feed.isLoadingInitial)
                  const Center(
                    child: DropLoader(label: 'Dropping latest stories...'),
                  )
                else if (feed.error != null && feed.drops.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            feed.error!,
                            textAlign: TextAlign.center,
                            style: AppFonts.body(
                              size: 13.5,
                              color: palette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: controller.refreshLatest,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (feed.drops.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'No published stories yet.',
                            style: AppFonts.display(
                              size: 16,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextButton(
                            onPressed: controller.refreshLatest,
                            child: const Text('Refresh'),
                          ),
                        ],
                      ),
                    ),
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
                            onSignIn: () => context.push('/login'),
                            onGoToTop: _scrollToTop,
                          );
                        }
                        if (feed.hasMore) {
                          return const Center(
                            child: DropLoader(
                              compact: true,
                              label: 'Dropping more stories...',
                            ),
                          );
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
                        isBookmarked: savedDrops.any((s) => s.drop.id == drop.id),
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
                                        onPressed: () => context.push('/saved'),
                                      )
                                    : null,
                              ),
                            );
                        },
                        onToggleReaction: (emoji) async {
                          final ok = await controller.toggleReaction(
                            drop.id,
                            emoji,
                          );
                          if (!ok && context.mounted) {
                            context.push('/login');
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
                        onOpenChat: () => context.push('/drop/${drop.id}'),
                      );
                    },
                  ),

                // INSTAGRAM-STYLE TRANSPARENT TOP NAV OVERLAY
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: SizedBox(
                      height: 52,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Left Colorful Audio Briefing Icon
                            Align(
                              alignment: Alignment.centerLeft,
                              child: GestureDetector(
                                onTap: () {
                                  MotionCurves.tapTick();
                                  _openAudioSheet(AudioBriefingMode.top5);
                                },
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      begin: Alignment.bottomLeft,
                                      end: Alignment.topRight,
                                      colors: [
                                        Color(0xFF6366F1),
                                        Color(0xFF38BDF8),
                                        Color(0xFFEC4899),
                                      ],
                                    ),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.38),
                                      width: 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF6366F1)
                                            .withValues(alpha: 0.42),
                                        blurRadius: 14,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    LucideIcons.headphones,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),

                            // Centered Title (no app icon)
                            GestureDetector(
                              onTap: () {
                                MotionCurves.tapTick();
                                controller.refreshLatest();
                                _scrollToTop();
                              },
                              child: Text(
                                'Daily Drop',
                                style: AppFonts.display(
                                  size: 20,
                                  weight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                  color: headerInkColor,
                                ).copyWith(
                                  shadows: hasStoryUnderHeader
                                      ? const [
                                          Shadow(
                                            color: Color(0x77000000),
                                            blurRadius: 12,
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                            ),

                            // Right Settings Icon
                            Align(
                              alignment: Alignment.centerRight,
                              child: IconButton(
                                onPressed: () {
                                  MotionCurves.tapTick();
                                  context.push('/settings');
                                },
                                icon: Icon(
                                  LucideIcons.settings,
                                  size: 21,
                                  color: headerInkColor,
                                  shadows: hasStoryUnderHeader
                                      ? const [
                                          Shadow(
                                            color: Color(0x77000000),
                                            blurRadius: 10,
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Floating Mini-Player when native audio is active
                if (audioState.isPlaying || audioState.hasActiveSession)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 8,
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

          // SLEEK FLUSH NATIVE BOTTOM NAVIGATION BAR
          Container(
            padding: EdgeInsets.fromLTRB(
              14,
              8,
              14,
              8 + MediaQuery.paddingOf(context).bottom,
            ),
            decoration: BoxDecoration(
              color: palette.background,
              border: Border(
                top: BorderSide(
                  color: palette.border.withValues(alpha: 0.75),
                  width: 0.8,
                ),
              ),
            ),
            child: Row(
              children: [
                // Feed (Active)
                Expanded(
                  child: GestureDetector(
                    onTap: _scrollToTop,
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accentSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Icon(
                            LucideIcons.layers,
                            size: 19,
                            color: palette.accent,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Feed',
                          style: AppFonts.label(
                            size: 11,
                            weight: FontWeight.w700,
                            color: palette.accent,
                            letterSpacing: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Saved Vault
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      MotionCurves.tapTick();
                      context.push('/saved');
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 5,
                          ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                LucideIcons.bookmark,
                                size: 19,
                                color: palette.textMuted,
                              ),
                              if (savedDrops.isNotEmpty)
                                Positioned(
                                  right: -3,
                                  top: -2,
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFF59E0B),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Saved',
                          style: AppFonts.label(
                            size: 11,
                            weight: FontWeight.w500,
                            color: palette.textMuted,
                            letterSpacing: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Circular Drop Action
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      MotionCurves.impactLight();
                      context.push('/submit');
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: DailyDropColors.brandGradient,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: DailyDropColors.neuralIndigo
                                    .withValues(alpha: 0.28),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(
                            LucideIcons.plus,
                            size: 17,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Drop',
                          style: AppFonts.label(
                            size: 11,
                            weight: FontWeight.w600,
                            color: palette.textPrimary,
                            letterSpacing: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Activity
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      MotionCurves.tapTick();
                      context.push('/activity');
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 5,
                          ),
                          child: Icon(
                            LucideIcons.activity,
                            size: 19,
                            color: palette.textMuted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Activity',
                          style: AppFonts.label(
                            size: 11,
                            weight: FontWeight.w500,
                            color: palette.textMuted,
                            letterSpacing: 0,
                          ),
                        ),
                      ],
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
