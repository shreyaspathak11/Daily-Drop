enum AppThemeMode { light, dark, amoled }

enum TextSizeOption { small, medium, large }

enum ImageQualityOption { hd, standard, textOnly }

class UserPreferences {
  const UserPreferences({
    this.theme = AppThemeMode.light,
    this.textSize = TextSizeOption.medium,
    this.imageQuality = ImageQualityOption.hd,
    this.audioSpeed = 1.0,
    this.notificationsEnabled = true,
    this.hasOnboarded = false,
    this.hasSeenAuth = false,
  });

  final AppThemeMode theme;
  final TextSizeOption textSize;
  final ImageQualityOption imageQuality;
  final double audioSpeed;
  final bool notificationsEnabled;
  final bool hasOnboarded;
  final bool hasSeenAuth;

  double get bulletScale => switch (textSize) {
        TextSizeOption.small => 0.9,
        TextSizeOption.medium => 1.0,
        TextSizeOption.large => 1.14,
      };

  UserPreferences copyWith({
    AppThemeMode? theme,
    TextSizeOption? textSize,
    ImageQualityOption? imageQuality,
    double? audioSpeed,
    bool? notificationsEnabled,
    bool? hasOnboarded,
    bool? hasSeenAuth,
  }) {
    return UserPreferences(
      theme: theme ?? this.theme,
      textSize: textSize ?? this.textSize,
      imageQuality: imageQuality ?? this.imageQuality,
      audioSpeed: audioSpeed ?? this.audioSpeed,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      hasOnboarded: hasOnboarded ?? this.hasOnboarded,
      hasSeenAuth: hasSeenAuth ?? this.hasSeenAuth,
    );
  }
}

