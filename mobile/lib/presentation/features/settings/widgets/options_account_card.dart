import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';

class OptionsAccountCard extends StatelessWidget {
  const OptionsAccountCard({
    super.key,
    required this.user,
    required this.onManageTap,
  });

  final User? user;
  final VoidCallback onManageTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final displayName = user != null
        ? ((user!.userMetadata?['full_name'] as String?) ??
            user!.email ??
            'Signed In')
        : 'Guest Mode';

    return SurfaceCard(
      padding: EdgeInsets.all(SizeConfig.r(14)),
      child: Row(
        children: [
          CircleAvatar(
            radius: SizeConfig.r(20),
            backgroundColor: palette.accentSoft,
            child: Icon(
              LucideIcons.user,
              size: SizeConfig.r(18),
              color: palette.accent,
            ),
          ),
          SizeConfig.horizontalSpacer(3.2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(14.5),
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  user != null ? (user!.email ?? '') : 'Not signed in',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(12),
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onManageTap,
            child: Text(
              user != null ? 'Manage' : 'Sign In',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(13.5),
                fontWeight: FontWeight.w700,
                color: palette.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
