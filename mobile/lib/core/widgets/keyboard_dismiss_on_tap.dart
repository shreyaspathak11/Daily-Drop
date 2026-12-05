import 'package:flutter/material.dart';

import 'package:daily_drop/core/extensions/build_context_x.dart';

class KeyboardDismissOnTap extends StatelessWidget {
  const KeyboardDismissOnTap({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: context.hideKeyboard,
      child: child,
    );
  }
}
