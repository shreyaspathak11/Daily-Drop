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
        final active = reaction.reactedByMe;
        final negative = reaction.isNegative;
        final activeBg = negative
            ? const Color(0xFFF43F5E).withValues(alpha: 0.14)
            : palette.accentSoft;
        final activeBorder =
            negative ? const Color(0xFFF43F5E) : palette.accentBorder;
        final activeText =
            negative ? const Color(0xFFF43F5E) : palette.accent;

        return Tooltip(
          message: reaction.tooltip,
          child: GestureDetector(
            onTap: () => onToggle(reaction.emoji),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: SizeConfig.w(11),
                vertical: SizeConfig.h(7),
              ),
              decoration: BoxDecoration(
                color: active ? activeBg : palette.surface,
                borderRadius: BorderRadius.circular(SizeConfig.r(999)),
                border: Border.all(
                  color: active ? activeBorder : palette.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    reaction.emoji,
                    style: TextStyle(fontSize: SizeConfig.sp(14)),
                  ),
                  SizeConfig.horizontalSpacer(1.2),
                  Text(
                    reaction.label,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(11.5),
                      fontWeight: FontWeight.w600,
                      color: active ? activeText : palette.textSecondary,
                    ),
                  ),
                  if (reaction.showPublicCount && reaction.count > 0) ...[
                    SizeConfig.horizontalSpacer(1.2),
                    Text(
                      '${reaction.count}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: SizeConfig.sp(11),
                        fontWeight: FontWeight.w700,
                        color: active ? activeText : palette.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
