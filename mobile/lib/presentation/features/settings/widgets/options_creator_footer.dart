import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

class OptionsCreatorFooter extends StatelessWidget {
  const OptionsCreatorFooter({
    super.key,
    required this.onCreatorTap,
  });

  final VoidCallback onCreatorTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Center(
      child: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: GoogleFonts.plusJakartaSans(
            fontSize: SizeConfig.sp(12.5),
            color: palette.textMuted,
          ),
          children: [
            const TextSpan(text: 'Made with ❤️ by '),
            TextSpan(
              text: 'Shreyas Pathak',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(12.5),
                fontWeight: FontWeight.w700,
                color: palette.accent,
                decoration: TextDecoration.underline,
              ),
              recognizer: TapGestureRecognizer()..onTap = onCreatorTap,
            ),
            const TextSpan(text: ' for tech enthusiasts'),
          ],
        ),
      ),
    );
  }
}
