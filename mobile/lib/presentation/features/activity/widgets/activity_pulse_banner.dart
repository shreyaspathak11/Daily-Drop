import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';

class ActivityPulseBanner extends StatelessWidget {
  const ActivityPulseBanner({
    super.key,
    required this.activeToday,
    required this.memberCount,
  });

  final int activeToday;
  final int memberCount;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        SizeConfig.relativeWidth(4.8),
        SizeConfig.relativeHeight(0.3),
        SizeConfig.relativeWidth(4.8),
        SizeConfig.relativeHeight(1.5),
      ),
      child: SurfaceCard(
        borderRadius: SizeConfig.r(18),
        padding: EdgeInsets.symmetric(
          horizontal: SizeConfig.relativeWidth(4.2),
          vertical: SizeConfig.relativeHeight(1.6),
        ),
        child: Row(
          children: [
            Container(
              width: SizeConfig.r(9),
              height: SizeConfig.r(9),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: DailyDropColors.signalGreen,
              ),
            ),
            SizeConfig.horizontalSpacer(2.6),
            Expanded(
              child: Text(
                '$activeToday active in the last 24h · $memberCount community members',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(12.5),
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
