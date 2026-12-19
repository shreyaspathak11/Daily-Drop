import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

class ShortsTopOverlayBar extends StatelessWidget {
  const ShortsTopOverlayBar({
    super.key,
    required this.hasStoryUnderHeader,
    required this.onAudioTap,
    required this.onTitleTap,
    required this.onSettingsTap,
    this.onGameTap,
    this.gameStreak = 0,
    this.onGuideTap,
  });

  final bool hasStoryUnderHeader;
  final VoidCallback onAudioTap;
  final VoidCallback onTitleTap;
  final VoidCallback onSettingsTap;
  final VoidCallback? onGameTap;
  final int gameStreak;
  final VoidCallback? onGuideTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final headerInkColor =
        hasStoryUnderHeader ? Colors.white : palette.textPrimary;

    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: SizeConfig.h(52),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: SizeConfig.relativeWidth(3.7),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () {
                        MotionCurves.tapTick();
                        onAudioTap();
                      },
                      child: Container(
                        width: SizeConfig.r(36),
                        height: SizeConfig.r(36),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.bottomLeft,
                            end: Alignment.topRight,
                            colors: [
                              Color(0xFF6366F1),
                              Color(0xFF38BDF8),
                              Color(0xFFEC4899),
                            ],
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.38),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  const Color(0xFF6366F1).withValues(alpha: 0.42),
                              blurRadius: SizeConfig.r(14),
                              offset: Offset(0, SizeConfig.h(4)),
                            ),
                          ],
                        ),
                        child: Icon(
                          LucideIcons.headphones,
                          size: SizeConfig.r(18),
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (onGameTap != null) ...[
                      SizedBox(width: SizeConfig.w(8)),
                      GestureDetector(
                        onTap: () {
                          MotionCurves.tapTick();
                          onGameTap!();
                        },
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: SizeConfig.r(36),
                              height: SizeConfig.r(36),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  begin: Alignment.bottomLeft,
                                  end: Alignment.topRight,
                                  colors: [
                                    Color(0xFF0EA5E9),
                                    Color(0xFF22D3EE),
                                    Color(0xFF34D399),
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.42),
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF0EA5E9)
                                        .withValues(alpha: 0.42),
                                    blurRadius: SizeConfig.r(14),
                                    offset: Offset(0, SizeConfig.h(4)),
                                  ),
                                ],
                              ),
                              child: Icon(
                                LucideIcons.gamepad2,
                                size: SizeConfig.r(19),
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            if (gameStreak > 0)
                              Positioned(
                                right: -SizeConfig.w(4),
                                bottom: -SizeConfig.h(3),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: SizeConfig.w(4),
                                    vertical: SizeConfig.h(1),
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0F172A),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: const Color(0xFFFB923C),
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    '🔥$gameStreak',
                                    style: TextStyle(
                                      fontSize: SizeConfig.sp(8.5),
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFFFED7AA),
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              GestureDetector(
                onTap: () {
                  MotionCurves.tapTick();
                  onTitleTap();
                },
                child: Text(
                  'Daily Drop',
                  style: AppFonts.display(
                    size: SizeConfig.sp(20),
                    weight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: headerInkColor,
                  ).copyWith(
                    shadows: hasStoryUnderHeader
                        ? const [
                            Shadow(
                              color: Color(0x77000000),
                              blurRadius: 12,
                            ),
                          ]
                        : null,
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (onGuideTap != null)
                      IconButton(
                        tooltip: 'Navigation Guide',
                        onPressed: () {
                          MotionCurves.tapTick();
                          onGuideTap!();
                        },
                        icon: Icon(
                          LucideIcons.helpCircle,
                          size: SizeConfig.r(20),
                          color: headerInkColor,
                          shadows: hasStoryUnderHeader
                              ? const [
                                  Shadow(
                                    color: Color(0x77000000),
                                    blurRadius: 10,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                    IconButton(
                      tooltip: 'Settings',
                      onPressed: () {
                        MotionCurves.tapTick();
                        onSettingsTap();
                      },
                      icon: Icon(
                        LucideIcons.settings,
                        size: SizeConfig.r(21),
                        color: headerInkColor,
                        shadows: hasStoryUnderHeader
                            ? const [
                                Shadow(
                                  color: Color(0x77000000),
                                  blurRadius: 10,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
