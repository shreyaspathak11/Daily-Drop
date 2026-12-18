/// Centralized social share copy for Daily Drop (Posts & App Invites).
/// Game scorecards live in `DropGameEngine.buildShareScorecard`.
class ShareCopy {
  ShareCopy._();

  static String post({
    required String title,
    required String url,
  }) {
    return 'See what I just read — an interesting AI & tech update: $title\n\nRead the 60-second short on Daily Drop:\n$url';
  }

  static String appInvite({required String url}) {
    return 'I came across this amazing app that gives you the latest AI and tech news in short. Try it out!\n\n$url';
  }
}
