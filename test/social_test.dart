import 'package:driftboard/data.dart';
import 'package:driftboard/social.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SocialFixture extends Cloud {
  SocialFixture() {
    uid = 'alice';
  }
  bool accepted = false;
  @override
  Future<dynamic> value(String path, [Map? patch]) async =>
      path.split('/').last;
  @override
  Future<Map> db(String path, [Map? patch]) async {
    if (path == '') {
      expect(patch, {
        'requests/alice/bob': null,
        'requests/bob/alice': null,
        'friends/alice/bob': true,
        'friends/bob/alice': true,
      });
      accepted = true;
    }
    if (path == 'requests/alice' && !accepted) return {'bob': 'bob'};
    if (path == 'friends/alice' && accepted) return {'bob': true};
    if (path == 'friends/bob') {
      expect(accepted, true);
      return {'alice': true, 'chris': true};
    }
    if (path == 'friendStats/bob') {
      expect(accepted, true);
      return {
        'day': day(DateTime.now()),
        'seconds': 3600,
        'distraction': 120,
        'device': {
          'platform': 'Mac',
          'seconds': 3200,
          'apps': [
            {'app': 'Music'},
          ],
        },
      };
    }
    return {};
  }
}

void main() {
  testWidgets(
    'Incoming request unlocks profile and roster only after acceptance',
    (t) async {
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      SharedPreferences.setMockInitialValues({});
      final cloud = SocialFixture();
      final log = Log(await SharedPreferences.getInstance(), cloud)
        ..name = 'alice';
      await t.pumpWidget(MaterialApp(home: PeoplePage(log, 'alice')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('@bob'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.text('@bob'));
      await t.pumpAndSettle();
      expect(find.text('@chris'), findsNothing);
      expect(find.text('Decline'), findsOneWidget);
      expect(find.text('Mac'), findsNothing);
      await t.tap(find.text('Accept'));
      await t.pumpAndSettle();
      expect(find.text('Mac'), findsOneWidget);
      await t.scrollUntilVisible(
        find.text('@chris'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('@chris'));
      await t.pumpAndSettle();
      expect(find.text('Send friend request'), findsOneWidget);
      expect(find.text('Distractions'), findsNothing);
    },
  );
}
