import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/share_copy.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/app_bar/primary_app_bar.dart';
import 'package:daily_drop/core/widgets/guide/section_guide_tip_card.dart';
import 'package:daily_drop/core/widgets/keyboard_dismiss_on_tap.dart';
import 'package:daily_drop/core/widgets/sign_in_prompt_dialog.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/presentation/features/audio_briefing/controller/audio_controller.dart';
import 'package:daily_drop/presentation/features/audio_briefing/widgets/audio_briefing_sheet.dart';
import 'package:daily_drop/presentation/features/saved/widgets/saved_empty_vault.dart';
import 'package:daily_drop/presentation/features/saved/widgets/saved_filter_bar.dart';
import 'package:daily_drop/presentation/features/saved/widgets/saved_shelf_card.dart';
import 'package:daily_drop/presentation/features/saved/widgets/saved_spotlight_card.dart';
import 'package:daily_drop/presentation/features/shell/screen/main_shell_screen.dart';

class SavedDropsScreen extends ConsumerStatefulWidget {
  const SavedDropsScreen({super.key, this.embeddedInShell = false});

  final bool embeddedInShell;

  @override
  ConsumerState<SavedDropsScreen> createState() => _SavedDropsScreenState();
}

class _SavedDropsScreenState extends ConsumerState<SavedDropsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _selectedSource = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _sourceTitle(String source) => switch (source) {
        'arxiv' => 'Papers',
        'anthropic' => 'Anthropic',
        'reddit' => 'Reddit',
        'rss' => 'AI News',
        'hackernews' => 'Hacker News',
        'github' => 'GitHub',
        _ => 'Community',
      };

  List<Color> _sourceGradient(String source) => switch (source) {
        'arxiv' => const [Color(0xFF059669), Color(0xFF0F172A)],
        'anthropic' => const [Color(0xFFD97706), Color(0xFF1E1B4B)],
        'github' => const [Color(0xFF6D28D9), Color(0xFF0F172A)],
        'hackernews' => const [Color(0xFFEA580C), Color(0xFF1E293B)],
        'reddit' => const [Color(0xFFE11D48), Color(0xFF1E1B4B)],
        _ => const [Color(0xFF4F46E5), Color(0xFF0F172A)],
      };

  Future<void> _shareStory(DropItem drop) async {
    MotionCurves.tapTick();
    final appUrl = '${EnvConfig.webAppUrl}/drop/${drop.id}';
    await Share.share(
      ShareCopy.post(title: drop.title, url: appUrl),
      subject: drop.title,
    );
  }

  void _listenStory(DropItem drop) {
    MotionCurves.tapTick();
    if (ref.read(supabaseClientProvider).auth.currentUser == null) {
      showSignInPromptDialog(context);
      return;
    }

    final audio = ref.read(audioBriefingProvider.notifier);
    audio.preparePlaylist(
      drops: [drop],
      mode: AudioBriefingMode.single,
      singleDropId: drop.id,
      speed: ref.read(preferencesProvider).audioSpeed,
    );
    audio.playCurrent();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AudioBriefingSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final saved = ref.watch(bookmarksProvider);
    final bookmarks = ref.read(bookmarksProvider.notifier);

    final sourceCounts = <String, int>{};
    for (final entry in saved) {
      sourceCounts[entry.drop.source] =
          (sourceCounts[entry.drop.source] ?? 0) + 1;
    }

    final q = _query.trim().toLowerCase();
    final filtered = saved.where((entry) {
      if (_selectedSource != 'all' && entry.drop.source != _selectedSource) {
        return false;
      }
      if (q.isEmpty) return true;
      final hay =
          '${entry.drop.title} ${entry.drop.cleanBullets.join(' ')} ${entry.drop.tags.join(' ')}'
              .toLowerCase();
      return hay.contains(q);
    }).toList();

    final showSpotlight =
        filtered.isNotEmpty && q.isEmpty && _selectedSource == 'all';
    final spotlight = showSpotlight ? filtered.first : null;
    final shelf = showSpotlight ? filtered.skip(1).toList() : filtered;
    final estMins = (saved.length * 0.75).ceil().clamp(1, 999);

    return KeyboardDismissOnTap(
      child: Scaffold(
        backgroundColor: palette.background,
        body: SafeArea(
          top: !widget.embeddedInShell,
          bottom: !widget.embeddedInShell,
          child: Column(
            children: [
              PrimaryAppBar(
                title: 'Saved',
                showBackButton: !widget.embeddedInShell,
                subtitle: saved.isEmpty
                    ? 'Your personal tech reading vault'
                    : '${saved.length} ${saved.length == 1 ? 'story' : 'stories'} · ~$estMins min read',
                actions: [
                  if (saved.isNotEmpty)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: SizeConfig.w(10),
                        vertical: SizeConfig.h(5),
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color:
                              const Color(0xFFF59E0B).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.bookmark,
                            size: SizeConfig.r(12),
                            color: const Color(0xFFF59E0B),
                          ),
                          SizeConfig.horizontalSpacer(1.3),
                          Text(
                            '${saved.length}',
                            style: AppFonts.label(
                              size: SizeConfig.sp(11.5),
                              weight: FontWeight.w700,
                              color: const Color(0xFFD97706),
                              letterSpacing: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  SizeConfig.relativeWidth(4.8),
                  SizeConfig.relativeHeight(0.8),
                  SizeConfig.relativeWidth(4.8),
                  0,
                ),
                child: const SectionGuideTipCard(
                  sectionKey: 'saved',
                  title: 'How Saved Vault Works',
                  tips: [
                    'Tap the bookmark icon on any short to keep it here for offline reading.',
                    'Search by keyword or filter by source, then tap Listen or Read anytime.',
                  ],
                ),
              ),
              Expanded(
                child: saved.isEmpty
                    ? SavedEmptyVault(
                        onExplore: () => context.go(RouteNames.home),
                      )
                    : ListView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          SizeConfig.relativeWidth(4.8),
                          SizeConfig.relativeHeight(1.0),
                          SizeConfig.relativeWidth(4.8),
                          SizeConfig.relativeHeight(3.5),
                        ),
                        children: [
                          SavedFilterBar(
                            searchController: _searchController,
                            query: _query,
                            totalCount: saved.length,
                            sourceCounts: sourceCounts,
                            selectedSource: _selectedSource,
                            sourceTitleBuilder: _sourceTitle,
                            onQueryChanged: (v) => setState(() => _query = v),
                            onClearQuery: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            onSelectSource: (source) =>
                                setState(() => _selectedSource = source),
                          ),
                          SizeConfig.verticalSpacer(1.7),
                          if (spotlight != null) ...[
                            SavedSpotlightCard(
                              item: spotlight,
                              sourceLabel: _sourceTitle(spotlight.drop.source),
                              gradientColors:
                                  _sourceGradient(spotlight.drop.source),
                              onOpen: () {
                                ref
                                    .read(feedJumpToDropSignalProvider.notifier)
                                    .state = spotlight.drop.id;
                                context.go(RouteNames.home);
                              },
                              onListen: () => _listenStory(spotlight.drop),
                              onShare: () => _shareStory(spotlight.drop),
                              onRemove: () {
                                MotionCurves.tapTick();
                                bookmarks.remove(spotlight.drop.id);
                              },
                            ),
                            SizeConfig.verticalSpacer(1.7),
                          ],
                          if (shelf.isEmpty && spotlight == null)
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: SizeConfig.relativeHeight(5.2),
                              ),
                              child: Center(
                                child: Text(
                                  'No saved stories match "$_query".',
                                  style: AppFonts.body(
                                    size: SizeConfig.sp(13.5),
                                    color: palette.textMuted,
                                  ),
                                ),
                              ),
                            )
                          else
                            for (final item in shelf) ...[
                              SavedShelfCard(
                                item: item,
                                sourceLabel: _sourceTitle(item.drop.source),
                                gradientColors:
                                    _sourceGradient(item.drop.source),
                                onOpen: () {
                                  ref
                                      .read(
                                        feedJumpToDropSignalProvider.notifier,
                                      )
                                      .state = item.drop.id;
                                  context.go(RouteNames.home);
                                },
                                onListen: () => _listenStory(item.drop),
                                onShare: () => _shareStory(item.drop),
                                onRemove: () {
                                  MotionCurves.tapTick();
                                  bookmarks.remove(item.drop.id);
                                },
                              ),
                              SizeConfig.verticalSpacer(1.5),
                            ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
