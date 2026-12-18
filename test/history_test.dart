import 'package:driftboard/history.dart';
import 'package:driftboard/data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Import clips to date range and removes all duplicate intervals', () {
    final input = [Span('A', 0, 50000, 'Mac'), Span('B', 40000, 100000, 'Mac')];
    final existing = [Span('C', 30000, 40000, 'Mac')];
    final first = uncovered(input, existing, 10000, 90000);
    expect(total(first), 70);
    expect(uncovered(input, [...existing, ...first], 10000, 90000), isEmpty);
  });
  test('ActivityWatch ignores titles and non-window events', () {
    final data = parseHistory(
      '{"buckets":{"window":{"events":[{"timestamp":"2026-12-01T12:30:00Z","duration":60.5,"data":{"app":"Editor","title":"Private"}},{"data":{"status":"afk"}}]}}}',
      'Linux',
    );
    expect(data.single.app, 'Editor');
    expect(data.single.toJson().toString(), isNot(contains('Private')));
    expect(data.single.end - data.single.start, 60500);
  });
  test('CSV import splits across hours', () {
    final data = parseHistory(
      'app,start,end\nMusic,2026-12-01T12:55:00,2026-12-01T13:03:00',
      'iOS',
    );
    expect(data.single.split().map((r) => r.seconds), [300, 180]);
  });
}
