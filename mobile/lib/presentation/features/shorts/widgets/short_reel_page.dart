import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/share_copy.dart';
import 'package:daily_drop/core/widgets/button/reaction_chip_button.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/domain/entities/preferences_entity.dart';

class ShortReelPage extends StatefulWidget {
  const ShortReelPage({
    super.key,
    required this.drop,
    required this.preferences,
    required this.pageListenable,
    required this.pageIndex,
    required this.isBookmarked,
    required this.onToggleBookmark,
    required this.onToggleReaction,
    required this.onOpenAudio,
    required this.onOpenTranscript,
    required this.onOpenChat,
  });

  final DropItem drop;
  final UserPreferences preferences;
  final ValueListenable<double> pageListenable;
  final int pageIndex;
  final bool isBookmarked;
  final VoidCallback onToggleBookmark;
  final Future<void> Function(String emoji) onToggleReaction;
  final VoidCallback onOpenAudio;
  final VoidCallback onOpenTranscript;
  final VoidCallback onOpenChat;

  @override
  State<ShortReelPage> createState() => _ShortReelPageState();
}

class _ShortReelPageState extends State<ShortReelPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _tapBurstController;
  bool _burstIsDislike = false;
  int _tapCount = 0;
  DateTime? _lastTapTime;
  Offset? _lastTapPos;
  Timer? _tapCommitTimer;

  @override
  void initState() {
    super.initState();
    _tapBurstController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
  }

  @override
  void dispose() {
    _tapCommitTimer?.cancel();
    _tapBurstController.dispose();
    super.dispose();
  }

  void _triggerTapReaction({required bool isDislike}) {
    if (isDislike) {
      MotionCurves.tapTick();
    } else {
      MotionCurves.impactLight();
    }
    setState(() => _burstIsDislike = isDislike);
    _tapBurstController.forward(from: 0);

    final emoji = isDislike ? '👎' : '👍';
    final alreadySet = widget.drop.reactions.any(
      (r) => r.emoji == emoji && r.reactedByMe,
    );
    if (!alreadySet) {
      widget.onToggleReaction(emoji);
    }
  }

  void _handleCardTapUp(TapUpDetails details) {
    final now = DateTime.now();
    final pos = details.globalPosition;
    final withinWindow = _lastTapTime != null &&
        _lastTapPos != null &&
        now.difference(_lastTapTime!).inMilliseconds < 320 &&
        (pos - _lastTapPos!).distance < 42;

    _tapCount = withinWindow ? _tapCount + 1 : 1;
    _lastTapTime = now;
    _lastTapPos = pos;

    _tapCommitTimer?.cancel();
    _tapCommitTimer = null;

    if (_tapCount >= 3) {
      _tapCount = 0;
      _lastTapTime = null;
      _lastTapPos = null;
      _triggerTapReaction(isDislike: true);
      return;
    }

    if (_tapCount == 2) {
      _tapCommitTimer = Timer(const Duration(milliseconds: 240), () {
        if (!mounted) return;
        _tapCount = 0;
        _lastTapTime = null;
        _lastTapPos = null;
        _triggerTapReaction(isDislike: false);
      });
    }
  }

  double get _headlineSize => switch (widget.preferences.textSize) {
        TextSizeOption.small => 19.5,
        TextSizeOption.medium => 21.0,
        TextSizeOption.large => 22.0,
      };

  double get _bodySize => switch (widget.preferences.textSize) {
        TextSizeOption.small => 14.5,
        TextSizeOption.medium => 15.5,
        TextSizeOption.large => 16.5,
      };

  double get _bodyLineHeight => switch (widget.preferences.textSize) {
        TextSizeOption.small => 1.54,
        TextSizeOption.medium => 1.52,
        TextSizeOption.large => 1.44,
      };

  double get _bulletBottomGap => switch (widget.preferences.textSize) {
        TextSizeOption.small => 12.0,
        TextSizeOption.medium => 11.0,
        TextSizeOption.large => 8.0,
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
    final appStoryUrl = '${EnvConfig.webAppUrl}/drop/${widget.drop.id}';
    await Share.share(
      ShareCopy.post(title: widget.drop.title, url: appStoryUrl),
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
    final primaryImageUrl = (drop.ogImageUrl != null && drop.ogImageUrl!.isNotEmpty)
        ? drop.ogImageUrl!
        : '${EnvConfig.webAppUrl}/api/drops/${drop.id}/cover';
    final fallbackCoverUrl = '${EnvConfig.webAppUrl}/api/drops/${drop.id}/cover';
    final showImage =
        widget.preferences.imageQuality != ImageQualityOption.textOnly;

    final topInset = MediaQuery.paddingOf(context).top;
    final heroHeight =
        widget.preferences.imageQuality == ImageQualityOption.textOnly
            ? topInset + 104.0
            : topInset +
                (MediaQuery.sizeOf(context).height * 0.36).clamp(210.0, 285.0);

    final visibleReactions = drop.reactions
        .where((r) => r.emoji == '👍' || r.emoji == '👎')
        .toList();

    final heroMedia = showImage
        ? CachedNetworkImage(
            imageUrl: primaryImageUrl,
            fit: BoxFit.cover,
            fadeInDuration: const Duration(milliseconds: 160),
            placeholder: (_, __) => Shimmer.fromColors(
              baseColor: palette.elevated,
              highlightColor: palette.surface,
              child: const ColoredBox(color: Colors.white),
            ),
            errorWidget: (_, __, ___) => primaryImageUrl != fallbackCoverUrl
                ? CachedNetworkImage(
                    imageUrl: fallbackCoverUrl,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => _EditorialHeroArt(
                      colors: _heroGradientColors(drop.source),
                      drop: drop,
                    ),
                  )
                : _EditorialHeroArt(
                    colors: _heroGradientColors(drop.source),
                    drop: drop,
                  ),
          )
        : _EditorialHeroArt(
            colors: _heroGradientColors(drop.source),
            drop: drop,
          );

    return ColoredBox(
      color: palette.background,
      child: Column(
        children: [
          // 1 & 2. MULTI-TAP AREA: Double-Tap = Like (👍), Triple-Tap = Dislike (👎)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTapUp: _handleCardTapUp,
              child: Column(
                children: [
                  // 1. FULL-BLEED EDGE-TO-EDGE PARALLAX HERO MEDIA (isolated GPU Transform, zero card rebuilds)
                  SizedBox(
                    height: heroHeight,
                    width: double.infinity,
                    child: ClipRect(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          RepaintBoundary(
                            child: ValueListenableBuilder<double>(
                              valueListenable: widget.pageListenable,
                              child: heroMedia,
                              builder: (context, currentPage, child) {
                                final delta = (widget.pageIndex - currentPage)
                                    .clamp(-1.0, 1.0);
                                return Transform.translate(
                                  offset: Offset(0, delta * 26),
                                  child: Transform.scale(
                                    scale: 1.04 + delta.abs() * 0.04,
                                    child: child,
                                  ),
                                );
                              },
                            ),
                          ),

                          // Smooth top & bottom vignette for Instagram-style transparent nav legibility
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: const [0.0, 0.36, 0.62, 1.0],
                                colors: [
                                  Colors.black.withValues(alpha: 0.56),
                                  Colors.black.withValues(alpha: 0.14),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.62),
                                ],
                              ),
                            ),
                          ),

                          // Double-Tap Like (👍) / Triple-Tap Dislike (👎) Pop Burst
                          IgnorePointer(
                            child: AnimatedBuilder(
                              animation: _tapBurstController,
                              builder: (context, _) {
                                final t = _tapBurstController.value;
                                if (t <= 0 || t >= 1) {
                                  return const SizedBox.shrink();
                                }
                                final double scale;
                                if (t < 0.28) {
                                  scale = 0.32 +
                                      0.94 *
                                          Curves.easeOutBack
                                              .transform(t / 0.28);
                                } else if (t < 0.68) {
                                  scale = 1.05;
                                } else {
                                  scale = 1.05 + 0.28 * ((t - 0.68) / 0.32);
                                }
                                final opacity = t < 0.15
                                    ? (t / 0.15)
                                    : t > 0.68
                                        ? (1.0 - (t - 0.68) / 0.32)
                                        : 1.0;
                                final rot = _burstIsDislike
                                    ? math.sin(t * math.pi * 4.0) *
                                        0.16 *
                                        (1.0 - t)
                                    : (t < 0.35
                                        ? -0.22 * math.sin(t / 0.35 * math.pi)
                                        : 0.0);
                                final ringScale = 0.55 +
                                    1.15 * Curves.easeOutCubic.transform(t);
                                final ringOpacity =
                                    (1.0 - t).clamp(0.0, 1.0) * 0.85;
                                final ringColor = _burstIsDislike
                                    ? const Color(0xFFFB7185)
                                    : const Color(0xFF38BDF8);

                                return Center(
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Opacity(
                                        opacity: ringOpacity,
                                        child: Transform.scale(
                                          scale: ringScale,
                                          child: Container(
                                            width: 86,
                                            height: 86,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: ringColor,
                                                width: 3,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Opacity(
                                        opacity: opacity.clamp(0.0, 1.0),
                                        child: Transform.translate(
                                          offset: Offset(
                                            _burstIsDislike
                                                ? math.sin(t * math.pi * 4.0) *
                                                    7.0 *
                                                    (1.0 - t)
                                                : 0,
                                            t > 0.68
                                                ? (_burstIsDislike ? 14 : -18) *
                                                    ((t - 0.68) / 0.32)
                                                : 0,
                                          ),
                                          child: Transform.rotate(
                                            angle: rot,
                                            child: Transform.scale(
                                              scale: scale,
                                              child: Text(
                                                _burstIsDislike ? '👎' : '👍',
                                                style: TextStyle(
                                                  fontSize: 66,
                                                  shadows: [
                                                    Shadow(
                                                      color: ringColor
                                                          .withValues(
                                                              alpha: 0.68),
                                                      blurRadius: 24,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),

                          // Clean bottom hero bar: Source pill on left, glass actions on right
                          Positioned(
                            left: 16,
                            bottom: 12,
                            right: 16,
                            child: Row(
                              children: [
                                _GlassPillBadge(
                                  text:
                                      '${drop.sourceLabel} · ${drop.relativeTime}',
                                ),
                                const Spacer(),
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
                                  iconColor: widget.isBookmarked
                                      ? const Color(0xFFFBBF24)
                                      : Colors.white,
                                  onTap: () {
                                    MotionCurves.impactLight();
                                    widget.onToggleBookmark();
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
                        ],
                      ),
                    ),
                  ),

                  // 2. CRISP FULL-PAGE EDITORIAL READING BODY + RIGHT-SIDE VERTICAL LIKE/DISLIKE RAIL
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 14, 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Hero-linked Plus Jakarta Sans Headline (always full, never truncated)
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

                                // 3 crisp top-aligned bullet points with natural editorial spacing
                                if (drop.cleanBullets.isNotEmpty)
                                  Flexible(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: drop.cleanBullets
                                          .take(3)
                                          .map((point) {
                                        return Flexible(
                                          fit: FlexFit.loose,
                                          child: Padding(
                                            padding: EdgeInsets.only(
                                              bottom: _bulletBottomGap,
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Container(
                                                  width: 6,
                                                  height: 6,
                                                  margin: const EdgeInsets.only(
                                                    top: 8,
                                                    right: 11,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: palette.accent,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                                Expanded(
                                                  child: Text(
                                                    point,
                                                    maxLines: 5,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AppFonts.body(
                                                      size: _bodySize,
                                                      height: _bodyLineHeight,
                                                      color:
                                                          palette.textSecondary,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                const SizedBox(height: 4),

                                if (drop.squadNote != null &&
                                    drop.squadNote!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.surface,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: palette.border),
                                    ),
                                    child: Text(
                                      '"${drop.squadNote!}"',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppFonts.body(
                                        size: 12,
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
                                    runSpacing: 5,
                                    children: drop.tags.take(3).map((tag) {
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: palette.surface,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          border: Border.all(
                                            color: palette.border,
                                          ),
                                        ),
                                        child: Text(
                                          '#${tag.toLowerCase()}',
                                          style: AppFonts.label(
                                            size: 10,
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
                          const SizedBox(width: 10),
                          // Vertical Like / Dislike stack anchored cleanly on the right above Read Story
                          Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: List.generate(visibleReactions.length, (i) {
                              final r = visibleReactions[i];
                              return Padding(
                                padding: EdgeInsets.only(
                                  bottom: i < visibleReactions.length - 1 ? 8 : 4,
                                ),
                                child: ReactionChipButton(
                                  reaction: r,
                                  verticalStyle: true,
                                  onTap: () => widget.onToggleReaction(r.emoji),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. BOTTOM ACTION BAR (Tactile Add Comment Button + Read Story CTA)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: palette.border.withValues(alpha: 0.7)),
              ),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () {
                    MotionCurves.tapTick();
                    widget.onOpenChat();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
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
                          size: 14.5,
                          color: palette.textPrimary,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          drop.commentCount > 0
                              ? '${drop.commentCount} ${drop.commentCount == 1 ? 'Comment' : 'Comments'}'
                              : 'Add comment',
                          style: AppFonts.label(
                            size: 12,
                            weight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _openSourceUrl,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 8,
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
                          'Read Story',
                          style: AppFonts.label(
                            size: 12,
                            weight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.1,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          LucideIcons.arrowUpRight,
                          size: 14,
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
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.58),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: Icon(icon, size: 15, color: iconColor),
      ),
    );
  }
}

class _GlassPillBadge extends StatelessWidget {
  const _GlassPillBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Text(
        text,
        style: AppFonts.label(
          size: 10.5,
          weight: FontWeight.w600,
          color: Colors.white,
          letterSpacing: 0.3,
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
