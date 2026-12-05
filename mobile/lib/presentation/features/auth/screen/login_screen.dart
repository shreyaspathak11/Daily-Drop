import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daily_drop/core/animations/drop_loader.dart';
import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/presentation/features/auth/widgets/auth_brand_header.dart';
import 'package:daily_drop/presentation/features/auth/widgets/auth_dot_matrix_backdrop.dart';
import 'package:daily_drop/presentation/features/auth/widgets/auth_oauth_providers_panel.dart';
import 'package:daily_drop/presentation/features/auth/widgets/auth_signed_in_panel.dart';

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
      await ref.read(supabaseClientProvider).auth.signInWithOAuth(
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
      if (mounted) setState(() => _loadingProvider = null);
    }
  }

  Future<void> _skipForNow() async {
    MotionCurves.tapTick();
    setState(() => _skippingToFeed = true);
    await ref.read(preferencesProvider.notifier).markAuthSeen();
    await Future<void>.delayed(const Duration(milliseconds: 520));
    if (!mounted) return;
    context.go(RouteNames.home);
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
    final user = authAsync.valueOrNull?.session?.user ??
        ref.read(supabaseClientProvider).auth.currentUser;

    if (_skippingToFeed) {
      return Scaffold(
        backgroundColor: palette.background,
        body: Center(
          child: DropLoader(
            size: SizeConfig.r(86),
            label: "Dropping today's latest stories...",
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: AuthDotMatrixBackdrop(isLight: palette.isLight),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          SizeConfig.relativeWidth(7.0),
                          SizeConfig.relativeHeight(2.0),
                          SizeConfig.relativeWidth(7.0),
                          SizeConfig.relativeHeight(3.5),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (context.canPop())
                              Align(
                                alignment: Alignment.centerLeft,
                                child: GestureDetector(
                                  onTap: () {
                                    MotionCurves.tapTick();
                                    context.pop();
                                  },
                                  child: Container(
                                    width: SizeConfig.r(40),
                                    height: SizeConfig.r(40),
                                    decoration: BoxDecoration(
                                      color: palette.surface,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: palette.border),
                                    ),
                                    child: Icon(
                                      LucideIcons.arrowLeft,
                                      size: SizeConfig.r(18),
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            const Spacer(flex: 2),
                            AuthBrandHeader(isSignedIn: user != null),
                            const Spacer(flex: 2),
                            SizeConfig.verticalSpacer(3.0),
                            if (user != null)
                              AuthSignedInPanel(
                                user: user,
                                onGoToFeed: () => context.go(RouteNames.home),
                                onSignOut: _signOut,
                              )
                            else
                              AuthOAuthProvidersPanel(
                                loadingProvider: _loadingProvider,
                                errorMessage: _errorMessage,
                                onProviderSelected: _signInWithProvider,
                                onSkipForNow: _skipForNow,
                              ),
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
