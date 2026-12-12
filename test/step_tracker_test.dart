import 'package:flutter_test/flutter_test.dart';
import 'package:stepquest/step_tracker.dart';

void main() {
  test('First reading sets a baseline and duplicate readings add nothing', () {
    final first = applyReading(null, 10000, '2026-12-11');
    expect(first['total'], 0);
    final walked = applyReading(first, 10500, '2026-12-11');
    expect(walked['total'], 500);
    expect(applyReading(walked, 10500, '2026-12-11')['total'], 500);
  });
  test(
    'Sensor reset preserves earned steps without counting reboot values',
    () {
      final reset = applyReading(
        {'raw': 10500, 'total': 500, 'day': '2026-12-11'},
        12,
        '2026-12-11',
      );
      expect(reset['total'], 500);
      expect(applyReading(reset, 22, '2026-12-11')['total'], 510);
    },
  );
  test('New UTC day does not copy yesterday steps', () {
    expect(
      applyReading(
        {'raw': 2000, 'total': 500, 'day': '2026-12-11'},
        3000,
        '2026-12-12',
      )['total'],
      0,
    );
    expect(() => applyReading(null, -1, '2026-12-11'), throwsArgumentError);
  });
}
