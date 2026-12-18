import 'package:driftboard/data.dart';
import 'package:driftboard/profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Changing the limit preserves earlier goals and excludes today', () {
    final summary = rewardSummary(
      {
        '2026-12-10': 100,
        '2026-12-12': 14400,
        '2026-12-13': 3601,
        '2026-12-14': 3600,
        '2026-12-15': 60,
        '2026-12-16': 100,
      },
      {'2026-12-13': 3600},
      DateTime(2026, 12, 16),
    );
    expect(summary['wins'], 4);
    expect(summary['streak'], 2);
    expect((summary['grid'] as List).skip(85), [3, 0, 2, 1, 2, 3]);
    expect(levelFor(5), 2);
    expect(levelFor(6), 3);
    expect(levelFor(11), 3);
    expect(levelFor(12), 4);
  });
  test('Device icons are capped at five', () {
    final entries = deviceList([
      for (int i = 1; i <= 8; i++)
        Span('app$i', 0, i * 1000, 'android · abcde'),
    ], {});
    expect((entries.single['apps'] as List).map((a) => a['app']), [
      'app8',
      'app7',
      'app6',
      'app5',
      'app4',
    ]);
  });
}
