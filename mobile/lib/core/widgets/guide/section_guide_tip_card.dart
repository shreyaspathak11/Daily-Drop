import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    _dismissed =
        prefs.getBool('$_sectionTipPrefix${widget.sectionKey}') ?? false;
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
      padding: EdgeInsets.symmetric(
        horizontal: SizeConfig.w(13),
        vertical: SizeConfig.h(11),
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(SizeConfig.r(16)),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: SizeConfig.r(26),
            height: SizeConfig.r(26),
            decoration: BoxDecoration(
              color: palette.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.sparkles,
              size: SizeConfig.r(13.5),
              color: palette.accent,
            ),
          ),
          SizedBox(width: SizeConfig.w(10)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: AppFonts.label(
                    size: SizeConfig.sp(12),
                    weight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                SizedBox(height: SizeConfig.h(2)),
                Text(
                  widget.tips.join(' '),
                  style: AppFonts.body(
                    size: SizeConfig.sp(11.3),
                    height: 1.4,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: SizeConfig.w(6)),
          GestureDetector(
            onTap: _dismiss,
            child: Padding(
              padding: EdgeInsets.all(SizeConfig.r(4)),
              child: Icon(
                LucideIcons.x,
                size: SizeConfig.r(15),
                color: palette.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
