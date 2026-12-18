import 'package:driftboard/data.dart';
import 'package:driftboard/signup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SignupCloud extends Cloud {
  SignupCloud() {
    uid = 'newuser';
  }
  Map identity = {};
  @override
  Future<Map> db(String path, [Map? patch]) async {
    if (path == 'identity/$uid') return identity;
    if (path == '') identity = {'handle': patch!['identity/$uid']['handle']};
    return {};
  }

  @override
  Future<dynamic> value(String path, [Map? patch]) async => switch (path) {
    'handles/taken' => 'someone',
    'handles/mia' => 'friend',
    'people/friend' => 'mia',
    _ => null,
  };
}

void main() {
  test('Most used installation only, sorted apps, no identifying suffix or background apps', () {
    final result = deviceList([
      Span('Music', 0, 32000, 'macOS · abcde'),
      Span('Code', 0, 44000, 'macOS · abcde'),
      Span('Chat', 0, 66000, 'macOS · fghij'),
      Span('Dock', 0, 999000, 'macOS · fghij'),
    ], {});
    expect(result.last['seconds'], 66);
    expect(result.first, {
      'platform': 'Mac',
      'seconds': 76,
      'apps': [
        {'app': 'Code'},
        {'app': 'Music'},
      ],
    });
    expect(deviceList([], {}), isEmpty);
  });
  testWidgets(
    'Choose a suggested username after a collision and search from onboarding',
    (t) async {
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      SharedPreferences.setMockInitialValues({});
      final log = Log(await SharedPreferences.getInstance(), SignupCloud());
      await t.pumpWidget(MaterialApp(home: Signup(log)));
      await t.enterText(find.byType(TextField), 'taken');
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      expect(find.textContaining('already taken'), findsOneWidget);
      await t.tap(find.byType(ActionChip).first);
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      expect(log.name, startsWith('quietorbit_'));
      expect(find.text('Skip for now'), findsOneWidget);
      await t.enterText(find.byType(TextField), '@Mia');
      await t.tap(find.text('Find profile'));
      await t.pumpAndSettle();
      expect(find.text('Send friend request'), findsOneWidget);
    },
  );
}
