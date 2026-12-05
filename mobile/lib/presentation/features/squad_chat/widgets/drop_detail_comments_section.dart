import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';

class DropDetailCommentsSection extends StatelessWidget {
  const DropDetailCommentsSection({
    super.key,
    required this.comments,
  });

  final List<CommentItem> comments;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              LucideIcons.messageSquare,
              size: SizeConfig.r(16),
              color: palette.accent,
            ),
            SizeConfig.horizontalSpacer(2.2),
            Text(
              'Squad Chat (${comments.length})',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(16),
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
          ],
        ),
        SizeConfig.verticalSpacer(1.5),
        if (comments.isEmpty)
          SurfaceCard(
            padding: EdgeInsets.all(SizeConfig.w(18)),
            borderRadius: SizeConfig.r(18),
            child: Text(
              'No comments yet.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(13),
                color: palette.textMuted,
              ),
            ),
          )
        else
          for (final comment in comments)
            Padding(
              padding: EdgeInsets.only(bottom: SizeConfig.h(10)),
              child: SurfaceCard(
                padding: EdgeInsets.all(SizeConfig.w(14)),
                borderRadius: SizeConfig.r(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          comment.author.displayName,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(13),
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          comment.relativeTime,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(10.5),
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                    SizeConfig.verticalSpacer(0.8),
                    Text(
                      comment.content,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: SizeConfig.sp(13.5),
                        height: 1.45,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
