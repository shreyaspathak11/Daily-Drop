import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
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
        TextSizeOption.medium => 21.0,
        TextSizeOption.large => 23.5,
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
        'anthropic' => const [Color(0xFF1E1B4B), Color(0xFF0F172A)],
        'reddit' => const [Color(0xFF431407), Color(0xFF0F172A)],
        'github' => const [Color(0xFF1E1B4B), Color(0xFF0B1120)],
        'hackernews' => const [Color(0xFF0C4A6E), Color(0xFF0B1120)],
        'arxiv' => const [Color(0xFF064E3B), Color(0xFF0B1120)],
        _ => const [Color(0xFF0F172A), Color(0xFF1E3A8A)],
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
            ? 110.0
            : (MediaQuery.sizeOf(context).height * 0.30).clamp(185.0, 250.0);

    final visibleReactions = drop.reactions
        .where((r) =>
            r.count > 0 ||
            r.emoji == '🔥' ||
            r.emoji == '🚀' ||
            r.emoji == '🤯')
        .take(3)
        .toList();

    return ColoredBox(
      color: palette.background,
      child: Column(
        children: [
          // 1. FULL-BLEED PARALLAX HERO MEDIA
          SizedBox(
            height: heroHeight,
            width: double.infinity,
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Transform.translate(
                    offset: Offset(0, widget.parallaxOffset * 36),
                    child: Transform.scale(
                      scale: 1.0 + widget.parallaxOffset.abs() * 0.06,
                      child: showImage
                          ? _HeroImageBackdrop(
                              imageUrl: drop.ogImageUrl!,
                              palette: palette,
                              fallbackColors: _heroGradientColors(drop.source),
                              drop: drop,
                            )
                          : _EditorialHeroArt(
                              colors: _heroGradientColors(drop.source),
                              drop: drop,
                            ),
                    ),
                  ),
                  // Bottom seamless gradient fade into reading surface
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 60,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            palette.background.withValues(alpha: 0),
                            palette.background,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 2. AIRY FUTURISTIC EDITORIAL BODY
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Source pill + quick audio/bookmark/share tools
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accentSoft,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: palette.accentBorder),
                          ),
                          child: Text(
                            '${drop.sourceLabel} · ${drop.relativeTime}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.jetBrainsMono(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: palette.accent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _QuickIconButton(
                            icon: LucideIcons.volume2,
                            color: palette.accent,
                            palette: palette,
                            onTap: () {
                              MotionCurves.tapTick();
                              widget.onOpenAudio();
                            },
                          ),
                          const SizedBox(width: 6),
                          _QuickIconButton(
                            icon: LucideIcons.bookmark,
                            color: _bookmarked
                                ? const Color(0xFFF59E0B)
                                : palette.textSecondary,
                            palette: palette,
                            onTap: () {
                              MotionCurves.impactLight();
                              setState(() => _bookmarked = !_bookmarked);
                            },
                          ),
                          const SizedBox(width: 6),
                          _QuickIconButton(
                            icon: LucideIcons.share2,
                            color: palette.textSecondary,
                            palette: palette,
                            onTap: _shareStory,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Bold Space Grotesk Headline (Hero-linked into Squad Chat)
                  Hero(
                    tag: 'drop-title-${drop.id}',
                    child: Material(
                      color: Colors.transparent,
                      child: Text(
                        drop.title,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: _headlineSize,
                          fontWeight: FontWeight.w700,
                          height: 1.24,
                          letterSpacing: -0.4,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 3 Plain-English Summary Points (no robotic labels)
                  ...drop.cleanBullets.take(3).map(
                        (bullet) => Padding(
                          padding: const EdgeInsets.only(bottom: 11),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                margin: const EdgeInsets.only(top: 7),
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: palette.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Text(
                                  bullet,
                                  style: GoogleFonts.inter(
                                    fontSize: _bodySize,
                                    height: 1.5,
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
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: DailyDropColors.neuralIndigo
                            .withValues(alpha: palette.isLight ? 0.08 : 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: const Border(
                          left: BorderSide(
                            color: DailyDropColors.neuralIndigo,
                            width: 3,
                          ),
                        ),
                      ),
                      child: Text(
                        '"${drop.squadNote!}"',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 10),

                  // Micro-tags
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: drop.tags
                        .take(3)
                        .map(
                          (tag) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: palette.elevated,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: palette.border),
                            ),
                            child: Text(
                              '#$tag',
                              style: GoogleFonts.jetBrainsMono(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: palette.textMuted,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
          ),

          // 3. FLOATING ACTION STRIP (Reactions + Transcript + Chat)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: palette.background,
              border: Border(
                top: BorderSide(color: palette.border.withValues(alpha: 0.7)),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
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
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        MotionCurves.tapTick();
                        widget.onOpenTranscript();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: palette.accentSoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: palette.accentBorder),
                        ),
                        child: Text(
                          'Transcript',
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: palette.accent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () {
                        MotionCurves.tapTick();
                        widget.onOpenChat();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.messageSquare,
                              size: 13,
                              color: palette.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Chat · ${drop.commentCount}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: palette.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 4. COMPACT SOURCE LINK BAR
          InkWell(
            onTap: _openSourceUrl,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(top: BorderSide(color: palette.border)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          'Read full story',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '· ${drop.domain}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.jetBrainsMono(
                              fontSize: 11,
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    LucideIcons.externalLink,
                    size: 14,
                    color: palette.accent,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroImageBackdrop extends StatelessWidget {
  const _HeroImageBackdrop({
    required this.imageUrl,
    required this.palette,
    required this.fallbackColors,
    required this.drop,
  });

  final String imageUrl;
  final AppPalette palette;
  final List<Color> fallbackColors;
  final DropItem drop;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Blurred ambient fill
        CachedNetworkImage(
          imageUrl: imageUrl,
          fit: BoxFit.cover,
          placeholder: (_, __) => Shimmer.fromColors(
            baseColor: palette.elevated,
            highlightColor: palette.surface,
            child: const ColoredBox(color: Colors.white),
          ),
          errorWidget: (_, __, ___) =>
              _EditorialHeroArt(colors: fallbackColors, drop: drop),
        ),
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: ColoredBox(
            color: const Color(0xFF060A13).withValues(alpha: 0.45),
          ),
        ),
        // Crisp uncropped hero photo
        CachedNetworkImage(
          imageUrl: imageUrl,
          fit: BoxFit.contain,
          errorWidget: (_, __, ___) =>
              _EditorialHeroArt(colors: fallbackColors, drop: drop),
        ),
      ],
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
            right: -30,
            top: -30,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: DailyDropColors.electricSkyLight.withValues(alpha: 0.16),
              ),
            ),
          ),
          Positioned(
            left: 22,
            bottom: 42,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF060A13).withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    drop.sourceLabel,
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: const Color(0xFF7DD3FC),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    drop.domain.toUpperCase(),
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'LIVE SIGNAL · VERIFIED',
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                      color: const Color(0xFF34D399),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickIconButton extends StatelessWidget {
  const _QuickIconButton({
    required this.icon,
    required this.color,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: palette.surface,
          shape: BoxShape.circle,
          border: Border.all(color: palette.border),
        ),
        child: Icon(icon, size: 14, color: color),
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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: active ? p.accentSoft : p.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: active ? p.accent : p.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.reaction.emoji, style: const TextStyle(fontSize: 12)),
              const SizedBox(width: 4),
              Text(
                '${widget.reaction.count}',
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: active ? p.accent : p.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

