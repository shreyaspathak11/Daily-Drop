# Flutter & AndroidX keep rules for R8 release builds
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Flutter optional deferred components (Play Core) not used in this app
-dontwarn com.google.android.play.core.**

# Keep Daily Drop WorkManager worker & Application class
-keep class com.dailydrop.daily_drop.** { *; }

# Keep flutter_local_notifications & WorkManager reflection targets
-keep class com.dexterous.** { *; }
-keepclassmembers class * extends androidx.work.Worker {
    public <init>(android.content.Context, androidx.work.WorkerParameters);
}
-keepclassmembers class * extends androidx.work.ListenableWorker {
    public <init>(android.content.Context, androidx.work.WorkerParameters);
}
