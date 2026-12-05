import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.buttonText,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.isLoading = false,
    this.useGradient = false,
    this.buttonWidth = double.infinity,
    this.backgroundColor,
    this.foregroundColor,
    this.borderRadius,
  });

  final String buttonText;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool isLoading;
  final bool useGradient;
  final double buttonWidth;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bg = backgroundColor ??
        (palette.isLight
            ? const Color(0xFF0F172A)
            : DailyDropColors.electricSky);
    final fg = foregroundColor ?? Colors.white;
    final radius = borderRadius ?? SizeConfig.r(useGradient ? 999 : 16);

    final content = isLoading
        ? SizedBox(
            width: SizeConfig.r(20),
            height: SizeConfig.r(20),
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: fg,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: SizeConfig.r(17), color: fg),
                SizeConfig.horizontalSpacer(2.2),
              ],
              Text(
                buttonText,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(15),
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
              if (trailingIcon != null) ...[
                SizeConfig.horizontalSpacer(2.0),
                Icon(trailingIcon, size: SizeConfig.r(16), color: fg),
              ],
            ],
          );

    if (useGradient) {
      return SizedBox(
        width: buttonWidth,
        height: SizeConfig.h(54),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: DailyDropColors.brandGradient,
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: DailyDropColors.neuralIndigo.withValues(alpha: 0.28),
                blurRadius: SizeConfig.r(18),
                offset: Offset(0, SizeConfig.h(6)),
              ),
            ],
          ),
          child: ElevatedButton(
            onPressed: isLoading ? null : onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              disabledBackgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius),
              ),
            ),
            child: content,
          ),
        ),
      );
    }

    return SizedBox(
      width: buttonWidth,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: bg.withValues(alpha: 0.55),
          disabledForegroundColor: fg.withValues(alpha: 0.8),
          padding: EdgeInsets.symmetric(
            horizontal: SizeConfig.relativeWidth(5.5),
            vertical: SizeConfig.relativeHeight(1.9),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
        child: content,
      ),
    );
  }
}
