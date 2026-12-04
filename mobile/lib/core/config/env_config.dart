class EnvConfig {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://hhtkqbysentsfaellzet.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImhodGtxYnlzZW50c2ZhZWxsemV0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYzNTQ5ODMsImV4cCI6MjExMTkzMDk4M30.dTCw5QjR9wUyPtMIsnZpEHPBmWK-SM2vljGsV7pNrQw',
  );

  static const String webAppUrl = String.fromEnvironment(
    'WEB_APP_URL',
    defaultValue: 'https://daily-drop-kappa.vercel.app',
  );

  static const String agentServiceUrl = String.fromEnvironment(
    'AGENT_SERVICE_URL',
    defaultValue: 'https://agent-service-nu.vercel.app',
  );

  static const String oauthRedirectUrl = 'dailydrop://login-callback';
  static const String adminEmail = 'shreyaspathak.ofc@gmail.com';
  static const String creatorLinkedInUrl =
      'https://www.linkedin.com/in/shreyas-pathak-11s/';
}

