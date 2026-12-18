import 'package:driftboard/data.dart';
import 'package:driftboard/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Signed-in tracking has no pause setting', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final log = Log(prefs, Cloud()..uid = 'first');
    await log.load();
    expect(log.enabled, true);

    final restarted = Log(prefs, Cloud()..uid = 'first');
    await restarted.load();
    expect(restarted.tracking, true);
    final second = Log(prefs, Cloud()..uid = 'second');
    await second.load();
    expect(second.tracking, true);
  });
  testWidgets(
    'Current device is default, logo switches reports without exposing helpers',
    (tester) async {
      tester.view.physicalSize = const Size(1120, 730);
      tester.view.devicePixelRatio = 1;
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final log = Log(prefs, Cloud()..uid = 'first');
      await log.load();
      final now = DateTime.now();
      final t = DateTime(
        now.year,
        now.month,
        now.day,
        3,
      ).millisecondsSinceEpoch;
      final local = Span('Editor', t, t + 60000, log.device);
      log.rows.addAll([local, Span('Dock', t + 60000, t + 90000, log.device)]);
      log.remote = {
        'other': {
          day(now): {
            'h3': [
              Span('Podcasts', t, t + 120000, 'phone').toJson(),
              Span('com.android.systemui', t, t + 30000, 'phone').toJson(),
            ],
          },
        },
        prefs.getString('device'): {
          day(now): {
            'h3': [local.toJson()],
          },
        },
      };
      expect(total(log.report(day(now))), 180);
      await tester.pumpWidget(Drift(log));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Insights'));
      await tester.pumpAndSettle();
      expect(find.text('Editor'), findsOneWidget);
      expect(find.text('Podcasts'), findsNothing);
      expect(find.text('Dock'), findsNothing);
      await tester.tap(find.text('All devices'));
      await tester.pumpAndSettle();
      expect(find.text('Podcasts'), findsOneWidget);
      expect(find.text('com.android.systemui'), findsNothing);
      await tester.tap(find.text('This phone'));
      await tester.pumpAndSettle();
      expect(find.text('Podcasts'), findsNothing);
    },
  );
}
