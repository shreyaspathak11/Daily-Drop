import 'package:daily_drop/core/services/log_service.dart';

enum FailureType { server, local, auth, validation }

abstract class AppFailure implements Exception {
  AppFailure({
    required this.message,
    required this.type,
    this.statusCode,
    Object? error,
    StackTrace? stackTrace,
  }) {
    LogService.instance.error(
      '${type.name.toUpperCase()} failure: $message',
      error: error,
      stackTrace: stackTrace,
    );
  }

  final String message;
  final FailureType type;
  final int? statusCode;

  @override
  String toString() => message;
}

class ServerFailure extends AppFailure {
  ServerFailure(
    String message, {
    super.statusCode,
    super.error,
    super.stackTrace,
  }) : super(message: message, type: FailureType.server);
}

class LocalFailure extends AppFailure {
  LocalFailure(String message, {super.error, super.stackTrace})
      : super(message: message, type: FailureType.local);
}

class AuthFailure extends AppFailure {
  AuthFailure(String message, {super.error, super.stackTrace})
      : super(message: message, type: FailureType.auth);
}

class ValidationFailure extends AppFailure {
  ValidationFailure(String message, {super.error, super.stackTrace})
      : super(message: message, type: FailureType.validation);
}
