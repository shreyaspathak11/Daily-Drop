import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/input_field/bordered_input_field.dart';

class SavedFilterBar extends StatelessWidget {
  const SavedFilterBar({
    super.key,
    required this.searchController,
    required this.query,
    required this.totalCount,
    required this.sourceCounts,
    required this.selectedSource,
    required this.sourceTitleBuilder,
    required this.onQueryChanged,
    required this.onClearQuery,
    required this.onSelectSource,
  });

  final TextEditingController searchController;
  final String query;
  final int totalCount;
  final Map<String, int> sourceCounts;
  final String selectedSource;
  final String Function(String source) sourceTitleBuilder;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClearQuery;
  final ValueChanged<String> onSelectSource;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      children: [
        BorderedInputField(
          controller: searchController,
          hintText: 'Search saved drops...',
          onChanged: onQueryChanged,
          prefixIcon: Icon(
            LucideIcons.search,
            size: SizeConfig.r(17),
            color: palette.textMuted,
          ),
          suffixIcon: query.isNotEmpty
              ? IconButton(
                  onPressed: onClearQuery,
                  icon: Icon(
                    LucideIcons.x,
                    size: SizeConfig.r(16),
                    color: palette.textMuted,
                  ),
                )
              : null,
        ),
        if (sourceCounts.length > 1) ...[
          SizeConfig.verticalSpacer(1.2),
          SizedBox(
            height: SizeConfig.h(34),
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _SourceFilterPill(
                  label: 'All ($totalCount)',
                  selected: selectedSource == 'all',
                  onTap: () => onSelectSource('all'),
                ),
                for (final entry in sourceCounts.entries) ...[
                  SizeConfig.horizontalSpacer(2.1),
                  _SourceFilterPill(
                    label: '${sourceTitleBuilder(entry.key)} (${entry.value})',
                    selected: selectedSource == entry.key,
                    onTap: () => onSelectSource(entry.key),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SourceFilterPill extends StatelessWidget {
  const _SourceFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GestureDetector(
      onTap: () {
        MotionCurves.tapTick();
        onTap();
      },
      child: AnimatedContainer(
        duration: MotionCurves.fast,
        padding: EdgeInsets.symmetric(
          horizontal: SizeConfig.w(13),
          vertical: SizeConfig.h(7),
        ),
        decoration: BoxDecoration(
          color: selected
              ? (palette.isLight
                  ? const Color(0xFF0F172A)
                  : DailyDropColors.electricSky)
              : palette.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? Colors.transparent : palette.border,
          ),
        ),
        child: Text(
          label,
          style: AppFonts.label(
            size: SizeConfig.sp(11.5),
            weight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Colors.white : palette.textSecondary,
            letterSpacing: 0,
          ),
        ),
      ),
    );
  }
}
