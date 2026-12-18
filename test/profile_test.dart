import 'package:driftboard/app_icons.dart';
import 'package:driftboard/data.dart';
import 'package:driftboard/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Fixture extends Cloud {
  Fixture() {
    uid = 'fixture';
  }
  bool? consent;
  final entries = <String, dynamic>{};
  @override
  Future<Map> db(String path, [Map? patch]) async {
    if (path == 'identity/$uid') return {'handle': 'fixture'};
    if (path == 'profiles/$uid') return {'shareTopTen': consent};
    if (path == 'leaders') return entries;
    if (path == '' && patch != null) {
      if (patch.containsKey('profiles/$uid/shareTopTen')) {
        consent = patch['profiles/$uid/shareTopTen'];
      }
      if (patch.containsKey('leaders/$uid')) {
        if (patch['leaders/$uid'] == null) {
          entries.remove(uid);
        } else {
          entries[uid] = patch['leaders/$uid'];
        }
      }
    }
    return {};
  }
}

void main() {
  test('Top ten use summed intervals in descending order and no timeline', () {
    final rows = [
      for (int i = 1; i <= 14; i++) Span('App$i', 0, i * 1000, 'Mac'),
      Span('App1', 0, 20000, 'phone'),
      Span('System UI', 0, 80000, 'phone'),
    ];
    final top = topApps(rows, {'App1': 'icon'});
    expect(top.length, 10);
    expect(top.first, {'app': 'App1', 'icon': 'icon'});
    expect(top[1], {'app': 'App14'});
    expect(top.last, {'app': 'App6'});
  });
  test(
    'Rolling 30-day change counter expires only the oldest change',
    () async {
      SharedPreferences.setMockInitialValues({});
      final log = Log(await SharedPreferences.getInstance(), Fixture());
      final now = DateTime.now().millisecondsSinceEpoch;
      log.identity = {
        'a': now - 31 * 86400000,
        'b': now - 20 * 86400000,
        'c': now - 1000,
      };
      expect(log.editsLeft, 1);
      log.identity['a'] = now - 29 * 86400000;
      expect(log.editsLeft, 0);
    },
  );
  testWidgets(
    'Opt-in is explicit, Profile can withdraw and Devices has no tracking switch',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      SharedPreferences.setMockInitialValues({});
      final cloud = Fixture();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        Log.channel,
        (call) async => call.method == "read" ? [] : null,
      );
      final log = Log(await SharedPreferences.getInstance(), cloud);
      await log.load();
      final n = DateTime.now();
      final start = DateTime(n.year, n.month, n.day, 1).millisecondsSinceEpoch;
      log.rows.add(Span('Music', start, start + 60000, log.device));
      await log.save();
      await tester.pumpWidget(Drift(log));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip for now'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Anyone signed in'), findsOneWidget);
      expect(cloud.entries, isEmpty);
      await tester.tap(find.text('Join leaderboard'));
      await tester.pumpAndSettle();
      expect(cloud.consent, true);
      expect(cloud.entries['fixture']['apps'], [
        {'app': 'Music'},
      ]);
      await tester.tap(find.text('Rankings'));
      await tester.pumpAndSettle();
      expect(find.byType(AppStrip), findsOneWidget);
      expect(find.text('Music'), findsNothing);
      await tester.tap(find.text('Devices'));
      await tester.pumpAndSettle();
      expect(find.byType(SwitchListTile), findsNothing);
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Global leaderboard'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Global leaderboard'));
      await tester.pumpAndSettle();
      expect(cloud.consent, false);
      expect(cloud.entries, isEmpty);
    },
  );
}
