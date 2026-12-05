import 'package:flutter/material.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

const feedbackCategories = <(String, String)>[
  ('idea', 'Idea'),
  ('bug', 'Bug'),
  ('ui', 'Design'),
  ('general', 'Other'),
];

class FeedbackCategoryPicker extends StatelessWidget {
  const FeedbackCategoryPicker({
    super.key,
    required this.selectedCategory,
    required this.onSelectCategory,
  });

  final String selectedCategory;
  final ValueChanged<String> onSelectCategory;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'TOPIC',
          style: AppFonts.label(
            size: SizeConfig.sp(10.5),
            weight: FontWeight.w700,
            letterSpacing: 0.8,
            color: palette.textMuted,
          ),
        ),
        SizeConfig.verticalSpacer(1.2),
        Row(
          children: [
            for (var i = 0; i < feedbackCategories.length; i++) ...[
              if (i > 0) SizeConfig.horizontalSpacer(2.1),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    MotionCurves.tapTick();
                    onSelectCategory(feedbackCategories[i].$1);
                  },
                  child: AnimatedContainer(
                    duration: MotionCurves.fast,
                    padding: EdgeInsets.symmetric(
                      vertical: SizeConfig.relativeHeight(1.3),
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selectedCategory == feedbackCategories[i].$1
                          ? (palette.isLight
                              ? const Color(0xFF0F172A)
                              : DailyDropColors.electricSky)
                          : palette.surface,
                      borderRadius: BorderRadius.circular(SizeConfig.r(12)),
                      border: Border.all(
                        color: selectedCategory == feedbackCategories[i].$1
                            ? Colors.transparent
                            : palette.border,
                      ),
                    ),
                    child: Text(
                      feedbackCategories[i].$2,
                      style: AppFonts.label(
                        size: SizeConfig.sp(12),
                        weight: selectedCategory == feedbackCategories[i].$1
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selectedCategory == feedbackCategories[i].$1
                            ? Colors.white
                            : palette.textSecondary,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
