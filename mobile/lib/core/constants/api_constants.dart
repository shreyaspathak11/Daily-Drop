import 'package:daily_drop/core/config/env_config.dart';

class ApiConstants {
  ApiConstants._();

  // Web Companion API Endpoints
  static String get ogPreviewUrl => '${EnvConfig.webAppUrl}/api/og-preview';
  static String get feedbackUrl => '${EnvConfig.webAppUrl}/api/feedback';
  static String get deleteAccountUrl =>
      '${EnvConfig.webAppUrl}/api/account/delete';

  // Public Legal & Share URLs
  static String get privacyPolicyUrl => '${EnvConfig.webAppUrl}/privacy';
  static String get webDeleteAccountUrl =>
      '${EnvConfig.webAppUrl}/delete-account';
  static String dropShareUrl(String dropId) =>
      '${EnvConfig.webAppUrl}/drop/$dropId';

  // Agent Service Endpoints
  static String get topBriefingUrl =>
      '${EnvConfig.agentServiceUrl}/audio/top-briefing';
}
