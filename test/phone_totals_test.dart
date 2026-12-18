import 'dart:convert';

import 'package:driftboard/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Store extends Cloud {
  Store() {
    uid = 'owner';
  }
  final writes = <String, Map>{};
  final days = <String, dynamic>{};
  final now = DateTime.now();
  @override
  Future<Map> db(String path, [Map? patch]) async {
    if (patch != null) {
      writes[path] = patch;
      if (path == 'profiles/owner/phoneDays/phone1') {
        days.addAll(patch.cast<String, dynamic>());
      }
      return {};
    }
    if (path == 'profiles/owner') {
      return {
        'phoneDays': {'phone1': Map.of(days)},
        'shareTopTen': true,
        'groups': {
          'group': {'share': true},
        },
      };
    }
    if (path == 'private/owner') {
      return {
        'desktop': {
          day(now): {
            'h0': [
              ['Code', 0, 60000, 'macOS · abcde'],
            ],
          },
        },
        'phone1': {
          day(now): {
            'h0': [
              ['Legacy', 0, 30000, 'iOS · phone (manual)'],
            ],
          },
        },
      };
    }
    return {};
  }
}

class PhoneLog extends Log {
  PhoneLog(super.prefs, super.cloud);
  @override
  String get platform => 'iOS';
  int measured = 1800;
  @override
  Future<Map<String, int>> thresholdDays() async => {
    day(DateTime.now()): measured,
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('iPhone writes only daily totals and keeps desktop detail across repeated sync', () async {
    SharedPreferences.setMockInitialValues({'device': 'phone1'});
    final db = Store();
    final phone = PhoneLog(await SharedPreferences.getInstance(), db);
    final d = day(db.now);
    final start = DateTime(
      db.now.year,
      db.now.month,
      db.now.day,
    ).millisecondsSinceEpoch;
    phone.rows.add(Span('Sensitive', start, start + 60000, phone.device));
    await phone.sync();
    expect(db.days[d], 1800);
    expect(phone.phoneTotal(d, allDevices: false), 1800);
    expect(db.writes.keys.any((path) => path.startsWith('private/')), false);
    expect(jsonEncode(db.writes), isNot(contains('Sensitive')));
    expect(jsonEncode(db.writes), isNot(contains('Legacy')));
    expect(jsonEncode(db.writes), isNot(contains('live/')));
    expect(db.writes['']!['leaders/owner']['seconds'], 1860);
    expect(db.writes['']!['friendStats/owner']['devices'].first, {
      'platform': 'iPhone',
      'aggregate': true,
      'seconds': 1800,
    });
    expect(db.writes['']!['details/group/owner']['rows'].single.first, 'Code');
    db.writes.clear();
    phone.measured = 900;
    await phone.sync();
    expect(db.writes.containsKey('profiles/owner/phoneDays/phone1'), false);
    expect(db.writes['']!['friendStats/owner']['seconds'], 1860);
    SharedPreferences.setMockInitialValues({'device': 'desktop'});
    final desktop = Log(await SharedPreferences.getInstance(), db);
    desktop.rows.add(Span('Code', start, start + 60000, desktop.device));
    await desktop.sync();
    expect(desktop.phoneTotal(d, allDevices: false), 0);
    expect(desktop.phoneTotal(d), 1800);
    expect(db.writes['']!['leaders/owner']['seconds'], 1860);
    expect(db.writes['']!['leaders/owner']['apps'].single['app'], 'Code');
    expect(db.writes['private/owner/desktop']![d]['h0'].single.first, 'Code');
  });
}
