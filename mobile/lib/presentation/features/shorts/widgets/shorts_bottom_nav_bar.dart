import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

class ShortsBottomNavBar extends StatelessWidget {
  const ShortsBottomNavBar({
    super.key,
    this.activeIndex = 0,
    required this.hasSavedDrops,
    required this.onFeedTap,
    required this.onSavedTap,
    required this.onContributeTap,
    required this.onActivityTap,
  });

  final int activeIndex;
  final bool hasSavedDrops;
  final VoidCallback onFeedTap;
  final VoidCallback onSavedTap;
  final VoidCallback onContributeTap;
  final VoidCallback onActivityTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: EdgeInsets.fromLTRB(
        SizeConfig.relativeWidth(3.7),
        SizeConfig.h(8),
        SizeConfig.relativeWidth(3.7),
        SizeConfig.h(8) + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: palette.background,
        border: Border(
          top: BorderSide(
            color: palette.border.withValues(alpha: 0.75),
            width: 0.8,
          ),
        ),
      ),
      child: Row(
        children: [
          _NavTabItem(
            icon: LucideIcons.layers,
            label: 'Feed',
            isActive: activeIndex == 0,
            onTap: () {
              MotionCurves.tapTick();
              onFeedTap();
            },
          ),
          _NavTabItem(
            icon: LucideIcons.bookmark,
            label: 'Saved',
            isActive: activeIndex == 1,
            showBadgeDot: hasSavedDrops && activeIndex != 1,
            onTap: () {
              MotionCurves.tapTick();
              onSavedTap();
            },
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                MotionCurves.impactLight();
                onContributeTap();
              },
              behavior: HitTestBehavior.opaque,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: SizeConfig.r(30),
                    height: SizeConfig.r(30),
                    decoration: BoxDecoration(
                      gradient: DailyDropColors.brandGradient,
                      shape: BoxShape.circle,
                      border: activeIndex == 2
                          ? Border.all(
                              color: palette.accent,
                              width: 2,
                            )
                          : null,
                      boxShadow: [
                        BoxShadow(
                          color: DailyDropColors.neuralIndigo
                              .withValues(alpha: activeIndex == 2 ? 0.5 : 0.28),
                          blurRadius: SizeConfig.r(10),
                          offset: Offset(0, SizeConfig.h(3)),
                        ),
                      ],
                    ),
                    child: Icon(
                      LucideIcons.plus,
                      size: SizeConfig.r(17),
                      color: Colors.white,
                    ),
                  ),
                  SizeConfig.verticalSpacer(0.4),
                  Text(
                    'Drop',
                    style: AppFonts.label(
                      size: SizeConfig.sp(11),
                      weight: activeIndex == 2 ? FontWeight.w700 : FontWeight.w600,
                      color: activeIndex == 2
                          ? palette.accent
                          : palette.textPrimary,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
          _NavTabItem(
            icon: LucideIcons.activity,
            label: 'Activity',
            isActive: activeIndex == 3,
            onTap: () {
              MotionCurves.tapTick();
              onActivityTap();
            },
          ),
        ],
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
    this.showBadgeDot = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;
  final bool showBadgeDot;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: SizeConfig.w(14),
                vertical: SizeConfig.h(5),
              ),
              decoration: isActive
                  ? BoxDecoration(
                      color: palette.accentSoft,
                      borderRadius: BorderRadius.circular(999),
                    )
                  : null,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    icon,
                    size: SizeConfig.r(19),
                    color: isActive ? palette.accent : palette.textMuted,
                  ),
                  if (showBadgeDot)
                    Positioned(
                      right: -3,
                      top: -2,
                      child: Container(
                        width: SizeConfig.r(7),
                        height: SizeConfig.r(7),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF59E0B),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizeConfig.verticalSpacer(0.4),
            Text(
              label,
              style: AppFonts.label(
                size: SizeConfig.sp(11),
                weight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? palette.accent : palette.textMuted,
                letterSpacing: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
