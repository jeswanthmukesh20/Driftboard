import 'package:driftboard/main.dart';
import 'package:driftboard/intervals.dart';
import 'package:flutter/material.dart';
import 'package:driftboard/data.dart';
import 'package:driftboard/linking.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DesktopFixture extends Cloud {
  final writes = <String>[];
  @override
  Future<Map> db(String path, [Map? patch]) async {
    if (patch == null) throw StateError('Device attempted an account read');
    writes.addAll(path.isEmpty ? patch.keys.cast<String>() : [path]);
    return {};
  }
}

class IntervalFixture extends Cloud {
  int reads = 0;
  @override
  Future<Map> db(String path, [Map? patch]) async {
    reads++;
    return {
      'test': {
        'day': day(DateTime.now()),
        'at': DateTime.now().millisecondsSinceEpoch,
        'slots': List.filled(96, reads * 60).join(','),
      },
    };
  }
}

void main() {
  testWidgets('Desktop offers Google and QR after introduction', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'introduced': true});
    final log = Log(await SharedPreferences.getInstance(), Cloud());
    await log.load();
    await tester.pumpWidget(Drift(log));
    expect(find.text('Link with Google'), findsOneWidget);
    expect(find.text('Link with QR code'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  testWidgets('Friend interval refreshes while open', (tester) async {
    final db = IntervalFixture();
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: Intervals(db, 'someone'))),
    );
    await tester.pump();
    expect(find.text('1m'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    await tester.pump();
    expect(find.text('2m'), findsOneWidget);
  });
  test('Usage split into 15 minute intervals across hours', () {
    final start = DateTime(2026, 12, 17, 8, 59, 30).millisecondsSinceEpoch;
    final result = quarters([Span('Music', start, start + 1020000, 'test')]);
    expect(result.sublist(35, 38), [30, 900, 90]);
    expect(result.reduce((a, b) => a + b), 1020);
  });
  test('Only scoped Driftboard pairing codes are accepted', () {
    final code = 'driftboard:1:${id()}:${id()}${id()}';
    expect(pairingPattern.hasMatch(code), true);
    for (final other in [
      'https://example.org',
      code.substring(1),
      '$code/child',
      'drift:example',
    ]) {
      expect(pairingPattern.hasMatch(other), false);
    }
  });
  test(
    'Paired device only uploads local history and interval totals',
    () async {
      SharedPreferences.setMockInitialValues({});
      final cloud = DesktopFixture()
        ..uid = 'anon'
        ..owner = 'owner';
      final log = Log(await SharedPreferences.getInstance(), cloud);
      await log.load();
      final t = DateTime.now().millisecondsSinceEpoch;
      log.rows.add(Span('Music', t - 60000, t, log.device));
      await log.sync();
      final device = log.prefs.getString('device');
      expect(cloud.writes, ['private/owner/$device', 'live/owner/$device']);
    },
  );
}
