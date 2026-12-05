import 'package:flutter/material.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';
import 'package:daily_drop/presentation/features/audio_briefing/controller/audio_controller.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_choice_chip.dart';

class OptionsAudioSpeedCard extends StatelessWidget {
  const OptionsAudioSpeedCard({
    super.key,
    required this.selectedSpeed,
    required this.onSelectSpeed,
  });

  final double selectedSpeed;
  final ValueChanged<double> onSelectSpeed;

  @override
  Widget build(BuildContext context) {
    const speeds = AudioBriefingNotifier.supportedSpeeds;

    return SurfaceCard(
      padding: EdgeInsets.all(SizeConfig.r(14)),
      child: Row(
        children: [
          for (var i = 0; i < speeds.length; i++) ...[
            if (i > 0) SizeConfig.horizontalSpacer(2.1),
            OptionsChoiceChip(
              label: '${speeds[i]}x'.replaceAll('.0x', 'x'),
              selected: (selectedSpeed - speeds[i]).abs() < 0.01,
              onTap: () {
                MotionCurves.tapTick();
                onSelectSpeed(speeds[i]);
              },
            ),
          ],
        ],
      ),
    );
  }
}
