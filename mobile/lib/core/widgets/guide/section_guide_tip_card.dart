import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/data/providers/app_providers.dart';

const String navGuideSeenKey = 'dd_nav_guide_seen_v1';
const String _sectionTipPrefix = 'dd_guide_dismissed_v1_';
const List<String> _allSectionTipKeys = ['saved', 'submit', 'activity'];

Future<void> resetAllSectionGuides(SharedPreferences prefs) async {
  await prefs.remove(navGuideSeenKey);
  for (final key in _allSectionTipKeys) {
    await prefs.remove('$_sectionTipPrefix$key');
  }
}

class SectionGuideTipCard extends ConsumerStatefulWidget {
  const SectionGuideTipCard({
    super.key,
    required this.sectionKey,
    required this.title,
    required this.tips,
  });

  final String sectionKey;
  final String title;
  final List<String> tips;

  @override
  ConsumerState<SectionGuideTipCard> createState() =>
      _SectionGuideTipCardState();
}

class _SectionGuideTipCardState extends ConsumerState<SectionGuideTipCard> {
  late bool _dismissed;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(sharedPrefsProvider);
    _dismissed = prefs.getBool('$_sectionTipPrefix${widget.sectionKey}') ?? false;
  }

  Future<void> _dismiss() async {
    MotionCurves.tapTick();
    setState(() => _dismissed = true);
    await ref
        .read(sharedPrefsProvider)
        .setBool('$_sectionTipPrefix${widget.sectionKey}', true);
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();

    final palette = context.palette;

    return Container(
      padding: EdgeInsets.all(SizeConfig.r(13)),
      decoration: BoxDecoration(
        color: palette.accentSoft,
        borderRadius: BorderRadius.circular(SizeConfig.r(18)),
        border: Border.all(color: palette.accentBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: SizeConfig.r(30),
            height: SizeConfig.r(30),
            decoration: BoxDecoration(
              color: palette.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(SizeConfig.r(10)),
            ),
            child: Icon(
              LucideIcons.compass,
              size: SizeConfig.r(16),
              color: palette.accent,
            ),
          ),
          SizeConfig.horizontalSpacer(2.6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(12.5),
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: _dismiss,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: SizeConfig.w(9),
                          vertical: SizeConfig.h(4),
                        ),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: palette.accentBorder),
                        ),
                        child: Text(
                          'Got it',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(10.5),
                            fontWeight: FontWeight.w700,
                            color: palette.accent,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                SizeConfig.verticalSpacer(0.8),
                for (final tip in widget.tips)
                  Padding(
                    padding: EdgeInsets.only(bottom: SizeConfig.h(3)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '• ',
                          style: TextStyle(
                            fontSize: SizeConfig.sp(11.5),
                            color: palette.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            tip,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: SizeConfig.sp(11.5),
                              height: 1.4,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
