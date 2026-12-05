import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/widgets/sign_in_prompt_dialog.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/domain/entities/saved_drop_entity.dart';
import 'package:daily_drop/presentation/features/audio_briefing/widgets/audio_briefing_sheet.dart';
import 'package:daily_drop/presentation/features/audio_briefing/controller/audio_controller.dart';

class SavedDropsScreen extends ConsumerStatefulWidget {
  const SavedDropsScreen({super.key});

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

  Future<void> _shareAppStory(DropItem drop) async {
    MotionCurves.tapTick();
    final appUrl = '${EnvConfig.webAppUrl}/drop/${drop.id}';
    final summary = drop.cleanBullets.isNotEmpty ? drop.cleanBullets.first : '';
    final text = summary.isNotEmpty
        ? '${drop.title}\n\n$summary\n\nRead on Daily Drop: $appUrl'
        : '${drop.title}\n\nRead on Daily Drop: $appUrl';
    await Share.share(text, subject: drop.title);
  }

  void _listenStory(DropItem drop) {
    MotionCurves.tapTick();
    final user = ref.read(supabaseClientProvider).auth.currentUser;
    if (user == null) {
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

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 16, 6),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () =>
                        context.canPop() ? context.pop() : context.go('/'),
                    icon: Icon(
                      LucideIcons.arrowLeft,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Saved',
                          style: AppFonts.display(
                            size: 20,
                            weight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                        ),
                        Text(
                          saved.isEmpty
                              ? 'Your personal tech reading vault'
                              : '${saved.length} ${saved.length == 1 ? 'story' : 'stories'} Â· ~$estMins min read',
                          style: AppFonts.body(
                            size: 11.5,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (saved.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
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
                          const Icon(
                            LucideIcons.bookmark,
                            size: 12,
                            color: Color(0xFFF59E0B),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${saved.length}',
                            style: AppFonts.label(
                              size: 11.5,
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
            ),

            Expanded(
              child: saved.isEmpty
                  ? _EmptyVaultState(onExplore: () => context.go('/'))
                  : ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                      children: [
                        // Search Input
                        TextField(
                          controller: _searchController,
                          onChanged: (v) => setState(() => _query = v),
                          style: AppFonts.body(
                            size: 13.5,
                            color: palette.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search saved drops...',
                            hintStyle: AppFonts.body(
                              size: 13.5,
                              color: palette.textMuted,
                            ),
                            prefixIcon: Icon(
                              LucideIcons.search,
                              size: 17,
                              color: palette.textMuted,
                            ),
                            suffixIcon: _query.isNotEmpty
                                ? IconButton(
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _query = '');
                                    },
                                    icon: Icon(
                                      LucideIcons.x,
                                      size: 16,
                                      color: palette.textMuted,
                                    ),
                                  )
                                : null,
                            filled: true,
                            fillColor: palette.surface,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: palette.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: palette.border),
                            ),
                          ),
                        ),

                        // Dynamic Source Filter Pills
                        if (sourceCounts.length > 1) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 34,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                _FilterPill(
                                  label: 'All (${saved.length})',
                                  selected: _selectedSource == 'all',
                                  onTap: () =>
                                      setState(() => _selectedSource = 'all'),
                                ),
                                for (final entry in sourceCounts.entries) ...[
                                  const SizedBox(width: 8),
                                  _FilterPill(
                                    label:
                                        '${_sourceTitle(entry.key)} (${entry.value})',
                                    selected: _selectedSource == entry.key,
                                    onTap: () => setState(
                                      () => _selectedSource = entry.key,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 14),

                        // Latest Save Magazine Spotlight Card
                        if (spotlight != null) ...[
                          _SpotlightSavedCard(
                            item: spotlight,
                            sourceLabel: _sourceTitle(spotlight.drop.source),
                            gradientColors:
                                _sourceGradient(spotlight.drop.source),
                            onOpen: () =>
                                context.push('/drop/${spotlight.drop.id}'),
                            onListen: () => _listenStory(spotlight.drop),
                            onShare: () => _shareAppStory(spotlight.drop),
                            onRemove: () {
                              MotionCurves.tapTick();
                              bookmarks.remove(spotlight.drop.id);
                            },
                          ),
                          const SizedBox(height: 14),
                        ],

                        if (shelf.isEmpty && spotlight == null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 42),
                            child: Center(
                              child: Text(
                                'No saved stories match "$_query".',
                                style: AppFonts.body(
                                  size: 13.5,
                                  color: palette.textMuted,
                                ),
                              ),
                            ),
                          )
                        else
                          for (final item in shelf) ...[
                            _SavedShelfCard(
                              item: item,
                              sourceLabel: _sourceTitle(item.drop.source),
                              gradientColors: _sourceGradient(item.drop.source),
                              onOpen: () =>
                                  context.push('/drop/${item.drop.id}'),
                              onListen: () => _listenStory(item.drop),
                              onShare: () => _shareAppStory(item.drop),
                              onRemove: () {
                                MotionCurves.tapTick();
                                bookmarks.remove(item.drop.id);
                              },
                            ),
                            const SizedBox(height: 12),
                          ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyVaultState extends StatelessWidget {
  const _EmptyVaultState({required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 110,
              height: 92,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Transform.rotate(
                    angle: -0.12,
                    child: Container(
                      width: 72,
                      height: 58,
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.border),
                      ),
                    ),
                  ),
                  Transform.rotate(
                    angle: 0.12,
                    child: Container(
                      width: 72,
                      height: 58,
                      decoration: BoxDecoration(
                        color: palette.accentSoft,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.accentBorder),
                      ),
                    ),
                  ),
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: DailyDropColors.brandGradient,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: DailyDropColors.neuralIndigo
                              .withValues(alpha: 0.3),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      LucideIcons.bookmark,
                      size: 24,
                      color: Colors.white,
                    ),
                  )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .moveY(begin: 0, end: -6, duration: 1400.ms),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Your reading vault is empty',
              style: AppFonts.display(
                size: 19,
                weight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Tap the bookmark icon on any short to keep great stories and papers for later.',
              textAlign: TextAlign.center,
              style: AppFonts.body(
                size: 13.5,
                height: 1.5,
                color: palette.textMuted,
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: onExplore,
              icon: const Icon(LucideIcons.arrowRight, size: 15),
              label: const Text('Explore Feed'),
              style: FilledButton.styleFrom(
                backgroundColor: palette.accent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: () {
        MotionCurves.tapTick();
        onTap();
      },
      child: AnimatedContainer(
        duration: MotionCurves.fast,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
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
          style: AppFonts.label(
            size: 11.5,
            weight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Colors.white : palette.textSecondary,
            letterSpacing: 0,
          ),
        ),
      ),
    );
  }
}

class _SpotlightSavedCard extends StatelessWidget {
  const _SpotlightSavedCard({
    required this.item,
    required this.sourceLabel,
    required this.gradientColors,
    required this.onOpen,
    required this.onListen,
    required this.onShare,
    required this.onRemove,
  });

  final SavedDropItem item;
  final String sourceLabel;
  final List<Color> gradientColors;
  final VoidCallback onOpen;
  final VoidCallback onListen;
  final VoidCallback onShare;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final drop = item.drop;
    final hasImg = drop.ogImageUrl != null && drop.ogImageUrl!.isNotEmpty;
    final snippet = drop.cleanBullets.take(2).join(' ');

    return GestureDetector(
      onTap: onOpen,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: 230,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hasImg)
                CachedNetworkImage(
                  imageUrl: drop.ogImageUrl!,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: gradientColors,
                      ),
                    ),
                  ),
                )
              else
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: gradientColors,
                    ),
                  ),
                ),

              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.45, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.35),
                      Colors.black.withValues(alpha: 0.48),
                      Colors.black.withValues(alpha: 0.90),
                    ],
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.48),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                LucideIcons.sparkles,
                                size: 11,
                                color: Color(0xFFFBBF24),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'LATEST SAVE Â· ${sourceLabel.toUpperCase()}',
                                style: AppFonts.label(
                                  size: 10,
                                  weight: FontWeight.w700,
                                  color: const Color(0xFFFBBF24),
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: onRemove,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.48),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.bookmark,
                              size: 15,
                              color: Color(0xFFFBBF24),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      drop.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.display(
                        size: 17,
                        weight: FontWeight.w700,
                        height: 1.25,
                        color: Colors.white,
                      ),
                    ),
                    if (snippet.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        snippet,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.body(
                          size: 12,
                          height: 1.4,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: onOpen,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  LucideIcons.bookOpen,
                                  size: 13,
                                  color: Color(0xFF0F172A),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Open Story',
                                  style: AppFonts.label(
                                    size: 11.5,
                                    weight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                    letterSpacing: 0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: onListen,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.28),
                              ),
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
                                  'Listen',
                                  style: AppFonts.label(
                                    size: 11.5,
                                    weight: FontWeight.w600,
                                    color: Colors.white,
                                    letterSpacing: 0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: onShare,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.28),
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.share2,
                              size: 15,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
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

class _SavedShelfCard extends StatelessWidget {
  const _SavedShelfCard({
    required this.item,
    required this.sourceLabel,
    required this.gradientColors,
    required this.onOpen,
    required this.onListen,
    required this.onShare,
    required this.onRemove,
  });

  final SavedDropItem item;
  final String sourceLabel;
  final List<Color> gradientColors;
  final VoidCallback onOpen;
  final VoidCallback onListen;
  final VoidCallback onShare;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final drop = item.drop;
    final hasImg = drop.ogImageUrl != null && drop.ogImageUrl!.isNotEmpty;
    final snippet = drop.cleanBullets.take(2).join(' ');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: onOpen,
            behavior: HitTestBehavior.opaque,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 76,
                    height: 76,
                    child: hasImg
                        ? CachedNetworkImage(
                            imageUrl: drop.ogImageUrl!,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => _MonogramTile(
                              label: sourceLabel,
                              colors: gradientColors,
                            ),
                          )
                        : _MonogramTile(
                            label: sourceLabel,
                            colors: gradientColors,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${sourceLabel.toUpperCase()} Â· SAVED ${item.savedRelativeTime.toUpperCase()}',
                        style: AppFonts.label(
                          size: 10,
                          weight: FontWeight.w700,
                          color: palette.accent,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        drop.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.display(
                          size: 14,
                          weight: FontWeight.w700,
                          height: 1.28,
                          color: palette.textPrimary,
                        ),
                      ),
                      if (snippet.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          snippet,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.body(
                            size: 12,
                            height: 1.4,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: palette.border.withValues(alpha: 0.8)),
          const SizedBox(height: 8),
          Row(
            children: [
              GestureDetector(
                onTap: onOpen,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: palette.isLight
                        ? const Color(0xFF0F172A)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Read',
                    style: AppFonts.label(
                      size: 11,
                      weight: FontWeight.w700,
                      color: palette.isLight
                          ? Colors.white
                          : const Color(0xFF0F172A),
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onListen,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.headphones,
                        size: 12,
                        color: palette.textSecondary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Listen',
                        style: AppFonts.label(
                          size: 11,
                          weight: FontWeight.w600,
                          color: palette.textSecondary,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: onShare,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  LucideIcons.share2,
                  size: 16,
                  color: palette.textSecondary,
                ),
              ),
              IconButton(
                onPressed: onRemove,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  LucideIcons.trash2,
                  size: 16,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MonogramTile extends StatelessWidget {
  const _MonogramTile({required this.label, required this.colors});

  final String label;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Center(
        child: Text(
          label.substring(0, label.length >= 2 ? 2 : 1).toUpperCase(),
          style: AppFonts.display(
            size: 16,
            weight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
