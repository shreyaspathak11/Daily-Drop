import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({
    super.key,
    required this.isSignedIn,
  });

  final bool isSignedIn;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      children: [
        Center(
          child: Container(
            padding: EdgeInsets.all(SizeConfig.r(3.5)),
            decoration: BoxDecoration(
              gradient: DailyDropColors.brandGradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: DailyDropColors.electricSky.withValues(alpha: 0.30),
                  blurRadius: SizeConfig.r(26),
                  offset: Offset(0, SizeConfig.h(10)),
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/images/logo.png',
                width: SizeConfig.r(72),
                height: SizeConfig.r(72),
                fit: BoxFit.cover,
              ),
            ),
          ),
        )
            .animate()
            .fadeIn(duration: 280.ms)
            .scale(
              begin: const Offset(0.92, 0.92),
              end: const Offset(1, 1),
              curve: MotionCurves.smoothOut,
            ),
        SizeConfig.verticalSpacer(2.5),
        Text(
          isSignedIn ? 'Daily Drop' : 'Join Daily Drop',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: SizeConfig.sp(32),
            fontWeight: FontWeight.w800,
            height: 1.12,
            letterSpacing: -0.8,
            color: palette.textPrimary,
          ),
        ).animate().fadeIn(delay: 60.ms, duration: 260.ms),
        SizeConfig.verticalSpacer(1.2),
        Text(
          isSignedIn
              ? 'Signed in and synced.'
              : 'React, discuss, and share tech drops.',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: SizeConfig.sp(14.5),
            height: 1.45,
            color: palette.textSecondary,
          ),
        ).animate().fadeIn(delay: 90.ms, duration: 260.ms),
      ],
    );
  }
}
