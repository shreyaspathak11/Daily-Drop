import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daily_drop/app/router.dart';
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/models/preferences_model.dart';
import 'package:daily_drop/core/services/notification_service.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/data/preferences_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  final prefs = await SharedPreferences.getInstance();

  await Supabase.initialize(
    url: EnvConfig.supabaseUrl,
    publishableKey: EnvConfig.supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
    ),
  );

  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
      ],
      child: const DailyDropApp(),
    ),
  );

  unawaited(
    NewsNotificationService.instance.initialize(
      prefs: prefs,
      onTapDrop: (dropId) => appRouter.push('/drop/$dropId'),
    ),
  );
}

class DailyDropApp extends ConsumerWidget {
  const DailyDropApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(preferencesProvider);
    final theme = AppTheme.build(prefs.theme);
    final isLight = prefs.theme == AppThemeMode.light;

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
        systemNavigationBarColor:
            isLight ? DailyDropColors.ceramicSurface : DailyDropColors.obsidianSurface,
        systemNavigationBarIconBrightness:
            isLight ? Brightness.dark : Brightness.light,
      ),
    );

    return MaterialApp.router(
      title: 'Daily Drop',
      debugShowCheckedModeBanner: false,
      theme: theme,
      routerConfig: appRouter,
      builder: (context, child) {
        return AnimatedTheme(
          data: theme,
          duration: const Duration(milliseconds: 240),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
