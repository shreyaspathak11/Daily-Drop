import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

class OptionsChoiceChip extends StatelessWidget {
  const OptionsChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionCurves.fast,
          padding: EdgeInsets.symmetric(vertical: SizeConfig.relativeHeight(1.3)),
          decoration: BoxDecoration(
            color: selected
                ? (palette.isLight
                    ? const Color(0xFF0F172A)
                    : DailyDropColors.electricSky)
                : palette.background,
            borderRadius: BorderRadius.circular(SizeConfig.r(13)),
            border: Border.all(
              color: selected ? Colors.transparent : palette.border,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: SizeConfig.r(13),
                  color: selected ? Colors.white : palette.textSecondary,
                ),
                SizeConfig.horizontalSpacer(1.3),
              ],
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(12),
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? Colors.white : palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
