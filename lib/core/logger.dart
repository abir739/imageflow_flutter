import 'package:flutter/foundation.dart';

/// Debug-only logging. Shows in `flutter run`, the IDE console and
/// `adb logcat` (tag "flutter"); silent in release builds.
void logDebug(String message, {Object? error, StackTrace? stackTrace}) {
  if (!kDebugMode) return;
  debugPrint('[ImageFlow] $message${error == null ? '' : ' | $error'}');
  if (stackTrace != null) debugPrint(stackTrace.toString());
}
