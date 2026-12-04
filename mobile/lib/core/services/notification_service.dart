import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/models/drop_model.dart';

const String _kNotificationsEnabled = 'dd_notifications_enabled';
const String _kLastDropId = 'dd_last_notified_drop_id';
const String _kLastDropTimestamp = 'dd_last_notified_drop_at';
const String _kBgTaskUniqueName = 'daily_drop_check_new_news';
const String _kBgTaskName = 'checkNewNewsDrops';

const AndroidNotificationChannel _newsChannel = AndroidNotificationChannel(
  'daily_drop_new_stories',
  'New Tech Drops',
  description: 'Alerts when a new AI or tech story is published.',
  importance: Importance.high,
);

/// Background isolate entry point executed periodically by Android WorkManager
/// to check Supabase for newly published news while the app is closed.
@pragma('vm:entry-point')
void newsCheckCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(_kNotificationsEnabled) ?? true;
      if (!enabled) return true;

      final uri = Uri.parse(
        '${EnvConfig.supabaseUrl}/rest/v1/drops'
        '?status=eq.published'
        '&select=id,title,source,published_at,created_at'
        '&order=published_at.desc.nullslast,created_at.desc'
        '&limit=1',
      );
      final res = await http
          .get(
            uri,
            headers: {
              'apikey': EnvConfig.supabaseAnonKey,
              'Authorization': 'Bearer ${EnvConfig.supabaseAnonKey}',
            },
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200) return true;
      final list = jsonDecode(res.body) as List;
      if (list.isEmpty) return true;

      final latest = list.first as Map<String, dynamic>;
      final id = latest['id']?.toString() ?? '';
      final title = latest['title']?.toString() ?? '';
      final source = (latest['source']?.toString() ?? 'tech').toUpperCase();
      final tsRaw =
          latest['published_at']?.toString() ??
          latest['created_at']?.toString() ??
          '';

      if (id.isEmpty || title.isEmpty) return true;

      final lastId = prefs.getString(_kLastDropId);
      final lastTs = prefs.getString(_kLastDropTimestamp);

      // First run: record baseline without notifying old stories
      if (lastId == null && lastTs == null) {
        await prefs.setString(_kLastDropId, id);
        if (tsRaw.isNotEmpty) {
          await prefs.setString(_kLastDropTimestamp, tsRaw);
        }
        return true;
      }

      if (id == lastId) return true;

      final latestDt = DateTime.tryParse(tsRaw);
      final lastDt = lastTs != null ? DateTime.tryParse(lastTs) : null;
      if (latestDt != null && lastDt != null && !latestDt.isAfter(lastDt)) {
        return true;
      }

      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      await plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_newsChannel);

      await plugin.show(
        id: id.hashCode & 0x7fffffff,
        title: 'New Drop · $source',
        body: title,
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
        payload: id,
      );

      await prefs.setString(_kLastDropId, id);
      if (tsRaw.isNotEmpty) {
        await prefs.setString(_kLastDropTimestamp, tsRaw);
      }
    } catch (_) {}
    return true;
  });
}

/// Manages local-only notifications strictly for newly published news drops.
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

    await Workmanager().initialize(newsCheckCallbackDispatcher);
    final enabled = prefs.getBool(_kNotificationsEnabled) ?? true;
    await setBackgroundCheckEnabled(enabled);
  }

  Future<void> setBackgroundCheckEnabled(bool enabled) async {
    if (kIsWeb || !Platform.isAndroid) return;
    if (enabled) {
      await Workmanager().registerPeriodicTask(
        _kBgTaskUniqueName,
        _kBgTaskName,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.connected),
      );
    } else {
      await Workmanager().cancelByUniqueName(_kBgTaskUniqueName);
    }
  }

  /// Records the newest story already shown in the feed so old news won't alert.
  Future<void> markLatestSeen(DropItem drop) async {
    final prefs = await SharedPreferences.getInstance();
    final ts = (drop.publishedAt ?? drop.createdAt).toUtc().toIso8601String();
    final existingTs = prefs.getString(_kLastDropTimestamp);
    final existingDt = existingTs != null ? DateTime.tryParse(existingTs) : null;
    final currentDt = (drop.publishedAt ?? drop.createdAt).toUtc();

    if (existingDt == null || currentDt.isAfter(existingDt)) {
      await prefs.setString(_kLastDropId, drop.id);
      await prefs.setString(_kLastDropTimestamp, ts);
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

