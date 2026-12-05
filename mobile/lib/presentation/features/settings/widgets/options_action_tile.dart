import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

class OptionsActionTile extends StatelessWidget {
  const OptionsActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const destructiveColor = DailyDropColors.coralRose;

    return ListTile(
      onTap: onTap,
      leading: Icon(
        icon,
        size: SizeConfig.r(18),
        color: isDestructive ? destructiveColor : palette.textSecondary,
      ),
      title: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          fontSize: SizeConfig.sp(14),
          fontWeight: FontWeight.w600,
          color: isDestructive ? destructiveColor : palette.textPrimary,
        ),
      ),
      trailing: Icon(
        LucideIcons.chevronRight,
        size: SizeConfig.r(16),
        color: isDestructive ? destructiveColor : palette.textMuted,
      ),
    );
  }
}
