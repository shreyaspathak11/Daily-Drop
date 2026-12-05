import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';
import 'package:daily_drop/domain/entities/saved_drop_entity.dart';

class SavedShelfCard extends StatelessWidget {
  const SavedShelfCard({
    super.key,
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

    return SurfaceCard(
      padding: EdgeInsets.all(SizeConfig.r(14)),
      child: Column(
        children: [
          GestureDetector(
            onTap: onOpen,
            behavior: HitTestBehavior.opaque,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(SizeConfig.r(14)),
                  child: SizedBox(
                    width: SizeConfig.r(76),
                    height: SizeConfig.r(76),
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
                SizeConfig.horizontalSpacer(3.2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${sourceLabel.toUpperCase()} · SAVED ${item.savedRelativeTime.toUpperCase()}',
                        style: AppFonts.label(
                          size: SizeConfig.sp(10),
                          weight: FontWeight.w700,
                          color: palette.accent,
                          letterSpacing: 0.4,
                        ),
                      ),
                      SizeConfig.verticalSpacer(0.5),
                      Text(
                        drop.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.display(
                          size: SizeConfig.sp(14),
                          weight: FontWeight.w700,
                          height: 1.28,
                          color: palette.textPrimary,
                        ),
                      ),
                      if (snippet.isNotEmpty) ...[
                        SizeConfig.verticalSpacer(0.5),
                        Text(
                          snippet,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.body(
                            size: SizeConfig.sp(12),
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
          SizeConfig.verticalSpacer(1.2),
          Divider(height: 1, color: palette.border.withValues(alpha: 0.8)),
          SizeConfig.verticalSpacer(1.0),
          Row(
            children: [
              GestureDetector(
                onTap: onOpen,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: SizeConfig.w(12),
                    vertical: SizeConfig.h(5),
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
                      size: SizeConfig.sp(11),
                      weight: FontWeight.w700,
                      color: palette.isLight
                          ? Colors.white
                          : const Color(0xFF0F172A),
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ),
              SizeConfig.horizontalSpacer(2.1),
              GestureDetector(
                onTap: onListen,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: SizeConfig.w(11),
                    vertical: SizeConfig.h(5),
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
                        size: SizeConfig.r(12),
                        color: palette.textSecondary,
                      ),
                      SizeConfig.horizontalSpacer(1.3),
                      Text(
                        'Listen',
                        style: AppFonts.label(
                          size: SizeConfig.sp(11),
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
                  size: SizeConfig.r(16),
                  color: palette.textSecondary,
                ),
              ),
              IconButton(
                onPressed: onRemove,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  LucideIcons.trash2,
                  size: SizeConfig.r(16),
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
            size: SizeConfig.sp(16),
            weight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
