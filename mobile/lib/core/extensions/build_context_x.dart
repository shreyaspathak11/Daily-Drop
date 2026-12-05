import 'package:flutter/material.dart';

extension BuildContextX on BuildContext {
  void hideKeyboard() => FocusScope.of(this).unfocus();

  ThemeData get theme => Theme.of(this);

  bool get isDarkMode => theme.brightness == Brightness.dark;

  void showSnackMessage(String message) {
    ScaffoldMessenger.of(this).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
