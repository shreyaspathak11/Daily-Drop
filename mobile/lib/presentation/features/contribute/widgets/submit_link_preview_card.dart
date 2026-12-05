import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';

class SubmitLinkPreviewCard extends StatelessWidget {
  const SubmitLinkPreviewCard({
    super.key,
    required this.preview,
  });

  final OgPreviewData preview;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(SizeConfig.r(18)),
        border: Border.all(color: palette.accentBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (preview.image != null)
            CachedNetworkImage(
              imageUrl: preview.image!,
              height: SizeConfig.h(140),
              width: double.infinity,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => const SizedBox.shrink(),
            ),
          Padding(
            padding: EdgeInsets.all(SizeConfig.r(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  preview.siteName.toUpperCase(),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(10),
                    fontWeight: FontWeight.w700,
                    color: palette.accent,
                  ),
                ),
                SizeConfig.verticalSpacer(0.5),
                Text(
                  preview.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(14.5),
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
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
