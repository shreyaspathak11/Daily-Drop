import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';

class OptionsNotificationsCard extends StatelessWidget {
  const OptionsNotificationsCard({
    super.key,
    required this.enabled,
    required this.onChanged,
  });

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SurfaceCard(
      padding: EdgeInsets.symmetric(
        horizontal: SizeConfig.relativeWidth(3.7),
        vertical: SizeConfig.relativeHeight(0.5),
      ),
      child: SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        value: enabled,
        activeTrackColor: palette.accent,
        onChanged: (value) {
          MotionCurves.tapTick();
          onChanged(value);
        },
        secondary: Icon(
          LucideIcons.bell,
          size: SizeConfig.r(18),
          color: palette.textSecondary,
        ),
        title: Text(
          'New Story Alerts',
          style: GoogleFonts.plusJakartaSans(
            fontSize: SizeConfig.sp(14),
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
          ),
        ),
      ),
    );
  }
}
