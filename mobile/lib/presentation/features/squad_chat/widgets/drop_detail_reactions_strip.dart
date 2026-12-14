import 'package:flutter/material.dart';

import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/reaction_chip_button.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';

class DropDetailReactionsStrip extends StatelessWidget {
  const DropDetailReactionsStrip({
    super.key,
    required this.reactions,
    required this.onToggle,
  });

  final List<ReactionSummary> reactions;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: SizeConfig.w(8),
      runSpacing: SizeConfig.h(8),
      children: reactions
          .map(
            (reaction) => ReactionChipButton(
              reaction: reaction,
              showLabel: true,
              onTap: () => onToggle(reaction.emoji),
            ),
          )
          .toList(),
    );
  }
}
