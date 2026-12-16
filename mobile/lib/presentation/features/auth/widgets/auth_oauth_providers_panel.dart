import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:daily_drop/core/constants/api_constants.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

class AuthOAuthProvidersPanel extends StatelessWidget {
  const AuthOAuthProvidersPanel({
    super.key,
    required this.loadingProvider,
    required this.errorMessage,
    required this.onProviderSelected,
    required this.onSkipForNow,
  });

  final OAuthProvider? loadingProvider;
  final String? errorMessage;
  final ValueChanged<OAuthProvider> onProviderSelected;
  final VoidCallback onSkipForNow;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OAuthPillButton(
          label: 'Continue with Google',
          isPrimaryGradient: true,
          leadingBadge: Container(
            width: SizeConfig.r(36),
            height: SizeConfig.r(36),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Center(child: _GoogleLogoMark()),
          ),
          isLoading: loadingProvider == OAuthProvider.google,
          onTap: () => onProviderSelected(OAuthProvider.google),
        )
            .animate()
            .fadeIn(delay: 140.ms, duration: 280.ms)
            .slideY(begin: 0.08, end: 0),
        SizeConfig.verticalSpacer(1.7),
        _OAuthPillButton(
          label: 'Continue with GitHub',
          leadingBadge: Container(
            width: SizeConfig.r(36),
            height: SizeConfig.r(36),
            decoration: BoxDecoration(
              color: palette.isLight
                  ? const Color(0xFFF1F5F9)
                  : palette.elevated,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(
                LucideIcons.github,
                size: SizeConfig.r(19),
                color: palette.textPrimary,
              ),
            ),
          ),
          isLoading: loadingProvider == OAuthProvider.github,
          onTap: () => onProviderSelected(OAuthProvider.github),
        )
            .animate()
            .fadeIn(delay: 180.ms, duration: 280.ms)
            .slideY(begin: 0.08, end: 0),
        SizeConfig.verticalSpacer(1.7),
        _OAuthPillButton(
          label: 'Continue with LinkedIn',
          leadingBadge: Container(
            width: SizeConfig.r(36),
            height: SizeConfig.r(36),
            decoration: BoxDecoration(
              color: palette.isLight
                  ? const Color(0xFFF1F5F9)
                  : palette.elevated,
              shape: BoxShape.circle,
            ),
            child: const Center(child: _LinkedInLogoMark()),
          ),
          isLoading: loadingProvider == OAuthProvider.linkedinOidc,
          onTap: () => onProviderSelected(OAuthProvider.linkedinOidc),
        )
            .animate()
            .fadeIn(delay: 220.ms, duration: 280.ms)
            .slideY(begin: 0.08, end: 0),
        if (errorMessage != null) ...[
          SizeConfig.verticalSpacer(1.7),
          Container(
            padding: EdgeInsets.all(SizeConfig.r(12)),
            decoration: BoxDecoration(
              color: DailyDropColors.coralRose.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(SizeConfig.r(16)),
              border: Border.all(
                color: DailyDropColors.coralRose.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              errorMessage!,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(12),
                color: DailyDropColors.coralRose,
              ),
            ),
          ),
        ],
        SizeConfig.verticalSpacer(3.2),
        Row(
          children: [
            Expanded(child: Divider(color: palette.border, height: 1)),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: SizeConfig.relativeWidth(3.7),
              ),
              child: Text(
                'OR',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(11),
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.0,
                  color: palette.textMuted,
                ),
              ),
            ),
            Expanded(child: Divider(color: palette.border, height: 1)),
          ],
        ),
        SizeConfig.verticalSpacer(2.5),
        Material(
          color: palette.isLight ? const Color(0xFFF8FAFC) : palette.surface,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            onTap: onSkipForNow,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: SizeConfig.h(56),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    LucideIcons.zap,
                    size: SizeConfig.r(18),
                    color: DailyDropColors.electricSky,
                  ),
                  SizeConfig.horizontalSpacer(2.1),
                  Text(
                    'Skip for now',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(15),
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ).animate().fadeIn(delay: 260.ms, duration: 280.ms),
        SizeConfig.verticalSpacer(1.6),
        Center(
          child: TextButton(
            onPressed: () {
              final uri = Uri.tryParse(ApiConstants.privacyPolicyUrl);
              if (uri != null) {
                launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
            child: Text(
              'View Privacy Policy',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(12),
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                color: palette.textMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _OAuthPillButton extends StatelessWidget {
  const _OAuthPillButton({
    required this.label,
    required this.leadingBadge,
    required this.isLoading,
    required this.onTap,
    this.isPrimaryGradient = false,
  });

  final String label;
  final Widget leadingBadge;
  final bool isLoading;
  final VoidCallback onTap;
  final bool isPrimaryGradient;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      height: SizeConfig.h(56),
      decoration: BoxDecoration(
        gradient: isPrimaryGradient
            ? const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xFF5A98F8),
                  Color(0xFF6B80F5),
                  Color(0xFF6A70EE),
                ],
              )
            : null,
        color: isPrimaryGradient
            ? null
            : (palette.isLight ? Colors.white : palette.surface),
        borderRadius: BorderRadius.circular(999),
        border: isPrimaryGradient ? null : Border.all(color: palette.border),
        boxShadow: isPrimaryGradient
            ? [
                BoxShadow(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.30),
                  blurRadius: SizeConfig.r(20),
                  offset: Offset(0, SizeConfig.h(8)),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: palette.isLight ? 0.025 : 0.14,
                  ),
                  blurRadius: SizeConfig.r(10),
                  offset: Offset(0, SizeConfig.h(3)),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: isLoading ? null : onTap,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: SizeConfig.relativeWidth(3.0),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(alignment: Alignment.centerLeft, child: leadingBadge),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: SizeConfig.relativeWidth(11.5),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(15.5),
                      fontWeight: FontWeight.w600,
                      color: isPrimaryGradient
                          ? Colors.white
                          : palette.textPrimary,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: EdgeInsets.only(right: SizeConfig.w(6)),
                    child: isLoading
                        ? SizedBox(
                            width: SizeConfig.r(18),
                            height: SizeConfig.r(18),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: isPrimaryGradient
                                  ? Colors.white
                                  : palette.accent,
                            ),
                          )
                        : Icon(
                            isPrimaryGradient
                                ? LucideIcons.arrowRight
                                : LucideIcons.chevronRight,
                            size: SizeConfig.r(18),
                            color: isPrimaryGradient
                                ? Colors.white
                                : palette.textMuted,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleLogoMark extends StatelessWidget {
  const _GoogleLogoMark();

  @override
  Widget build(BuildContext context) {
    final size = SizeConfig.r(18);
    return CustomPaint(
      size: Size(size, size),
      painter: _GoogleGPainter(),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.21;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -math.pi * 0.78, math.pi * 0.56, false, paint);

    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, math.pi * 0.78, math.pi * 0.44, false, paint);

    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, math.pi * 0.22, math.pi * 0.56, false, paint);

    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.05, math.pi * 0.30, false, paint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * 0.52, size.height * 0.50),
      Offset(size.width * 0.90, size.height * 0.50),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LinkedInLogoMark extends StatelessWidget {
  const _LinkedInLogoMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: SizeConfig.r(22),
      height: SizeConfig.r(22),
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFF0A66C2),
        shape: BoxShape.circle,
      ),
      child: Text(
        'in',
        style: GoogleFonts.plusJakartaSans(
          fontSize: SizeConfig.sp(11.5),
          fontWeight: FontWeight.w800,
          height: 1.0,
          color: Colors.white,
        ),
      ),
    );
  }
}
