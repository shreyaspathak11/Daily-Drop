import 'package:flutter/material.dart';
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
    } catch (err) {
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

    // Show immediate DropLoader when tapping Skip for now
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

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Optional back button if pushed from Settings/Reactions
              if (context.canPop())
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: () => context.pop(),
                    icon: Icon(
                      LucideIcons.arrowLeft,
                      color: palette.textPrimary,
                    ),
                  ),
                ),

              const SizedBox(height: 18),

              // Brand Hero
              Center(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        gradient: DailyDropColors.brandGradient,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.asset(
                          'assets/images/logo.png',
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      user != null ? 'Signed in to Daily Drop' : 'Join Daily Drop',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      user != null
                          ? 'Your account is synced for reactions, comments, and story drops.'
                          : 'Sign in with one tap to react, join Squad Chat, and drop breaking tech links.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        height: 1.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 30),

              if (user != null) ...[
                Container(
                  padding: const EdgeInsets.all(18),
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
                          (user.email ?? 'D').substring(0, 1).toUpperCase(),
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: palette.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (user.userMetadata?['full_name'] as String?) ??
                                  (user.userMetadata?['name'] as String?) ??
                                  'Tech Enthusiast',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user.email ?? '',
                              style: GoogleFonts.inter(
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
                const SizedBox(height: 16),
                SizedBox(
                  height: 52,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: DailyDropColors.brandGradient,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ElevatedButton(
                      onPressed: () => context.go('/'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        'Go to Shorts Feed',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _signOut,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    side: BorderSide(color: palette.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    'Sign out',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                      color: DailyDropColors.coralRose,
                    ),
                  ),
                ),
              ] else ...[
                // OAuth Providers Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    children: [
                      _OAuthButton(
                        label: 'Continue with Google',
                        badgeText: 'G',
                        badgeColor: const Color(0xFFEA4335),
                        isLoading: _loadingProvider == OAuthProvider.google,
                        onTap: () => _signInWithProvider(OAuthProvider.google),
                      ),
                      const SizedBox(height: 12),
                      _OAuthButton(
                        label: 'Continue with GitHub',
                        badgeText: 'GH',
                        badgeColor: const Color(0xFF0F172A),
                        isLoading: _loadingProvider == OAuthProvider.github,
                        onTap: () => _signInWithProvider(OAuthProvider.github),
                      ),
                      const SizedBox(height: 12),
                      _OAuthButton(
                        label: 'Continue with LinkedIn',
                        badgeText: 'in',
                        badgeColor: const Color(0xFF0A66C2),
                        isLoading:
                            _loadingProvider == OAuthProvider.linkedinOidc,
                        onTap: () =>
                            _signInWithProvider(OAuthProvider.linkedinOidc),
                      ),
                    ],
                  ),
                ),

                if (_errorMessage != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: DailyDropColors.coralRose.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: DailyDropColors.coralRose.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: DailyDropColors.coralRose,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 22),

                // Skip for now CTA
                OutlinedButton(
                  onPressed: _skipForNow,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    side: BorderSide(color: palette.border),
                    backgroundColor: palette.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    'Skip for now — Browse Shorts',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'You can read Shorts and listen to the Top 5 Audio Briefing without signing in.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _OAuthButton extends StatelessWidget {
  const _OAuthButton({
    required this.label,
    required this.badgeText,
    required this.badgeColor,
    required this.isLoading,
    required this.onTap,
  });

  final String label;
  final String badgeText;
  final Color badgeColor;
  final bool isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                badgeText,
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ),
            if (isLoading)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: palette.accent,
                ),
              )
            else
              Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: palette.textMuted,
              ),
          ],
        ),
      ),
    );
  }
}

