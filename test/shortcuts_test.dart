import 'dart:convert';

import 'package:driftboard/data.dart';
import 'package:driftboard/shortcut_setup.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Phone extends Log {
  Phone(super.prefs, super.cloud);
  @override
  String get platform => 'iOS';
}

class CloudFixture extends Cloud {
  final writes = <String, Map>{};
  @override
  Future<Map> db(String path, [Map? patch]) async {
    if (patch != null) {
      writes[path] = patch;
    }
    return {};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('500 distinct apps with 50 scheme hints', () async {
    final Map catalog = jsonDecode(
      await rootBundle.loadString('assets/iphone_apps.json'),
    );
    expect(catalog.length, 500);
    expect(catalog.values.whereType<String>().toSet().length, 50);
  });
  testWidgets('Check and select a matching app, then sync just seconds', (
    t,
  ) async {
    t.view.physicalSize = const Size(375, 812);
    t.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({'device': 'iphone1'});
    final cloud = CloudFixture()..uid = 'account';
    final phone = Phone(await SharedPreferences.getInstance(), cloud);
    List names = [];
    final d = day(DateTime.now());
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(Log.screen, (
      call,
    ) async {
      if (call.method == 'shortcutMatches') return ['instagram'];
      if (call.method == 'configureShortcuts') {
        names = call.arguments['names'];
        return true;
      }
      return {
        'names': names,
        'days': {d: 115},
      };
    });
    await t.pumpWidget(MaterialApp(home: ShortcutSetup(phone)));
    await t.runAsync(() => rootBundle.loadString('assets/iphone_apps.json'));
    await t.pumpAndSettle();
    await t.tap(find.text('Check this iPhone'));
    await t.pumpAndSettle();
    expect(find.text('Possible match'), findsOneWidget);
    await t.tap(find.text('Instagram'));
    await t.pumpAndSettle();
    await t.tap(find.text('Set up 1 selected'));
    await t.pumpAndSettle();
    expect(names, ['Instagram']);
    expect(find.text('Start Driftboard Session'), findsOneWidget);
    await phone.syncPhone();
    expect(cloud.writes, {
      'profiles/account/phoneDays/iphone1': {d: 115},
    });
  });
}
