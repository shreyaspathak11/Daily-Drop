import 'package:flutter/material.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';
import 'package:daily_drop/domain/entities/preferences_entity.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_choice_chip.dart';

class OptionsImageQualityCard extends StatelessWidget {
  const OptionsImageQualityCard({
    super.key,
    required this.selectedQuality,
    required this.onSelectQuality,
  });

  final ImageQualityOption selectedQuality;
  final ValueChanged<ImageQualityOption> onSelectQuality;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: EdgeInsets.all(SizeConfig.r(14)),
      child: Row(
        children: [
          OptionsChoiceChip(
            label: 'HD',
            selected: selectedQuality == ImageQualityOption.hd,
            onTap: () {
              MotionCurves.tapTick();
              onSelectQuality(ImageQualityOption.hd);
            },
          ),
          SizeConfig.horizontalSpacer(2.1),
          OptionsChoiceChip(
            label: 'Standard',
            selected: selectedQuality == ImageQualityOption.standard,
            onTap: () {
              MotionCurves.tapTick();
              onSelectQuality(ImageQualityOption.standard);
            },
          ),
          SizeConfig.horizontalSpacer(2.1),
          OptionsChoiceChip(
            label: 'Text Only',
            selected: selectedQuality == ImageQualityOption.textOnly,
            onTap: () {
              MotionCurves.tapTick();
              onSelectQuality(ImageQualityOption.textOnly);
            },
          ),
        ],
      ),
    );
  }
}
