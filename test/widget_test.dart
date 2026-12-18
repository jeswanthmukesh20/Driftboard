import 'package:driftboard/data.dart';
import 'package:driftboard/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Zero usage has no rank and ties share the same position', () {
    expect(usageRanks([0, 0]), [null, null]);
    expect(usageRanks([75, 75, 61, 50, 50, 0]), [1, 1, 3, 4, 4, null]);
  });
  test('App list excludes restore helpers and subsecond-only activity', () {
    expect(
      rankedApps([
        Span('com.google.android.apps.restore', 0, 30000, 'phone'),
        Span('Brief', 0, 450, 'phone'),
        Span('Clock', 0, 20000, 'phone'),
      ]),
      ['Clock'],
    );
  });
  test('Midnight and hour boundaries preserve duration', () {
    final start = DateTime(2026, 1, 1, 23, 53).millisecondsSinceEpoch;
    final rows = Span('A', start, start + 4200000, 'test').split().toList();
    expect(rows.map((s) => s.seconds), [420, 3600, 180]);
    expect(day(date(rows.last.start)), '2026-01-02');
  });
  test('Category corrections persist and change distraction score', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final model = Log(prefs, Cloud());
    await model.load();
    final spans = [
      Span('YouTube', 0, 120000, 'test'),
      Span('Xcode', 120000, 150000, 'test'),
    ];
    expect(model.score('Test', spans)['distraction'], 120);
    await model.classify('YouTube', 'Focus');
    final reloaded = Log(prefs, Cloud());
    await reloaded.load();
    expect(reloaded.score('Test', spans)['distraction'], 0);
    expect(reloaded.score('Test', spans)['seconds'], 150);
  });

  testWidgets('First run introduces the app before Google sign-in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({});
    final log = Log(await SharedPreferences.getInstance(), Cloud());
    await log.load();
    await tester.pumpWidget(Drift(log));
    await tester.pumpAndSettle();
    expect(find.text('Meet Driftboard'), findsOneWidget);
    for (final action in ['Next', 'Next', 'Get started']) {
      await tester.ensureVisible(find.text(action));
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
    }
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(log.prefs.getBool('introduced'), true);
    expect(log.tracking, false);
    await tester.tap(find.text('How Driftboard works'));
    await tester.pumpAndSettle();
    expect(find.text('Skip'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
  });
  testWidgets('Returning users see Google only', (tester) async {
    SharedPreferences.setMockInitialValues({'introduced': true});
    final log = Log(await SharedPreferences.getInstance(), Cloud());
    await log.load();
    await tester.pumpWidget(Drift(log));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('Desktop navigation and import tools at Mac launch size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1120, 730);
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({});
    final log = Log(
      await SharedPreferences.getInstance(),
      Cloud()..uid = 'fixture',
    );
    await log.load();
    final t = DateTime.now().millisecondsSinceEpoch;
    log.rows.add(Span('Editor', t - 60000, t, log.device));
    await tester.pumpWidget(Drift(log));
    await tester.pumpAndSettle();
    expect(find.text('Friend pulse'), findsOneWidget);
    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    expect(find.text('Daily rhythm'), findsOneWidget);
    await tester.tap(find.text('Devices'));
    await tester.pumpAndSettle();
    expect(find.text('Import history'), findsOneWidget);
    await tester.tap(find.text('Insights').last);
    await tester.pumpAndSettle();
    expect(find.text('App activity'), findsOneWidget);
  });
}
