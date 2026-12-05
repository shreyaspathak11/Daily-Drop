import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:daily_drop/core/constants/app_constants.dart';
import 'package:daily_drop/core/route/app_router.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/preferences_entity.dart';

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
        systemNavigationBarColor: isLight
            ? DailyDropColors.ceramicSurface
            : DailyDropColors.obsidianSurface,
        systemNavigationBarIconBrightness:
            isLight ? Brightness.dark : Brightness.light,
      ),
    );

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: theme,
      routerConfig: appRouter,
      builder: (context, child) {
        SizeConfig.init(context);
        return AnimatedTheme(
          data: theme,
          duration: const Duration(milliseconds: 240),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
