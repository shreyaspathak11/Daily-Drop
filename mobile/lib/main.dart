import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daily_drop/app.dart';
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/route/app_router.dart';
import 'package:daily_drop/core/services/log_service.dart';
import 'package:daily_drop/core/services/notification_service.dart';
import 'package:daily_drop/data/providers/app_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LogService.instance.initialize();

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
      onTapDrop: (dropId) => appRouter.go(
        '${RouteNames.home}?drop=${Uri.encodeQueryComponent(dropId)}',
      ),
    ),
  );
}
