import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';
import 'package:daily_drop/domain/entities/preferences_entity.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_choice_chip.dart';

class OptionsAppearanceCard extends StatelessWidget {
  const OptionsAppearanceCard({
    super.key,
    required this.selectedTheme,
    required this.onSelectTheme,
  });

  final AppThemeMode selectedTheme;
  final ValueChanged<AppThemeMode> onSelectTheme;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: EdgeInsets.all(SizeConfig.r(14)),
      child: Row(
        children: [
          OptionsChoiceChip(
            label: 'Light',
            icon: LucideIcons.sun,
            selected: selectedTheme == AppThemeMode.light,
            onTap: () {
              MotionCurves.tapTick();
              onSelectTheme(AppThemeMode.light);
            },
          ),
          SizeConfig.horizontalSpacer(2.1),
          OptionsChoiceChip(
            label: 'Dark',
            icon: LucideIcons.moon,
            selected: selectedTheme == AppThemeMode.dark,
            onTap: () {
              MotionCurves.tapTick();
              onSelectTheme(AppThemeMode.dark);
            },
          ),
          SizeConfig.horizontalSpacer(2.1),
          OptionsChoiceChip(
            label: 'AMOLED',
            icon: LucideIcons.sparkles,
            selected: selectedTheme == AppThemeMode.amoled,
            onTap: () {
              MotionCurves.tapTick();
              onSelectTheme(AppThemeMode.amoled);
            },
          ),
        ],
      ),
    );
  }
}
