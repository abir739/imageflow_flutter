import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Short, friendly date: "Today, 18:30", "Yesterday, 09:05", "Mar 4", or
/// "Mar 4, 2025" for another year.
String formatWhen(DateTime date, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  // Rounded hours, not inDays: a day with a clock change is 23 or 25 hours.
  final daysAgo = (today.difference(DateUtils.dateOnly(date)).inHours / 24)
      .round();
  final time = DateFormat.Hm().format(date);
  if (daysAgo == 0) return 'Today, $time';
  if (daysAgo == 1) return 'Yesterday, $time';
  if (date.year == today.year) return DateFormat('MMM d').format(date);
  return DateFormat('MMM d, y').format(date);
}
