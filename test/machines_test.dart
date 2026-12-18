import 'package:driftboard/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Account extends Cloud {
  Account() {
    uid = 'owner';
  }
  final machines = <String, dynamic>{};
  @override
  Future<Map> db(String path, [Map? patch]) async {
    if (path == 'private/owner') {
      return {
        'oldMac': {
          '20261201': {
            'h1': [
              ['Code', 0, 60000, 'macOS · abcde (history)'],
            ],
          },
        },
      };
    }
    if (path == 'profiles/owner/machines') return Map.of(machines);
    if (path == 'profiles/owner/machines/oldMac') {
      machines['oldMac'] = patch;
      return {};
    }
    throw StateError(path);
  }
}

void main() {
  test(
    'Legacy Mac appears without usage today and keeps private name on refresh',
    () async {
      SharedPreferences.setMockInitialValues({'device': 'phone123'});
      final db = Account();
      final prefs = await SharedPreferences.getInstance();
      final phone = Log(prefs, db);
      await phone.refreshMachines();
      expect(phone.machineLabels.keys, ['phone123', 'oldMac']);
      expect(phone.machineLabels['oldMac'], 'macOS · abcde');
      await expectLater(phone.renameMachine('oldMac', '  '), throwsException);
      await phone.renameMachine('oldMac', ' Studio Mac ');
      final next = Log(prefs, db);
      await next.refreshMachines();
      final records = [
        Span('Code', 0, 60000, 'macOS · abcde (history)'),
        Span('Music', 60000, 80000, 'macOS · abcde'),
      ];
      expect(next.myDevices(records).single['name'], 'Studio Mac');
      expect(next.myDevices(records).single['seconds'], 80);
      expect(deviceList(records, {}).single.containsKey('name'), false);
    },
  );
}
