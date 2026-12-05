import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';
import 'package:daily_drop/domain/entities/preferences_entity.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_choice_chip.dart';

class OptionsTextSizeCard extends StatelessWidget {
  const OptionsTextSizeCard({
    super.key,
    required this.selectedSize,
    required this.bulletScale,
    required this.onSelectSize,
  });

  final TextSizeOption selectedSize;
  final double bulletScale;
  final ValueChanged<TextSizeOption> onSelectSize;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SurfaceCard(
      padding: EdgeInsets.all(SizeConfig.r(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OptionsChoiceChip(
                label: 'Small',
                selected: selectedSize == TextSizeOption.small,
                onTap: () {
                  MotionCurves.tapTick();
                  onSelectSize(TextSizeOption.small);
                },
              ),
              SizeConfig.horizontalSpacer(2.1),
              OptionsChoiceChip(
                label: 'Medium',
                selected: selectedSize == TextSizeOption.medium,
                onTap: () {
                  MotionCurves.tapTick();
                  onSelectSize(TextSizeOption.medium);
                },
              ),
              SizeConfig.horizontalSpacer(2.1),
              OptionsChoiceChip(
                label: 'Large',
                selected: selectedSize == TextSizeOption.large,
                onTap: () {
                  MotionCurves.tapTick();
                  onSelectSize(TextSizeOption.large);
                },
              ),
            ],
          ),
          SizeConfig.verticalSpacer(1.5),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(SizeConfig.r(12)),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(SizeConfig.r(14)),
              border: Border.all(color: palette.border),
            ),
            child: Text(
              'Sample summary text size.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(13.5) * bulletScale,
                height: 1.45,
                color: palette.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
