import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

enum LogLevel { debug, info, warning, error }

class LogService {
  LogService._();

  static final LogService instance = LogService._();
  static const String _tag = 'DailyDrop';

  void initialize() {
    FlutterError.onError = (FlutterErrorDetails details) {
      error(
        'Uncaught Flutter framework error',
        error: details.exception,
        stackTrace: details.stack,
      );
      FlutterError.presentError(details);
    };

    PlatformDispatcher.instance.onError = (Object err, StackTrace stack) {
      error(
        'Uncaught asynchronous platform error',
        error: err,
        stackTrace: stack,
      );
      return true;
    };
  }

  void debug(String message) => _emit(LogLevel.debug, message);

  void info(String message) => _emit(LogLevel.info, message);

  void warning(String message, {Object? error, StackTrace? stackTrace}) =>
      _emit(LogLevel.warning, message, error: error, stackTrace: stackTrace);

  void error(String message, {Object? error, StackTrace? stackTrace}) =>
      _emit(LogLevel.error, message, error: error, stackTrace: stackTrace);

  void _emit(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!kDebugMode && level == LogLevel.debug) return;

    final int numericLevel = switch (level) {
      LogLevel.debug => 500,
      LogLevel.info => 800,
      LogLevel.warning => 900,
      LogLevel.error => 1000,
    };

    developer.log(
      '[${level.name.toUpperCase()}] $message',
      name: _tag,
      level: numericLevel,
      error: error,
      stackTrace: stackTrace,
    );
  }
}
