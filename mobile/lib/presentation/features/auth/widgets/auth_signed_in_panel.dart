import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';

class AuthSignedInPanel extends StatelessWidget {
  const AuthSignedInPanel({
    super.key,
    required this.user,
    required this.onGoToFeed,
    required this.onSignOut,
  });

  final User user;
  final VoidCallback onGoToFeed;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final displayName = (user.userMetadata?['full_name'] as String?) ??
        (user.userMetadata?['name'] as String?) ??
        'Tech Enthusiast';
    final initial = (user.email ?? 'D').substring(0, 1).toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SurfaceCard(
          borderRadius: SizeConfig.r(22),
          padding: EdgeInsets.all(SizeConfig.r(16)),
          child: Row(
            children: [
              CircleAvatar(
                radius: SizeConfig.r(24),
                backgroundColor: palette.accentSoft,
                child: Text(
                  initial,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(18),
                    fontWeight: FontWeight.w700,
                    color: palette.accent,
                  ),
                ),
              ),
              SizeConfig.horizontalSpacer(3.7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: SizeConfig.sp(16),
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    SizeConfig.verticalSpacer(0.3),
                    Text(
                      user.email ?? '',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: SizeConfig.sp(12.5),
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizeConfig.verticalSpacer(2.2),
        PrimaryButton(
          buttonText: 'Go to Shorts Feed',
          useGradient: true,
          trailingIcon: LucideIcons.arrowRight,
          onPressed: onGoToFeed,
        ),
        SizeConfig.verticalSpacer(1.5),
        TextButton(
          onPressed: onSignOut,
          child: Text(
            'Sign out',
            style: GoogleFonts.plusJakartaSans(
              fontSize: SizeConfig.sp(14),
              fontWeight: FontWeight.w600,
              color: DailyDropColors.coralRose,
            ),
          ),
        ),
      ],
    );
  }
}
