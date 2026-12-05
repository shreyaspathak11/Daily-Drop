import 'package:flutter/material.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_action_tile.dart';

class OptionsLinkItem {
  const OptionsLinkItem({
    required this.icon,
    required this.title,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isDestructive;
}

class OptionsLinksSection extends StatelessWidget {
  const OptionsLinksSection({
    super.key,
    required this.items,
  });

  final List<OptionsLinkItem> items;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SurfaceCard(
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Divider(height: 1, color: palette.border),
            OptionsActionTile(
              icon: items[i].icon,
              title: items[i].title,
              isDestructive: items[i].isDestructive,
              onTap: items[i].onTap,
            ),
          ],
        ],
      ),
    );
  }
}
