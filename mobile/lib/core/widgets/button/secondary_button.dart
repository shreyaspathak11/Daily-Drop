import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.buttonText,
    required this.onPressed,
    this.icon,
    this.buttonWidth = double.infinity,
    this.borderRadius,
  });

  final String buttonText;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double buttonWidth;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = borderRadius ?? SizeConfig.r(16);

    return SizedBox(
      width: buttonWidth,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textPrimary,
          side: BorderSide(color: palette.border),
          backgroundColor: palette.surface,
          padding: EdgeInsets.symmetric(
            horizontal: SizeConfig.relativeWidth(5.5),
            vertical: SizeConfig.relativeHeight(1.8),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: SizeConfig.r(16),
                color: palette.textSecondary,
              ),
              SizeConfig.horizontalSpacer(2.2),
            ],
            Text(
              buttonText,
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(14),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
