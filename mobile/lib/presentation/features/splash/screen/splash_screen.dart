import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/data/providers/app_providers.dart';

/// Fluid drop-to-logo startup splash inspired by Jaron White (jaronwhite/zrmozE).
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    )..forward();
    _routeAfterSplash();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _routeAfterSplash() async {
    await Future<void>.delayed(const Duration(milliseconds: 1120));
    if (!mounted) return;

    final prefs = ref.read(preferencesProvider);
    final user = ref.read(supabaseClientProvider).auth.currentUser;

    if (!prefs.hasOnboarded) {
      context.go(RouteNames.onboarding);
    } else if (!prefs.hasSeenAuth && user == null) {
      context.go(RouteNames.login);
    } else {
      context.go(RouteNames.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;

              // Phase 1 (0.0 -> 0.42): Falling fluid drop
              final dropT = (t / 0.42).clamp(0.0, 1.0);
              final dropY = -SizeConfig.h(92) * (1.0 - Curves.easeInCubic.transform(dropT));
              final dropOpacity = t < 0.42
                  ? (t / 0.12).clamp(0.0, 1.0)
                  : (1.0 - ((t - 0.42) / 0.14)).clamp(0.0, 1.0);

              // Phase 2 (0.36 -> 0.95): Expanding ripple rings
              final wave1 = ((t - 0.36) / 0.56).clamp(0.0, 1.0);
              final wave2 = ((t - 0.46) / 0.52).clamp(0.0, 1.0);

              // Phase 3 (0.38 -> 0.80): Logo emblem & title bloom
              final logoT = Curves.easeOutBack
                  .transform(((t - 0.38) / 0.42).clamp(0.0, 1.0));
              final textOpacity = ((t - 0.55) / 0.30).clamp(0.0, 1.0);

              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: SizeConfig.r(156),
                    height: SizeConfig.r(156),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (wave1 > 0)
                          Container(
                            width: SizeConfig.r(78 + 76 * Curves.easeOutCubic.transform(wave1)),
                            height: SizeConfig.r(78 + 76 * Curves.easeOutCubic.transform(wave1)),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: DailyDropColors.electricSky
                                    .withValues(alpha: (1.0 - wave1) * 0.7),
                                width: 2.2,
                              ),
                            ),
                          ),
                        if (wave2 > 0)
                          Container(
                            width: SizeConfig.r(78 + 76 * Curves.easeOutCubic.transform(wave2)),
                            height: SizeConfig.r(78 + 76 * Curves.easeOutCubic.transform(wave2)),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: DailyDropColors.neuralIndigo
                                    .withValues(alpha: (1.0 - wave2) * 0.55),
                                width: 1.5,
                              ),
                            ),
                          ),
                        if (dropOpacity > 0)
                          Transform.translate(
                            offset: Offset(0, dropY),
                            child: Opacity(
                              opacity: dropOpacity,
                              child: Transform.rotate(
                                angle: 0.7854,
                                child: Container(
                                  width: SizeConfig.r(26),
                                  height: SizeConfig.r(26),
                                  decoration: const BoxDecoration(
                                    gradient: DailyDropColors.brandGradient,
                                    borderRadius: BorderRadius.only(
                                      topRight: Radius.circular(999),
                                      bottomLeft: Radius.circular(999),
                                      bottomRight: Radius.circular(999),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (t >= 0.36)
                          Transform.scale(
                            scale: logoT.clamp(0.0, 1.15),
                            child: Container(
                              width: SizeConfig.r(84),
                              height: SizeConfig.r(84),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: DailyDropColors.neuralIndigo
                                        .withValues(alpha: 0.34),
                                    blurRadius: SizeConfig.r(28),
                                    offset: Offset(0, SizeConfig.h(8)),
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: Image.asset(
                                  'assets/images/logo.png',
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizeConfig.verticalSpacer(2.0),
                  Opacity(
                    opacity: textOpacity,
                    child: Column(
                      children: [
                        Text(
                          'Daily Drop',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(24),
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: palette.textPrimary,
                          ),
                        ),
                        SizeConfig.verticalSpacer(0.5),
                        Text(
                          'AI & tech in 60 seconds',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(12.5),
                            fontWeight: FontWeight.w500,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
