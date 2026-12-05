import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

class OnboardingTopBar extends StatelessWidget {
  const OnboardingTopBar({
    super.key,
    required this.onSkip,
  });

  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        SizeConfig.relativeWidth(5.8),
        SizeConfig.relativeHeight(1.7),
        SizeConfig.relativeWidth(4.8),
        SizeConfig.relativeHeight(1.0),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              ClipOval(
                child: Image.asset(
                  'assets/images/logo.png',
                  width: SizeConfig.r(28),
                  height: SizeConfig.r(28),
                  fit: BoxFit.cover,
                ),
              ),
              SizeConfig.horizontalSpacer(2.4),
              Text(
                'Daily Drop',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(16),
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
          TextButton(
            onPressed: onSkip,
            child: Text(
              'Skip',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(13),
                fontWeight: FontWeight.w600,
                color: palette.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
