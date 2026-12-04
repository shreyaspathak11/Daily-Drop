import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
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

const _categories = <(String, String)>[
  ('all', 'For You'),
  ('anthropic', 'Anthropic'),
  ('rss', 'AI Labs'),
  ('github', 'GitHub'),
  ('hackernews', 'HackerNews'),
  ('reddit', 'Reddit'),
  ('arxiv', 'Papers'),
  ('friend', 'Community'),
];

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

    final totalPages = feed.drops.length + (feed.hasMore ? 1 : 1);

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // MINIMAL FUTURISTIC TOP BAR
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: _scrollToTop,
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.asset(
                            'assets/images/logo.png',
                            width: 26,
                            height: 26,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Text(
                          'DAILY DROP',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          MotionCurves.tapTick();
                          _openAudioSheet(AudioBriefingMode.top5);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            gradient: DailyDropColors.brandGradient,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                LucideIcons.headphones,
                                size: 13,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Audio',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          MotionCurves.tapTick();
                          controller.refreshLatest();
                          _scrollToTop();
                        },
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: palette.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: palette.border),
                          ),
                          child: Icon(
                            LucideIcons.refreshCw,
                            size: 14,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          MotionCurves.tapTick();
                          context.push('/settings');
                        },
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: palette.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: palette.border),
                          ),
                          child: Icon(
                            LucideIcons.settings,
                            size: 15,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // CATEGORY FILTER PILLS
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final (id, label) = _categories[index];
                  final selected = feed.activeCategory == id;
                  return GestureDetector(
                    onTap: () {
                      MotionCurves.tapTick();
                      controller.loadInitial(category: id);
                      if (_pageController.hasClients) {
                        _pageController.jumpToPage(0);
                      }
                    },
                    child: AnimatedContainer(
                      duration: MotionCurves.fast,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: selected
                            ? (palette.isLight
                                ? const Color(0xFF0F172A)
                                : DailyDropColors.electricSky)
                            : palette.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: selected ? Colors.transparent : palette.border,
                        ),
                      ),
                      child: Text(
                        label,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? Colors.white
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // EDGE-TO-EDGE 120FPS VERTICAL REELS DECK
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
                              style: GoogleFonts.inter(
                                fontSize: 13.5,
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
                              'No published stories in this channel yet.',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextButton(
                              onPressed: () =>
                                  controller.loadInitial(category: 'all'),
                              child: const Text('Back to For You'),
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
                        // Instagram-style on-demand fetch when 2 cards from end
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
                            final ok =
                                await controller.toggleReaction(drop.id, emoji);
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

                  // Floating Mini-Player when native audio is playing in background
                  if (audioState.isPlaying || audioState.hasActiveSession)
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 12,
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

            // MINIMAL 3-ITEM BOTTOM DOCK
            Container(
              padding: EdgeInsets.fromLTRB(
                24,
                10,
                24,
                10 + MediaQuery.paddingOf(context).bottom,
              ),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(top: BorderSide(color: palette.border)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: _scrollToTop,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.layoutGrid,
                          size: 19,
                          color: palette.accent,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Feed',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: palette.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      MotionCurves.impactLight();
                      context.push('/submit');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        gradient: DailyDropColors.brandGradient,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: DailyDropColors.electricSky
                                .withValues(alpha: 0.32),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.plus,
                            size: 16,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Drop',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      MotionCurves.tapTick();
                      context.push('/activity');
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.users,
                          size: 19,
                          color: palette.textMuted,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Activity',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

