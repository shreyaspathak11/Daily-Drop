import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/drop_loader.dart';
import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/data/preferences_provider.dart';
import 'package:daily_drop/features/audio_briefing/audio_briefing_sheet.dart';
import 'package:daily_drop/features/audio_briefing/audio_controller.dart';
import 'package:daily_drop/features/shorts/end_of_feed_page.dart';
import 'package:daily_drop/features/shorts/short_reel_page.dart';
import 'package:daily_drop/features/shorts/shorts_controller.dart';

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
    final audioState = ref.watch(audioBriefingProvider);
    final controller = ref.read(shortsFeedProvider.notifier);

    final totalPages = feed.drops.length + 1;
    final showTop5Fab =
        feed.drops.isNotEmpty &&
        !audioState.isPlaying &&
        !audioState.hasActiveSession;
    final hasStoryUnderHeader =
        !feed.isLoadingInitial &&
        feed.drops.isNotEmpty &&
        _currentPage < feed.drops.length - 0.5;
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
                      if (feed.hasMore && index >= feed.drops.length - 2) {
                        controller.loadMore();
                      }
                    },
                    itemBuilder: (context, index) {
                      if (index >= feed.drops.length) {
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

                      final drop = feed.drops[index];
                      final delta = (index - _currentPage).clamp(-1.0, 1.0);

                      return ShortReelPage(
                        drop: drop,
                        preferences: prefs,
                        parallaxOffset: delta,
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

                // FLOATING ACTION BUTTON: TOP 5 AUDIO BRIEFING
                if (showTop5Fab)
                  Positioned(
                    right: 16,
                    bottom: 66,
                    child: GestureDetector(
                      onTap: () {
                        MotionCurves.impactLight();
                        _openAudioSheet(AudioBriefingMode.top5);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          gradient: DailyDropColors.brandGradient,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: DailyDropColors.neuralIndigo
                                  .withValues(alpha: 0.36),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.headphones,
                              size: 16,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Top 5',
                              style: AppFonts.label(
                                size: 12.5,
                                weight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.1,
                              ),
                            ),
                          ],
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
              24,
              8,
              24,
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
                            horizontal: 16,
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

                // Center Circular Drop Action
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
                            horizontal: 16,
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
