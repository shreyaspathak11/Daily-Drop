class RouteNames {
  RouteNames._();

  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String home = '/';
  static const String dropDetail = '/drop/:id';
  static const String submit = '/submit';
  static const String saved = '/saved';
  static const String activity = '/activity';
  static const String settings = '/settings';
  static const String feedback = '/feedback';
  static const String game = '/game';

  static String dropDetailPath(String dropId) => '/drop/$dropId';
}
