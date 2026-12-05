import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';

class DropDetailReactionsStrip extends StatelessWidget {
  const DropDetailReactionsStrip({
    super.key,
    required this.reactions,
    required this.onToggle,
  });

  final List<ReactionSummary> reactions;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Wrap(
      spacing: SizeConfig.w(8),
      runSpacing: SizeConfig.h(8),
      children: reactions.map((reaction) {
        return GestureDetector(
          onTap: () => onToggle(reaction.emoji),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: SizeConfig.w(12),
              vertical: SizeConfig.h(7),
            ),
            decoration: BoxDecoration(
              color: reaction.reactedByMe ? palette.accentSoft : palette.surface,
              borderRadius: BorderRadius.circular(SizeConfig.r(999)),
              border: Border.all(
                color: reaction.reactedByMe
                    ? palette.accentBorder
                    : palette.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  reaction.emoji,
                  style: TextStyle(fontSize: SizeConfig.sp(15)),
                ),
                if (reaction.count > 0) ...[
                  SizeConfig.horizontalSpacer(1.4),
                  Text(
                    '${reaction.count}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(11.5),
                      fontWeight: FontWeight.w700,
                      color: reaction.reactedByMe
                          ? palette.accent
                          : palette.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
