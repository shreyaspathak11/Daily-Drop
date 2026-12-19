import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

/// Full-bleed Instagram/Reels-style shimmer skeleton matching ShortReelPage.
class ShortReelSkeleton extends StatelessWidget {
  const ShortReelSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isAmoled = palette.background == DailyDropColors.amoledBg;
    final baseColor = palette.isLight
        ? const Color(0xFFE2E8F0)
        : isAmoled
            ? const Color(0xFF0E1117)
            : const Color(0xFF1E293B);
    final highlightColor = palette.isLight
        ? const Color(0xFFF8FAFC)
        : isAmoled
            ? const Color(0xFF1C212C)
            : const Color(0xFF334155);

    return Container(
      color: palette.background,
      child: Shimmer.fromColors(
        baseColor: baseColor,
        highlightColor: highlightColor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero image placeholder
            Expanded(
              flex: 42,
              child: Container(
                width: double.infinity,
                color: baseColor,
              ),
            ),
            // Story body placeholder
            Expanded(
              flex: 58,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  SizeConfig.relativeWidth(5.2),
                  SizeConfig.h(18),
                  SizeConfig.relativeWidth(5.2),
                  SizeConfig.h(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _ShimmerBox(
                          width: SizeConfig.w(88),
                          height: SizeConfig.h(22),
                          radius: 999,
                        ),
                        SizedBox(width: SizeConfig.w(8)),
                        _ShimmerBox(
                          width: SizeConfig.w(58),
                          height: SizeConfig.h(18),
                          radius: 999,
                        ),
                      ],
                    ),
                    SizeConfig.verticalSpacer(1.8),
                    _ShimmerBox(
                      width: double.infinity,
                      height: SizeConfig.h(22),
                      radius: SizeConfig.r(8),
                    ),
                    SizeConfig.verticalSpacer(1.0),
                    _ShimmerBox(
                      width: SizeConfig.relativeWidth(68),
                      height: SizeConfig.h(22),
                      radius: SizeConfig.r(8),
                    ),
                    SizeConfig.verticalSpacer(2.2),
                    _ShimmerBox(
                      width: double.infinity,
                      height: SizeConfig.h(13),
                      radius: SizeConfig.r(6),
                    ),
                    SizeConfig.verticalSpacer(1.0),
                    _ShimmerBox(
                      width: SizeConfig.relativeWidth(82),
                      height: SizeConfig.h(13),
                      radius: SizeConfig.r(6),
                    ),
                    SizeConfig.verticalSpacer(1.0),
                    _ShimmerBox(
                      width: SizeConfig.relativeWidth(74),
                      height: SizeConfig.h(13),
                      radius: SizeConfig.r(6),
                    ),
                    SizeConfig.verticalSpacer(1.0),
                    _ShimmerBox(
                      width: SizeConfig.relativeWidth(55),
                      height: SizeConfig.h(13),
                      radius: SizeConfig.r(6),
                    ),
                    const Spacer(),
                    // Reaction pills row
                    Row(
                      children: List.generate(
                        4,
                        (i) => Padding(
                          padding: EdgeInsets.only(right: SizeConfig.w(8)),
                          child: _ShimmerBox(
                            width: SizeConfig.w(60),
                            height: SizeConfig.h(30),
                            radius: 999,
                          ),
                        ),
                      ),
                    ),
                    SizeConfig.verticalSpacer(1.6),
                    // Bottom actions row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: List.generate(
                            3,
                            (i) => Padding(
                              padding: EdgeInsets.only(right: SizeConfig.w(10)),
                              child: _ShimmerBox(
                                width: SizeConfig.r(36),
                                height: SizeConfig.r(36),
                                radius: 999,
                              ),
                            ),
                          ),
                        ),
                        _ShimmerBox(
                          width: SizeConfig.w(106),
                          height: SizeConfig.h(36),
                          radius: 999,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShimmerBox extends StatelessWidget {
  const _ShimmerBox({
    required this.width,
    required this.height,
    required this.radius,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
