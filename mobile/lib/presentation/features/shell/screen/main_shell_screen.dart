import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/sign_in_prompt_dialog.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/presentation/features/audio_briefing/controller/audio_controller.dart';
import 'package:daily_drop/presentation/features/audio_briefing/widgets/audio_briefing_sheet.dart';
import 'package:daily_drop/presentation/features/game/controller/game_controller.dart';
import 'package:daily_drop/presentation/features/game/widgets/catch_the_drop_sheet.dart';
import 'package:daily_drop/presentation/features/shorts/controller/shorts_controller.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/shorts_bottom_nav_bar.dart';
import 'package:daily_drop/presentation/features/shorts/widgets/shorts_top_overlay_bar.dart';

/// Signals the Home feed to smoothly scroll to page 0 or jump to a specific drop ID.
final feedScrollToTopSignalProvider = StateProvider<int>((ref) => 0);
final feedJumpToDropSignalProvider = StateProvider<String?>((ref) => null);
final feedHasStoryUnderHeaderProvider = StateProvider<bool>((ref) => false);

/// Persistent single-page shell hosting Feed (0), Saved (1), Drop (2), and Activity (3).
/// Top bar and Bottom Navigation Bar stay fixed while only the active tab content swaps.
class MainShellScreen extends ConsumerWidget {
  const MainShellScreen({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  void _openAudio(BuildContext context, WidgetRef ref) {
    if (ref.read(supabaseClientProvider).auth.currentUser == null) {
      showSignInPromptDialog(context);
      return;
    }

    final feed = ref.read(shortsFeedProvider);
    if (feed.drops.isEmpty) return;

    final audio = ref.read(audioBriefingProvider.notifier);
    audio.preparePlaylist(
      drops: feed.drops,
      mode: AudioBriefingMode.top5,
      speed: ref.read(preferencesProvider).audioSpeed,
    );
    audio.playCurrent();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioBriefingSheet(
        onJumpToDrop: (dropId) {
          navigationShell.goBranch(0);
          ref.read(feedJumpToDropSignalProvider.notifier).state = dropId;
        },
      ),
    );
  }

  void _openGame(BuildContext context, WidgetRef ref) {
    showCatchTheDropSheet(
      context,
      onJumpToDrop: (dropId) {
        final hasInFeed =
            ref.read(shortsFeedProvider).drops.any((d) => d.id == dropId);
        if (hasInFeed) {
          navigationShell.goBranch(0);
          ref.read(feedJumpToDropSignalProvider.notifier).state = dropId;
        } else {
          context.push(RouteNames.dropDetailPath(dropId));
        }
      },
    );
  }

  void _selectBranch(WidgetRef ref, int index) {
    final alreadyActive = navigationShell.currentIndex == index;
    navigationShell.goBranch(index, initialLocation: alreadyActive);
    if (index == 0 && alreadyActive) {
      ref.read(feedScrollToTopSignalProvider.notifier).state++;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final currentIndex = navigationShell.currentIndex;
    final isFeedTab = currentIndex == 0;
    final hasStoryUnderHeader =
        isFeedTab && ref.watch(feedHasStoryUnderHeaderProvider);
    final savedDrops = ref.watch(bookmarksProvider);
    final audioState = ref.watch(audioBriefingProvider);
    final gameStreak =
        ref.watch(dailyGameProvider.select((s) => s.stats.streak));

    final topBar = ShortsTopOverlayBar(
      hasStoryUnderHeader: hasStoryUnderHeader,
      gameStreak: gameStreak,
      onAudioTap: () => _openAudio(context, ref),
      onGameTap: () => _openGame(context, ref),
      onTitleTap: () {
        if (isFeedTab) {
          ref.read(shortsFeedProvider.notifier).refreshLatest();
          ref.read(feedScrollToTopSignalProvider.notifier).state++;
        } else {
          navigationShell.goBranch(0);
        }
      },
      onSettingsTap: () => context.push(RouteNames.settings),
    );

    return Scaffold(
      backgroundColor: palette.background,
      body: Column(
        children: [
          if (!isFeedTab)
            Container(
              decoration: BoxDecoration(
                color: palette.background,
                border: Border(
                  bottom: BorderSide(
                    color: palette.border.withValues(alpha: 0.7),
                    width: 0.8,
                  ),
                ),
              ),
              child: topBar,
            ),
          Expanded(
            child: Stack(
              children: [
                navigationShell,
                if (isFeedTab)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: topBar,
                  ),
                if (audioState.isPlaying || audioState.hasActiveSession)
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
          ShortsBottomNavBar(
            activeIndex: currentIndex,
            hasSavedDrops: savedDrops.isNotEmpty,
            onFeedTap: () => _selectBranch(ref, 0),
            onSavedTap: () => _selectBranch(ref, 1),
            onContributeTap: () => _selectBranch(ref, 2),
            onActivityTap: () => _selectBranch(ref, 3),
          ),
        ],
      ),
    );
  }
}
