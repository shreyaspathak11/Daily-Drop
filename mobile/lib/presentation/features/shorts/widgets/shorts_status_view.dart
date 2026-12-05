import 'package:flutter/material.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';

class ShortsStatusView extends StatelessWidget {
  const ShortsStatusView({
    super.key,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.isError = false,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Center(
      child: Padding(
        padding: EdgeInsets.all(SizeConfig.r(28)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: isError
                  ? AppFonts.body(
                      size: SizeConfig.sp(13.5),
                      color: palette.textSecondary,
                    )
                  : AppFonts.display(
                      size: SizeConfig.sp(16),
                      color: palette.textPrimary,
                    ),
            ),
            SizeConfig.verticalSpacer(2.0),
            PrimaryButton(
              buttonText: actionLabel,
              buttonWidth: SizeConfig.w(150),
              borderRadius: SizeConfig.r(999),
              onPressed: onAction,
            ),
          ],
        ),
      ),
    );
  }
}
