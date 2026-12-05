import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/features/activity/activity_screen.dart';
import 'package:daily_drop/features/auth/login_screen.dart';
import 'package:daily_drop/features/contribute/submit_story_screen.dart';
import 'package:daily_drop/features/feedback/feedback_screen.dart';
import 'package:daily_drop/features/onboarding/onboarding_screen.dart';
import 'package:daily_drop/features/saved/saved_drops_screen.dart';
import 'package:daily_drop/features/settings/options_screen.dart';
import 'package:daily_drop/features/shorts/shorts_feed_screen.dart';
import 'package:daily_drop/features/splash/splash_screen.dart';
import 'package:daily_drop/features/squad_chat/drop_detail_screen.dart';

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
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const SplashScreen(),
      ),
    ),
    GoRoute(
      path: '/onboarding',
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const OnboardingScreen(),
      ),
    ),
    GoRoute(
      path: '/login',
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const LoginScreen(),
        slideUp: true,
      ),
    ),
    GoRoute(
      path: '/',
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const ShortsFeedScreen(),
      ),
    ),
    GoRoute(
      path: '/drop/:id',
      pageBuilder: (context, state) {
        final dropId = state.pathParameters['id'] ?? '';
        return _smoothPage(
          state: state,
          child: DropDetailScreen(dropId: dropId),
        );
      },
    ),
    GoRoute(
      path: '/submit',
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const SubmitStoryScreen(),
        slideUp: true,
      ),
    ),
    GoRoute(
      path: '/saved',
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const SavedDropsScreen(),
      ),
    ),
    GoRoute(
      path: '/activity',
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const ActivityScreen(),
      ),
    ),
    GoRoute(
      path: '/settings',
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const OptionsScreen(),
      ),
    ),
    GoRoute(
      path: '/feedback',
      pageBuilder: (context, state) => _smoothPage(
        state: state,
        child: const FeedbackScreen(),
        slideUp: true,
      ),
    ),
  ],
);

