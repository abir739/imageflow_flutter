import 'package:flutter/material.dart';

/// Short message at the bottom of the screen. A new one replaces the one
/// that is showing, so messages never queue up.
void showMessage(
  BuildContext context,
  String title,
  String message, {
  Color? backgroundColor,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        backgroundColor: backgroundColor ?? const Color(0xFF1E1E2E),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(message, style: const TextStyle(color: Colors.white)),
          ],
        ),
      ),
    );
}
