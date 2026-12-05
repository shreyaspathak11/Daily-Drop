import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

class FeedbackRatingRow extends StatelessWidget {
  const FeedbackRatingRow({
    super.key,
    required this.rating,
    required this.onRatingChanged,
  });

  final int rating;
  final ValueChanged<int> onRatingChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'RATING',
          style: AppFonts.label(
            size: SizeConfig.sp(10.5),
            weight: FontWeight.w700,
            letterSpacing: 0.8,
            color: palette.textMuted,
          ),
        ),
        SizeConfig.verticalSpacer(1.2),
        Row(
          children: List.generate(5, (index) {
            final star = index + 1;
            final selected = star <= rating;
            return Padding(
              padding: EdgeInsets.only(right: SizeConfig.relativeWidth(2.6)),
              child: GestureDetector(
                onTap: () {
                  MotionCurves.tapTick();
                  onRatingChanged(star);
                },
                child: Icon(
                  LucideIcons.star,
                  size: SizeConfig.r(26),
                  color: selected ? const Color(0xFFF59E0B) : palette.border,
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}
