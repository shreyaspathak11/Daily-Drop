import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/voice_dictate_button.dart';

class DropDetailComposerBar extends StatelessWidget {
  const DropDetailComposerBar({
    super.key,
    required this.controller,
    required this.isListening,
    required this.isPosting,
    required this.onListeningChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool isListening;
  final bool isPosting;
  final ValueChanged<bool> onListeningChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = BorderRadius.circular(SizeConfig.r(18));

    return Container(
      padding: EdgeInsets.fromLTRB(
        SizeConfig.w(14),
        SizeConfig.h(10),
        SizeConfig.w(14),
        SizeConfig.h(12),
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          VoiceDictateButton(
            controller: controller,
            compact: true,
            onListeningChanged: onListeningChanged,
          ),
          SizeConfig.horizontalSpacer(2.6),
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 3,
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(13.5),
                color: palette.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: isListening ? 'Listening...' : 'Share your take...',
                hintStyle: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(13.5),
                  color: palette.textMuted,
                ),
                filled: true,
                fillColor: palette.background,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: SizeConfig.w(14),
                  vertical: SizeConfig.h(10),
                ),
                border: OutlineInputBorder(
                  borderRadius: radius,
                  borderSide: BorderSide(color: palette.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: radius,
                  borderSide: BorderSide(color: palette.border),
                ),
              ),
            ),
          ),
          SizeConfig.horizontalSpacer(2.2),
          GestureDetector(
            onTap: onSubmit,
            child: Container(
              width: SizeConfig.r(40),
              height: SizeConfig.r(40),
              decoration: const BoxDecoration(
                gradient: DailyDropColors.brandGradient,
                shape: BoxShape.circle,
              ),
              child: isPosting
                  ? Padding(
                      padding: EdgeInsets.all(SizeConfig.r(11)),
                      child: const CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      LucideIcons.send,
                      size: SizeConfig.r(16),
                      color: Colors.white,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
