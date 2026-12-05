import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';

class ActivityEventCard extends StatelessWidget {
  const ActivityEventCard({
    super.key,
    required this.item,
    required this.onTap,
  });

  final ActivityItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GestureDetector(
      onTap: onTap,
      child: SurfaceCard(
        borderRadius: SizeConfig.r(18),
        padding: EdgeInsets.all(SizeConfig.r(14)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: SizeConfig.r(28),
              height: SizeConfig.r(28),
              child: Center(
                child: item.type == 'reaction'
                    ? Text(
                        item.emoji ?? '🔥',
                        style: TextStyle(fontSize: SizeConfig.sp(17)),
                      )
                    : Icon(
                        LucideIcons.messageSquare,
                        size: SizeConfig.r(17),
                        color: palette.textSecondary,
                      ),
              ),
            ),
            SizeConfig.horizontalSpacer(3.2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.actorName,
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: SizeConfig.sp(13.5),
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        item.relativeTime,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(10.5),
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                  SizeConfig.verticalSpacer(0.5),
                  Text(
                    item.detail,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(13),
                      height: 1.4,
                      color: palette.textSecondary,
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
