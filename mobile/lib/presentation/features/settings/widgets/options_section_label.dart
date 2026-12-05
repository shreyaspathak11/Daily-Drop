import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';

class OptionsSectionLabel extends StatelessWidget {
  const OptionsSectionLabel({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: palette.textMuted,
        ),
      ),
    );
  }
}
