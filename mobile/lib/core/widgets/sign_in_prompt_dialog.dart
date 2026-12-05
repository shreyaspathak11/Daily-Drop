import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';

/// Shows a clean modal dialog asking guest users to sign in before using a gated feature.
Future<void> showSignInPromptDialog(
  BuildContext context, {
  String title = 'Sign in to listen',
  String message = 'To use Audio Briefing, please sign in.',
  IconData icon = LucideIcons.headphones,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      final palette = dialogContext.palette;

      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(
          horizontal: SizeConfig.relativeWidth(7.4),
        ),
        child: Container(
          padding: EdgeInsets.fromLTRB(
            SizeConfig.relativeWidth(5.8),
            SizeConfig.relativeHeight(3.0),
            SizeConfig.relativeWidth(5.8),
            SizeConfig.relativeHeight(2.2),
          ),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(SizeConfig.r(26)),
            border: Border.all(color: palette.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: palette.isLight ? 0.14 : 0.55,
                ),
                blurRadius: SizeConfig.r(28),
                offset: Offset(0, SizeConfig.h(12)),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: SizeConfig.r(56),
                height: SizeConfig.r(56),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                    colors: [
                      Color(0xFF6366F1),
                      Color(0xFF38BDF8),
                      Color(0xFFEC4899),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF6366F1).withValues(alpha: 0.36),
                      blurRadius: SizeConfig.r(18),
                      offset: Offset(0, SizeConfig.h(6)),
                    ),
                  ],
                ),
                child: Icon(icon, size: SizeConfig.r(24), color: Colors.white),
              ),
              SizeConfig.verticalSpacer(2.0),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppFonts.display(
                  size: SizeConfig.sp(18.5),
                  weight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: palette.textPrimary,
                ),
              ),
              SizeConfig.verticalSpacer(0.8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: AppFonts.body(
                  size: SizeConfig.sp(13),
                  height: 1.48,
                  color: palette.textMuted,
                ),
              ),
              SizeConfig.verticalSpacer(2.5),
              PrimaryButton(
                buttonText: 'Sign In',
                useGradient: true,
                trailingIcon: LucideIcons.arrowRight,
                onPressed: () {
                  MotionCurves.impactLight();
                  Navigator.of(dialogContext).pop();
                  context.push(RouteNames.login);
                },
              ),
              SizeConfig.verticalSpacer(0.8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () {
                    MotionCurves.tapTick();
                    Navigator.of(dialogContext).pop();
                  },
                  child: Text(
                    'Not now',
                    style: AppFonts.body(
                      size: SizeConfig.sp(13),
                      weight: FontWeight.w600,
                      color: palette.textMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
