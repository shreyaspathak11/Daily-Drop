import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';
import 'package:daily_drop/core/widgets/button/secondary_button.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';

class DropDetailArticleHeader extends StatelessWidget {
  const DropDetailArticleHeader({
    super.key,
    required this.drop,
    required this.onListen,
    required this.onReadOriginal,
  });

  final DropItem drop;
  final VoidCallback onListen;
  final VoidCallback onReadOriginal;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: SizeConfig.w(9),
                vertical: SizeConfig.h(4),
              ),
              decoration: BoxDecoration(
                color: palette.accentSoft,
                borderRadius: BorderRadius.circular(SizeConfig.r(999)),
                border: Border.all(color: palette.accentBorder),
              ),
              child: Text(
                drop.sourceLabel,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(10),
                  fontWeight: FontWeight.w700,
                  color: palette.accent,
                ),
              ),
            ),
            SizeConfig.horizontalSpacer(2.2),
            Expanded(
              child: Text(
                '${drop.domain} · ${drop.relativeTime}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(12),
                  color: palette.textMuted,
                ),
              ),
            ),
          ],
        ),
        SizeConfig.verticalSpacer(1.5),
        Hero(
          tag: 'drop-title-${drop.id}',
          child: Material(
            color: Colors.transparent,
            child: Text(
              drop.title,
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(22),
                fontWeight: FontWeight.w700,
                height: 1.22,
                letterSpacing: -0.4,
                color: palette.textPrimary,
              ),
            ),
          ),
        ),
        SizeConfig.verticalSpacer(2.0),
        if (drop.cleanBullets.isNotEmpty) ...[
          SurfaceCard(
            padding: EdgeInsets.all(SizeConfig.w(16)),
            child: Text(
              drop.cleanBullets.join(' '),
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(14),
                height: 1.62,
                color: palette.textSecondary,
              ),
            ),
          ),
          SizeConfig.verticalSpacer(1.8),
        ],
        Row(
          children: [
            Expanded(
              child: SecondaryButton(
                buttonText: 'Listen',
                icon: LucideIcons.headphones,
                borderRadius: SizeConfig.r(14),
                onPressed: onListen,
              ),
            ),
            SizeConfig.horizontalSpacer(2.6),
            Expanded(
              child: PrimaryButton(
                buttonText: 'Read Full',
                icon: LucideIcons.externalLink,
                backgroundColor: palette.accent,
                borderRadius: SizeConfig.r(14),
                onPressed: onReadOriginal,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
