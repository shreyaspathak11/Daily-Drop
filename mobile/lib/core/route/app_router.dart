import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/presentation/features/activity/screen/activity_screen.dart';
import 'package:daily_drop/presentation/features/auth/screen/login_screen.dart';
import 'package:daily_drop/presentation/features/contribute/screen/submit_story_screen.dart';
import 'package:daily_drop/presentation/features/feedback/screen/feedback_screen.dart';
import 'package:daily_drop/presentation/features/game/widgets/catch_the_drop_sheet.dart';
import 'package:daily_drop/presentation/features/onboarding/screen/onboarding_screen.dart';
import 'package:daily_drop/presentation/features/saved/screen/saved_drops_screen.dart';
import 'package:daily_drop/presentation/features/settings/screen/options_screen.dart';
import 'package:daily_drop/presentation/features/shell/screen/main_shell_screen.dart';
import 'package:daily_drop/presentation/features/shorts/screen/shorts_feed_screen.dart';
import 'package:daily_drop/presentation/features/splash/screen/splash_screen.dart';

CustomTransitionPage<void> _smoothPage({
  required GoRouterState state,
  required Widget child,
  bool slideUp = false,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: MotionCurves.pageTransition,
    reverseTransitionDuration: MotionCurves.fast,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: MotionCurves.smoothOut,
      );
      final beginOffset =
          slideUp ? const Offset(0, 0.06) : const Offset(0.05, 0);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: beginOffset,
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

final GoRouter appRouter = GoRouter(
  initialLocation: RouteNames.splash,
  routes: [
    GoRoute(
      path: RouteNames.splash,
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const SplashScreen(),
      ),
    ),
    GoRoute(
      path: RouteNames.onboarding,
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const OnboardingScreen(),
      ),
    ),
    GoRoute(
      path: RouteNames.login,
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const LoginScreen(),
        slideUp: true,
      ),
    ),
    // Persistent Shell: Home, Saved, Contribute (Drop), and Activity share one fixed
    // top bar & bottom navigation bar without pushing back-button sub-pages.
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          MainShellScreen(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: RouteNames.home,
              pageBuilder: (context, state) => NoTransitionPage(
                child: ShortsFeedScreen(
                  embeddedInShell: true,
                  initialDropId: state.uri.queryParameters['drop'],
                ),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: RouteNames.saved,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: SavedDropsScreen(embeddedInShell: true),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: RouteNames.submit,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: SubmitStoryScreen(embeddedInShell: true),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: RouteNames.activity,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: ActivityScreen(embeddedInShell: true),
              ),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: RouteNames.dropDetail,
      redirect: (_, state) {
        final dropId = state.pathParameters['id'] ?? '';
        if (dropId.isEmpty) return RouteNames.home;
        return '${RouteNames.home}?drop=${Uri.encodeQueryComponent(dropId)}';
      },
    ),
    GoRoute(
      path: RouteNames.settings,
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const OptionsScreen(),
      ),
    ),
    GoRoute(
      path: RouteNames.feedback,
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const FeedbackScreen(),
        slideUp: true,
      ),
    ),
    GoRoute(
      path: RouteNames.game,
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: CatchTheDropScreen(
          onJumpToDrop: (dropId) => context.go(
            '${RouteNames.home}?drop=${Uri.encodeQueryComponent(dropId)}',
          ),
        ),
      ),
    ),
  ],
);
