import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:daily_drop/core/constants/storage_keys.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';

const String _kNotificationsEnabled = StorageKeys.notificationsEnabled;
const String _kLastDropId = 'dd_last_notified_drop_id';
const String _kLastDropTimestamp = 'dd_last_notified_drop_at';

const AndroidNotificationChannel _newsChannel = AndroidNotificationChannel(
  'daily_drop_new_stories',
  'New Tech Drops',
  description: 'Alerts when a new AI or tech story is published.',
  importance: Importance.high,
);

/// Manages local-only notifications strictly for newly published news drops.
/// Background checks run natively via AndroidX WorkManager (`DailyDropNewsWorker`).
class NewsNotificationService {
  NewsNotificationService._();

  static final NewsNotificationService instance = NewsNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  void Function(String dropId)? _onTapDrop;

  Future<void> initialize({
    required SharedPreferences prefs,
    required void Function(String dropId) onTapDrop,
  }) async {
    _onTapDrop = onTapDrop;
    if (_initialized || kIsWeb || !Platform.isAndroid) return;
    _initialized = true;

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final dropId = response.payload;
        if (dropId != null && dropId.isNotEmpty) {
          _onTapDrop?.call(dropId);
        }
      },
    );

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(_newsChannel);
    await androidPlugin?.requestNotificationsPermission();

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    final launchPayload = launchDetails?.notificationResponse?.payload;
    if (launchDetails?.didNotificationLaunchApp == true &&
        launchPayload != null &&
        launchPayload.isNotEmpty) {
      Future<void>.delayed(const Duration(milliseconds: 1200), () {
        _onTapDrop?.call(launchPayload);
      });
    }
  }

  /// Persists the user's alert preference (read by both foreground Realtime & native background worker).
  Future<void> setBackgroundCheckEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kNotificationsEnabled, enabled);
  }

  /// Records the newest story already shown in the feed so old news won't alert.
  Future<void> markLatestSeen(DropItem drop) async {
    final prefs = await SharedPreferences.getInstance();
    final currentDt = (drop.publishedAt ?? drop.createdAt).toUtc();
    final existingTs = prefs.getString(_kLastDropTimestamp);
    final existingDt = existingTs != null ? DateTime.tryParse(existingTs) : null;

    if (existingDt == null || currentDt.isAfter(existingDt)) {
      await prefs.setString(_kLastDropId, drop.id);
      await prefs.setString(_kLastDropTimestamp, currentDt.toIso8601String());
    }
  }

  /// Fires a local notification ONLY if [drop] is genuinely newer than the last seen drop.
  Future<void> notifyIfNewDrop(DropItem drop) async {
    if (!_initialized || kIsWeb || !Platform.isAndroid) return;
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_kNotificationsEnabled) ?? true;
    if (!enabled) return;

    final lastId = prefs.getString(_kLastDropId);
    if (lastId == drop.id) return;

    final currentDt = (drop.publishedAt ?? drop.createdAt).toUtc();
    final lastTs = prefs.getString(_kLastDropTimestamp);
    final lastDt = lastTs != null ? DateTime.tryParse(lastTs) : null;
    if (lastDt != null && !currentDt.isAfter(lastDt)) return;

    await _plugin.show(
      id: drop.id.hashCode & 0x7fffffff,
      title: 'New Drop · ${drop.sourceLabel}',
      body: drop.title,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _newsChannel.id,
          _newsChannel.name,
          channelDescription: _newsChannel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      payload: drop.id,
    );

    await prefs.setString(_kLastDropId, drop.id);
    await prefs.setString(_kLastDropTimestamp, currentDt.toIso8601String());
  }
}
