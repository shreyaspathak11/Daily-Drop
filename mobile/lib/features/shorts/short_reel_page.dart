import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/models/drop_model.dart';
import 'package:daily_drop/core/models/preferences_model.dart';
import 'package:daily_drop/core/theme/app_theme.dart';

class ShortReelPage extends StatefulWidget {
  const ShortReelPage({
    super.key,
    required this.drop,
    required this.preferences,
    required this.parallaxOffset,
    required this.onToggleReaction,
    required this.onOpenAudio,
    required this.onOpenTranscript,
    required this.onOpenChat,
  });

  final DropItem drop;
  final UserPreferences preferences;
  final double parallaxOffset;
  final Future<void> Function(String emoji) onToggleReaction;
  final VoidCallback onOpenAudio;
  final VoidCallback onOpenTranscript;
  final VoidCallback onOpenChat;

  @override
  State<ShortReelPage> createState() => _ShortReelPageState();
}

class _ShortReelPageState extends State<ShortReelPage> {
  bool _bookmarked = false;

  double get _headlineSize => switch (widget.preferences.textSize) {
        TextSizeOption.small => 18.5,
        TextSizeOption.medium => 20.5,
        TextSizeOption.large => 23.0,
      };

  double get _bodySize => switch (widget.preferences.textSize) {
        TextSizeOption.small => 13.0,
        TextSizeOption.medium => 14.0,
        TextSizeOption.large => 15.5,
      };

  Future<void> _openSourceUrl() async {
    MotionCurves.tapTick();
    final uri = Uri.tryParse(widget.drop.url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _shareStory() async {
    MotionCurves.tapTick();
    await Share.share(
      '${widget.drop.title}\n\n${widget.drop.url}\n\nvia Daily Drop',
      subject: widget.drop.title,
    );
  }

  List<Color> _heroGradientColors(String source) => switch (source) {
        'anthropic' => const [Color(0xFF1E293B), Color(0xFF312E81)],
        'reddit' => const [Color(0xFF431407), Color(0xFF1E1B4B)],
        'github' => const [Color(0xFF0F172A), Color(0xFF1E293B)],
        'hackernews' => const [Color(0xFF0C4A6E), Color(0xFF1E1B4B)],
        'arxiv' => const [Color(0xFF064E3B), Color(0xFF0F172A)],
        _ => const [Color(0xFF0F172A), Color(0xFF1D4ED8)],
      };

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final drop = widget.drop;
    final showImage =
        widget.preferences.imageQuality != ImageQualityOption.textOnly &&
        drop.ogImageUrl != null &&
        drop.ogImageUrl!.isNotEmpty;

    final heroHeight =
        widget.preferences.imageQuality == ImageQualityOption.textOnly
            ? 104.0
            : (MediaQuery.sizeOf(context).height * 0.28).clamp(180.0, 235.0);

    final visibleReactions = drop.reactions
        .where(
          (r) =>
              r.count > 0 ||
              r.emoji == '🔥' ||
              r.emoji == '🚀' ||
              r.emoji == '🤯',
        )
        .take(3)
        .toList();

    final cardColor = palette.isLight ? Colors.white : palette.surface;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Container(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: palette.border),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(
                alpha: palette.isLight ? 0.05 : 0.30,
              ),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(27),
          child: Column(
            children: [
              // 1. FRAMED PARALLAX HERO MEDIA WITH FLOATING GLASS OVERLAYS
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                child: SizedBox(
                  height: heroHeight,
                  width: double.infinity,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Transform.translate(
                          offset: Offset(0, widget.parallaxOffset * 28),
                          child: Transform.scale(
                            scale: 1.04 + widget.parallaxOffset.abs() * 0.05,
                            child: showImage
                                ? CachedNetworkImage(
                                    imageUrl: drop.ogImageUrl!,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) => Shimmer.fromColors(
                                      baseColor: palette.elevated,
                                      highlightColor: palette.surface,
                                      child: const ColoredBox(
                                        color: Colors.white,
                                      ),
                                    ),
                                    errorWidget: (_, __, ___) =>
                                        _EditorialHeroArt(
                                          colors: _heroGradientColors(
                                            drop.source,
                                          ),
                                          drop: drop,
                                        ),
                                  )
                                : _EditorialHeroArt(
                                    colors: _heroGradientColors(drop.source),
                                    drop: drop,
                                  ),
                          ),
                        ),

                        // Subtle vignette for crisp floating badges
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const [0.0, 0.45, 1.0],
                              colors: [
                                Colors.black.withValues(alpha: 0.28),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.62),
                              ],
                            ),
                          ),
                        ),

                        // Top-right glass action pills (Listen, Save, Share)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _GlassCircleButton(
                                icon: LucideIcons.volume2,
                                onTap: () {
                                  MotionCurves.tapTick();
                                  widget.onOpenAudio();
                                },
                              ),
                              const SizedBox(width: 6),
                              _GlassCircleButton(
                                icon: LucideIcons.bookmark,
                                iconColor: _bookmarked
                                    ? const Color(0xFFFBBF24)
                                    : Colors.white,
                                onTap: () {
                                  MotionCurves.impactLight();
                                  setState(() => _bookmarked = !_bookmarked);
                                },
                              ),
                              const SizedBox(width: 6),
                              _GlassCircleButton(
                                icon: LucideIcons.share2,
                                onTap: _shareStory,
                              ),
                            ],
                          ),
                        ),

                        // Bottom-left floating source & time pill
                        Positioned(
                          left: 12,
                          bottom: 12,
                          right: 12,
                          child: Row(
                            children: [
                              _GlassPillBadge(
                                text: '${drop.sourceLabel} · ${drop.relativeTime}',
                              ),
                              const Spacer(),
                              GestureDetector(
                                onTap: () {
                                  MotionCurves.tapTick();
                                  widget.onOpenTranscript();
                                },
                                child: const _GlassPillBadge(
                                  text: 'Transcript',
                                  icon: LucideIcons.alignLeft,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // 2. CRISP EDITORIAL READING BODY
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Hero-linked Plus Jakarta Sans Headline
                      Hero(
                        tag: 'drop-title-${drop.id}',
                        child: Material(
                          color: Colors.transparent,
                          child: Text(
                            drop.title,
                            style: AppFonts.display(
                              size: _headlineSize,
                              weight: FontWeight.w700,
                              height: 1.24,
                              letterSpacing: -0.45,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 14),

                      // 3 Clean Plain-English Bullets
                      ...drop.cleanBullets.take(3).map(
                        (bullet) => Padding(
                          padding: const EdgeInsets.only(bottom: 11),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                margin: const EdgeInsets.only(top: 7),
                                width: 5,
                                height: 14,
                                decoration: BoxDecoration(
                                  gradient: DailyDropColors.brandGradient,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Text(
                                  bullet,
                                  style: AppFonts.body(
                                    size: _bodySize,
                                    height: 1.52,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      if (drop.squadNote != null &&
                          drop.squadNote!.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accentSoft,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: palette.accentBorder),
                          ),
                          child: Text(
                            '"${drop.squadNote!}"',
                            style: AppFonts.body(
                              size: 12.5,
                              fontStyle: FontStyle.italic,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                      ],

                      if (drop.tags.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: drop.tags.take(3).map((tag) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: palette.surface,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: palette.border),
                              ),
                              child: Text(
                                '#${tag.toLowerCase()}',
                                style: AppFonts.label(
                                  size: 10.5,
                                  weight: FontWeight.w600,
                                  color: palette.textMuted,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // 3. SINGLE UNIFIED CLEAN FOOTER (Reactions + Chat + Read Full Story)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: palette.surface,
                  border: Border(top: BorderSide(color: palette.border)),
                ),
                child: Row(
                  children: [
                    // Compact Reactions
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: visibleReactions
                          .map(
                            (r) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _SpringReactionChip(
                                reaction: r,
                                palette: palette,
                                onTap: () => widget.onToggleReaction(r.emoji),
                              ),
                            ),
                          )
                          .toList(),
                    ),

                    const Spacer(),

                    // Squad Chat pill
                    GestureDetector(
                      onTap: () {
                        MotionCurves.tapTick();
                        widget.onOpenChat();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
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
                              LucideIcons.messageSquare,
                              size: 13.5,
                              color: palette.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${drop.commentCount}',
                              style: AppFonts.label(
                                size: 11.5,
                                weight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Compact Read Original pill
                    GestureDetector(
                      onTap: _openSourceUrl,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: palette.isLight
                              ? const Color(0xFF0F172A)
                              : DailyDropColors.electricSky,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Read',
                              style: AppFonts.label(
                                size: 11.5,
                                weight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.1,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              LucideIcons.arrowUpRight,
                              size: 13.5,
                              color: Colors.white,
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
        ),
      ),
    );
  }
}

class _GlassCircleButton extends StatelessWidget {
  const _GlassCircleButton({
    required this.icon,
    required this.onTap,
    this.iconColor = Colors.white,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.38),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: Icon(icon, size: 15, color: iconColor),
          ),
        ),
      ),
    );
  }
}

class _GlassPillBadge extends StatelessWidget {
  const _GlassPillBadge({
    required this.text,
    this.icon,
  });

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.44),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 12, color: Colors.white),
                const SizedBox(width: 5),
              ],
              Text(
                text,
                style: AppFonts.label(
                  size: 10.5,
                  weight: FontWeight.w600,
                  color: Colors.white,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditorialHeroArt extends StatelessWidget {
  const _EditorialHeroArt({
    required this.colors,
    required this.drop,
  });

  final List<Color> colors;
  final DropItem drop;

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
      child: Stack(
        children: [
          Positioned(
            right: -28,
            top: -28,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: DailyDropColors.electricSkyLight.withValues(alpha: 0.2),
              ),
            ),
          ),
          Positioned(
            left: 16,
            bottom: 46,
            right: 16,
            child: Text(
              drop.domain,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.display(
                size: 20,
                weight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.92),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpringReactionChip extends StatefulWidget {
  const _SpringReactionChip({
    required this.reaction,
    required this.palette,
    required this.onTap,
  });

  final ReactionSummary reaction;
  final AppPalette palette;
  final Future<void> Function() onTap;

  @override
  State<_SpringReactionChip> createState() => _SpringReactionChipState();
}

class _SpringReactionChipState extends State<_SpringReactionChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce;

  @override
  void initState() {
    super.initState();
    _bounce = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
  }

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.reaction.reactedByMe;
    final p = widget.palette;
    return ScaleTransition(
      scale: TweenSequence<double>([
        TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.22), weight: 45),
        TweenSequenceItem(tween: Tween(begin: 1.22, end: 1.0), weight: 55),
      ]).animate(CurvedAnimation(parent: _bounce, curve: Curves.easeOutBack)),
      child: GestureDetector(
        onTap: () {
          MotionCurves.impactLight();
          _bounce.forward(from: 0);
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: MotionCurves.fast,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: active ? p.accentSoft : p.background,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: active ? p.accent : p.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.reaction.emoji, style: const TextStyle(fontSize: 12.5)),
              if (widget.reaction.count > 0) ...[
                const SizedBox(width: 4),
                Text(
                  '${widget.reaction.count}',
                  style: AppFonts.label(
                    size: 11,
                    weight: FontWeight.w700,
                    color: active ? p.accent : p.textPrimary,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
