import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/presentation/common/format_when.dart';

void main() {
  final now = DateTime(2026, 12, 8, 18, 30);

  test('today and yesterday show the time', () {
    expect(formatWhen(DateTime(2026, 12, 8, 9, 5), now: now), 'Today, 09:05');
    expect(
      formatWhen(DateTime(2026, 12, 7, 23, 59), now: now),
      'Yesterday, 23:59',
    );
  });

  test('older dates show the day, and the year when it differs', () {
    expect(formatWhen(DateTime(2026, 3, 4, 12), now: now), 'Mar 4');
    expect(formatWhen(DateTime(2025, 12, 31, 12), now: now), 'Dec 31, 2025');
  });

  test('a day with a clock change still counts as one day', () {
    // Europe moves clocks back on Oct 25, 2026: that day has 25 hours.
    final morning = DateTime(2026, 10, 26, 8);
    expect(
      formatWhen(DateTime(2026, 10, 25, 1), now: morning),
      startsWith('Yesterday'),
    );
  });
}
