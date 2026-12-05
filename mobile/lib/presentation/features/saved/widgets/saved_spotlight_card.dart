import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/saved_drop_entity.dart';

class SavedSpotlightCard extends StatelessWidget {
  const SavedSpotlightCard({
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
    final drop = item.drop;
    final hasImg = drop.ogImageUrl != null && drop.ogImageUrl!.isNotEmpty;
    final snippet = drop.cleanBullets.take(2).join(' ');

    return GestureDetector(
      onTap: onOpen,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(SizeConfig.r(24)),
        child: SizedBox(
          height: SizeConfig.h(230),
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
                padding: EdgeInsets.all(SizeConfig.r(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: SizeConfig.w(10),
                            vertical: SizeConfig.h(5),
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
                              Icon(
                                LucideIcons.sparkles,
                                size: SizeConfig.r(11),
                                color: const Color(0xFFFBBF24),
                              ),
                              SizeConfig.horizontalSpacer(1.3),
                              Text(
                                'LATEST SAVE · ${sourceLabel.toUpperCase()}',
                                style: AppFonts.label(
                                  size: SizeConfig.sp(10),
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
                            width: SizeConfig.r(34),
                            height: SizeConfig.r(34),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.48),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Icon(
                              LucideIcons.bookmark,
                              size: SizeConfig.r(15),
                              color: const Color(0xFFFBBF24),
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
                        size: SizeConfig.sp(17),
                        weight: FontWeight.w700,
                        height: 1.25,
                        color: Colors.white,
                      ),
                    ),
                    if (snippet.isNotEmpty) ...[
                      SizeConfig.verticalSpacer(0.6),
                      Text(
                        snippet,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.body(
                          size: SizeConfig.sp(12),
                          height: 1.4,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                    SizeConfig.verticalSpacer(1.5),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: onOpen,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: SizeConfig.w(13),
                              vertical: SizeConfig.h(7),
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.bookOpen,
                                  size: SizeConfig.r(13),
                                  color: const Color(0xFF0F172A),
                                ),
                                SizeConfig.horizontalSpacer(1.3),
                                Text(
                                  'Open Story',
                                  style: AppFonts.label(
                                    size: SizeConfig.sp(11.5),
                                    weight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                    letterSpacing: 0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizeConfig.horizontalSpacer(2.1),
                        GestureDetector(
                          onTap: onListen,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: SizeConfig.w(12),
                              vertical: SizeConfig.h(7),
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
                                Icon(
                                  LucideIcons.headphones,
                                  size: SizeConfig.r(13),
                                  color: Colors.white,
                                ),
                                SizeConfig.horizontalSpacer(1.3),
                                Text(
                                  'Listen',
                                  style: AppFonts.label(
                                    size: SizeConfig.sp(11.5),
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
                            width: SizeConfig.r(34),
                            height: SizeConfig.r(34),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.28),
                              ),
                            ),
                            child: Icon(
                              LucideIcons.share2,
                              size: SizeConfig.r(15),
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
