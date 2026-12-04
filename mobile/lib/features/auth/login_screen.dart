import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daily_drop/core/animations/drop_loader.dart';
import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/data/drops_repository.dart';
import 'package:daily_drop/data/preferences_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _skippingToFeed = false;
  OAuthProvider? _loadingProvider;
  String? _errorMessage;

  Future<void> _signInWithProvider(OAuthProvider provider) async {
    MotionCurves.impactLight();
    setState(() {
      _loadingProvider = provider;
      _errorMessage = null;
    });

    try {
      final client = ref.read(supabaseClientProvider);
      await client.auth.signInWithOAuth(
        provider,
        redirectTo: EnvConfig.oauthRedirectUrl,
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
      await ref.read(preferencesProvider.notifier).markAuthSeen();
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage =
              'Could not start sign-in. Make sure this OAuth provider is enabled in Supabase Auth settings.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loadingProvider = null);
      }
    }
  }

  Future<void> _skipForNow() async {
    MotionCurves.tapTick();
    setState(() => _skippingToFeed = true);
    await ref.read(preferencesProvider.notifier).markAuthSeen();
    await Future<void>.delayed(const Duration(milliseconds: 520));
    if (!mounted) return;
    context.go('/');
  }

  Future<void> _signOut() async {
    MotionCurves.tapTick();
    await ref.read(supabaseClientProvider).auth.signOut();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final authAsync = ref.watch(authStateProvider);
    final user =
        authAsync.valueOrNull?.session?.user ??
        ref.read(supabaseClientProvider).auth.currentUser;

    if (_skippingToFeed) {
      return Scaffold(
        backgroundColor: palette.background,
        body: const Center(
          child: DropLoader(
            size: 86,
            label: "Dropping today's latest stories...",
          ),
        ),
      );
    }

    final outerBg = palette.isLight ? const Color(0xFFF3F6FB) : palette.background;
    final cardBg = palette.isLight ? const Color(0xFFFFFFFF) : palette.surface;

    return Scaffold(
      backgroundColor: outerBg,
      body: Stack(
        children: [
          // Subtle architectural dotted grid across the full viewport
          Positioned.fill(
            child: CustomPaint(
              painter: _DotMatrixBackdropPainter(isLight: palette.isLight),
            ),
          ),

          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 30,
                    ),
                    child: IntrinsicHeight(
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(32),
                          border: Border.all(
                            color: palette.border.withValues(alpha: 0.9),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0F172A).withValues(
                                alpha: palette.isLight ? 0.05 : 0.35,
                              ),
                              blurRadius: 32,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Optional Back button if pushed from feed/settings
                            if (context.canPop())
                              Align(
                                alignment: Alignment.centerLeft,
                                child: GestureDetector(
                                  onTap: () {
                                    MotionCurves.tapTick();
                                    context.pop();
                                  },
                                  child: Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: palette.surface,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: palette.border),
                                    ),
                                    child: Icon(
                                      LucideIcons.arrowLeft,
                                      size: 17,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                              ),

                            const Spacer(flex: 2),

                            // Glowing Daily Drop Emblem
                            Center(
                              child: Container(
                                padding: const EdgeInsets.all(3.5),
                                decoration: BoxDecoration(
                                  gradient: DailyDropColors.brandGradient,
                                  borderRadius: BorderRadius.circular(22),
                                  boxShadow: [
                                    BoxShadow(
                                      color: DailyDropColors.electricSky
                                          .withValues(alpha: 0.28),
                                      blurRadius: 24,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18.5),
                                  child: Image.asset(
                                    'assets/images/logo.png',
                                    width: 64,
                                    height: 64,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            )
                                .animate()
                                .fadeIn(duration: 280.ms)
                                .scale(
                                  begin: const Offset(0.92, 0.92),
                                  end: const Offset(1, 1),
                                  curve: MotionCurves.smoothOut,
                                ),

                            const SizedBox(height: 22),

                            // Monospace Feature Pill Badge
                            Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.isLight
                                      ? const Color(0xFFEEF3FF)
                                      : palette.accentSoft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'REACT  ·  SQUAD CHAT  ·  DROP LINKS',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.0,
                                    color: palette.isLight
                                        ? const Color(0xFF3B5BDB)
                                        : DailyDropColors.electricSkyLight,
                                  ),
                                ),
                              ),
                            ).animate().fadeIn(delay: 50.ms, duration: 260.ms),

                            const SizedBox(height: 18),

                            // Bold Display Heading
                            Text(
                              user != null
                                  ? 'Signed in to Daily Drop'
                                  : 'Join Daily Drop',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 32,
                                fontWeight: FontWeight.w700,
                                height: 1.12,
                                letterSpacing: -0.8,
                                color: palette.textPrimary,
                              ),
                            ).animate().fadeIn(delay: 80.ms, duration: 260.ms),

                            const SizedBox(height: 12),

                            // Crisp 2-line Subtitle
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                user != null
                                    ? 'Your account is synced for reactions, Squad Chat, and story drops.'
                                    : 'Sign in with one tap to react, join Squad Chat, and drop breaking tech links.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14.5,
                                  height: 1.5,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ).animate().fadeIn(delay: 110.ms, duration: 260.ms),

                            const Spacer(flex: 2),
                            const SizedBox(height: 24),

                            if (user != null) ...[
                              // Signed-in Profile Card
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: palette.surface,
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(color: palette.border),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 24,
                                      backgroundColor: palette.accentSoft,
                                      child: Text(
                                        (user.email ?? 'D')
                                            .substring(0, 1)
                                            .toUpperCase(),
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: palette.accent,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            (user.userMetadata?['full_name']
                                                    as String?) ??
                                                (user.userMetadata?['name']
                                                    as String?) ??
                                                'Tech Enthusiast',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              color: palette.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            user.email ?? '',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 12.5,
                                              color: palette.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              _PillActionButton(
                                label: 'Go to Shorts Feed',
                                isPrimaryGradient: true,
                                trailingIcon: LucideIcons.arrowRight,
                                onTap: () => context.go('/'),
                              ),
                              const SizedBox(height: 12),
                              TextButton(
                                onPressed: _signOut,
                                child: Text(
                                  'Sign out',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w600,
                                    color: DailyDropColors.coralRose,
                                  ),
                                ),
                              ),
                            ] else ...[
                              // Primary Gradient Pill: Continue with Google
                              _PillOAuthButton(
                                label: 'Continue with Google',
                                isPrimaryGradient: true,
                                leadingBadge: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Center(
                                    child: _GoogleLogoMark(),
                                  ),
                                ),
                                isLoading:
                                    _loadingProvider == OAuthProvider.google,
                                onTap: () => _signInWithProvider(
                                  OAuthProvider.google,
                                ),
                              )
                                  .animate()
                                  .fadeIn(delay: 140.ms, duration: 280.ms)
                                  .slideY(begin: 0.08, end: 0),

                              const SizedBox(height: 13),

                              // Secondary Pill: Continue with GitHub
                              _PillOAuthButton(
                                label: 'Continue with GitHub',
                                leadingBadge: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: palette.isLight
                                        ? const Color(0xFFF1F5F9)
                                        : palette.elevated,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Icon(
                                      LucideIcons.github,
                                      size: 19,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                                isLoading:
                                    _loadingProvider == OAuthProvider.github,
                                onTap: () => _signInWithProvider(
                                  OAuthProvider.github,
                                ),
                              )
                                  .animate()
                                  .fadeIn(delay: 180.ms, duration: 280.ms)
                                  .slideY(begin: 0.08, end: 0),

                              const SizedBox(height: 13),

                              // Secondary Pill: Continue with LinkedIn
                              _PillOAuthButton(
                                label: 'Continue with LinkedIn',
                                leadingBadge: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: palette.isLight
                                        ? const Color(0xFFF1F5F9)
                                        : palette.elevated,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Center(
                                    child: _LinkedInLogoMark(),
                                  ),
                                ),
                                isLoading:
                                    _loadingProvider ==
                                    OAuthProvider.linkedinOidc,
                                onTap: () => _signInWithProvider(
                                  OAuthProvider.linkedinOidc,
                                ),
                              )
                                  .animate()
                                  .fadeIn(delay: 220.ms, duration: 280.ms)
                                  .slideY(begin: 0.08, end: 0),

                              if (_errorMessage != null) ...[
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: DailyDropColors.coralRose
                                        .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: DailyDropColors.coralRose
                                          .withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Text(
                                    _errorMessage!,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      color: DailyDropColors.coralRose,
                                    ),
                                  ),
                                ),
                              ],

                              const Spacer(flex: 2),
                              const SizedBox(height: 22),

                              // Hairline Divider: OR BROWSE AS GUEST
                              Row(
                                children: [
                                  Expanded(
                                    child: Divider(
                                      color: palette.border,
                                      height: 1,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    child: Text(
                                      'OR BROWSE AS GUEST',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 1.0,
                                        color: palette.textMuted,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      color: palette.border,
                                      height: 1,
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 20),

                              // Full-Pill Guest Skip CTA
                              Material(
                                color: palette.isLight
                                    ? const Color(0xFFF8FAFC)
                                    : palette.elevated,
                                borderRadius: BorderRadius.circular(999),
                                child: InkWell(
                                  onTap: _skipForNow,
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    height: 56,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(color: palette.border),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          LucideIcons.zap,
                                          size: 18,
                                          color: DailyDropColors.electricSky,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Skip for now — Browse Shorts',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: palette.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ).animate().fadeIn(delay: 260.ms, duration: 280.ms),

                              const SizedBox(height: 16),

                              // Helper Caption
                              Text(
                                'You can read Shorts and listen to the Top 5 Audio Briefing\nwithout signing in.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  height: 1.45,
                                  color: palette.textMuted,
                                ),
                              ),
                            ],

                            const Spacer(flex: 1),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PillOAuthButton extends StatelessWidget {
  const _PillOAuthButton({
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
      height: 58,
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
            : (palette.isLight ? Colors.white : palette.background),
        borderRadius: BorderRadius.circular(999),
        border: isPrimaryGradient ? null : Border.all(color: palette.border),
        boxShadow: isPrimaryGradient
            ? [
                BoxShadow(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.30),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: palette.isLight ? 0.025 : 0.14,
                  ),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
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
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(alignment: Alignment.centerLeft, child: leadingBadge),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 42),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15.5,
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
                    padding: const EdgeInsets.only(right: 6),
                    child: isLoading
                        ? SizedBox(
                            width: 18,
                            height: 18,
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
                            size: 18,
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

class _PillActionButton extends StatelessWidget {
  const _PillActionButton({
    required this.label,
    required this.onTap,
    this.isPrimaryGradient = false,
    this.trailingIcon,
  });

  final String label;
  final VoidCallback onTap;
  final bool isPrimaryGradient;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        gradient: isPrimaryGradient ? DailyDropColors.brandGradient : null,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 8),
                Icon(trailingIcon, size: 18, color: Colors.white),
              ],
            ],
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
    return CustomPaint(
      size: const Size(18, 18),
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
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF0A66C2),
        borderRadius: BorderRadius.circular(4.5),
      ),
      child: Text(
        'in',
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          height: 1.0,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _DotMatrixBackdropPainter extends CustomPainter {
  const _DotMatrixBackdropPainter({required this.isLight});

  final bool isLight;

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()
      ..color = (isLight ? const Color(0xFF64748B) : Colors.white)
          .withValues(alpha: isLight ? 0.14 : 0.07);
    const spacing = 22.0;
    for (double y = 12; y < size.height; y += spacing) {
      for (double x = 12; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotMatrixBackdropPainter oldDelegate) =>
      oldDelegate.isLight != isLight;
}
