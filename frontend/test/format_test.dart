import 'package:flutter_test/flutter_test.dart';
import 'package:adaptfit/core/format.dart';

void main() {
  test('dates', () {
    expect(prettyDate('2026-12-19'), 'Sat 19 Dec');
    expect(shortDate('2026-01-05'), '5 Jan');
    expect(parseIso('nonsense'), isNull);
    expect(toIso(DateTime(2026, 3, 7)), '2026-03-07');
  });

  test('day names clamp to the week', () {
    expect(dayName(0), 'Monday');
    expect(dayName(6), 'Sunday');
    expect(dayName(99), 'Sunday');
    expect(dayShort(2), 'Wed');
  });

  test('durations and clock', () {
    expect(clock(75), '01:15');
    expect(clock(5), '00:05');
    expect(formatDuration(45), '45s');
    expect(formatDuration(120), '2 min');
    expect(formatDuration(150), '2 min 30s');
  });

  test('loads', () {
    expect(formatLoad(20), '20');
    expect(formatLoad(22.5), '22.5');
  });

  test('labels', () {
    expect(titleCase('push_horizontal'), 'Push horizontal');
    expect(patternLabel('push_horizontal'), 'Horizontal push');
    expect(patternLabel('mystery_pattern'), 'Mystery pattern');
    expect(modeLabel('hold_pain'), 'Holding after pain');
    expect(warningText('session_skipped_2'), contains('could not be built'));
    expect(initialsOf('alex@example.com'), 'AL');
  });

  test('monday is a Monday', () {
    expect(parseIso(mondayIso())!.weekday, DateTime.monday);
  });
}
