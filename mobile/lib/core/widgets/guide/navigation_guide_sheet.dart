import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';

Future<void> showNavigationGuideSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _NavigationGuideSheet(),
  );
}

class _GuideItem {
  const _GuideItem({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}

const List<_GuideItem> _guideItems = [
  _GuideItem(
    icon: LucideIcons.smartphone,
    title: 'Shorts Feed',
    description:
        'Swipe up/down for 60-second AI & tech drops. Tap 🔊 to listen, 🔖 to save offline, 👍 💡 ⚡ 👎 to tune your feed, 💬 for Squad Chat, and Read ↗ for the original article.',
  ),
  _GuideItem(
    icon: LucideIcons.gamepad2,
    title: 'Catch the Drop (Daily Game)',
    description:
        'Tap the arcade gamepad icon at the top-left to play today\'s 60-second Fact vs. Myth arcade (+5 XP/day, +1 XP perfect bonus), compete in the Top 10 leaderboard, and rank up from Dewdrop → Rainmaker → Hailstorm → Cloudburst → Hurricane.',
  ),
  _GuideItem(
    icon: LucideIcons.bookmark,
    title: 'Saved Vault',
    description:
        'Bookmarked stories stay on your device for offline reading, keyword search, source filtering, and quick audio playback.',
  ),
  _GuideItem(
    icon: LucideIcons.plusCircle,
    title: 'Contribute (+)',
    description:
        'Paste any tech or AI link, add an optional note, and we auto-summarize it for the community.',
  ),
  _GuideItem(
    icon: LucideIcons.activity,
    title: 'Community Activity',
    description:
        'See live reactions and Squad Chat discussions. Tap any event to jump straight into that story.',
  ),
];

class _NavigationGuideSheet extends StatelessWidget {
  const _NavigationGuideSheet();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SafeArea(
      child: Container(
        margin: EdgeInsets.all(SizeConfig.r(12)),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(SizeConfig.r(26)),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                SizeConfig.w(18),
                SizeConfig.h(16),
                SizeConfig.w(12),
                SizeConfig.h(12),
              ),
              child: Row(
                children: [
                  Container(
                    width: SizeConfig.r(36),
                    height: SizeConfig.r(36),
                    decoration: BoxDecoration(
                      color: palette.accentSoft,
                      borderRadius: BorderRadius.circular(SizeConfig.r(12)),
                    ),
                    child: Icon(
                      LucideIcons.compass,
                      size: SizeConfig.r(19),
                      color: palette.accent,
                    ),
                  ),
                  SizeConfig.horizontalSpacer(2.8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quick Navigation Guide',
                          style: AppFonts.display(
                            size: SizeConfig.sp(16),
                            weight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                        ),
                        Text(
                          'How each section of Daily Drop works',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(11.5),
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      LucideIcons.x,
                      size: SizeConfig.r(18),
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: palette.border),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.all(SizeConfig.r(16)),
                children: [
                  for (final item in _guideItems)
                    Container(
                      margin: EdgeInsets.only(bottom: SizeConfig.h(10)),
                      padding: EdgeInsets.all(SizeConfig.r(12)),
                      decoration: BoxDecoration(
                        color: palette.background,
                        borderRadius: BorderRadius.circular(SizeConfig.r(16)),
                        border: Border.all(color: palette.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: SizeConfig.r(32),
                            height: SizeConfig.r(32),
                            decoration: BoxDecoration(
                              color: palette.accentSoft,
                              borderRadius:
                                  BorderRadius.circular(SizeConfig.r(10)),
                            ),
                            child: Icon(
                              item.icon,
                              size: SizeConfig.r(16),
                              color: palette.accent,
                            ),
                          ),
                          SizeConfig.horizontalSpacer(2.8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: SizeConfig.sp(12.5),
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                SizeConfig.verticalSpacer(0.4),
                                Text(
                                  item.description,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: SizeConfig.sp(11.5),
                                    height: 1.45,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  Container(
                    margin: EdgeInsets.only(bottom: SizeConfig.h(10)),
                    padding: EdgeInsets.all(SizeConfig.r(12)),
                    decoration: BoxDecoration(
                      color: palette.accentSoft,
                      borderRadius: BorderRadius.circular(SizeConfig.r(16)),
                      border: Border.all(color: palette.accentBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'What the Reaction Emojis Mean',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(12.5),
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                        SizeConfig.verticalSpacer(0.9),
                        for (final row in const [
                          ('👍', 'Useful', 'Show more stories like this'),
                          ('💡', 'Insightful', 'Deep technical value / learned something'),
                          ('⚡', 'Breaking', 'Must-know major industry news'),
                          ('👎', 'Not for me', 'Private signal — show less like this'),
                        ])
                          Padding(
                            padding: EdgeInsets.only(bottom: SizeConfig.h(5)),
                            child: Row(
                              children: [
                                Text(
                                  row.$1,
                                  style: TextStyle(fontSize: SizeConfig.sp(14)),
                                ),
                                SizeConfig.horizontalSpacer(2.0),
                                Text(
                                  '${row.$2}: ',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: SizeConfig.sp(11.5),
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    row.$3,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: SizeConfig.sp(11),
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
                  Container(
                    padding: EdgeInsets.all(SizeConfig.r(12)),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(SizeConfig.r(16)),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: SizeConfig.r(32),
                          height: SizeConfig.r(32),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF10B981).withValues(alpha: 0.16),
                            borderRadius:
                                BorderRadius.circular(SizeConfig.r(10)),
                          ),
                          child: Icon(
                            LucideIcons.shieldCheck,
                            size: SizeConfig.r(16),
                            color: const Color(0xFF10B981),
                          ),
                        ),
                        SizeConfig.horizontalSpacer(2.8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your Privacy Is Protected',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: SizeConfig.sp(12.5),
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                              SizeConfig.verticalSpacer(0.4),
                              Text(
                                'Only your display name appears on chats & submissions. Your email and 👎 signals are private, we run zero ad trackers, and you can delete your account anytime in Settings.',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: SizeConfig.sp(11.5),
                                  height: 1.45,
                                  color: palette.textSecondary,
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
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                SizeConfig.w(16),
                SizeConfig.h(6),
                SizeConfig.w(16),
                SizeConfig.h(14),
              ),
              child: PrimaryButton(
                buttonText: 'Got it — Start Reading',
                useGradient: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
