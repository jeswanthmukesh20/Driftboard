import 'package:driftboard/data.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AndroidLog extends Log {
  AndroidLog(super.prefs, super.cloud);
  @override
  String get platform => 'android';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(Log.channel, null));
  test(
    'Permission recovery replays missed history once after an empty cursor',
    () async {
      final now = DateTime.now();
      final end = now.millisecondsSinceEpoch - 1000;
      final start = end - 180000;
      SharedPreferences.setMockInitialValues({'cursor-test': end});
      final log = AndroidLog(
        await SharedPreferences.getInstance(),
        Cloud()..uid = 'test',
      );
      await log.load();
      var allowed = false;
      final queries = <int>[];
      messenger.setMockMethodCallHandler(Log.channel, (call) async {
        if (call.method != 'read') return null;
        if (!allowed) {
          throw PlatformException(
            code: 'permission',
            message: 'Access required',
          );
        }
        queries.add(call.arguments as int);
        return [
          ['Clock', start, end],
        ];
      });
      await log.collect();
      expect(log.needsUsageAccess, isTrue);
      allowed = true;
      await log.collect();
      expect(log.needsUsageAccess, isFalse);
      final midnight = DateTime(
        now.year,
        now.month,
        now.day,
      ).millisecondsSinceEpoch;
      expect(queries.first, lessThanOrEqualTo(midnight));
      final before = total(log.rows);
      await log.collect();
      expect(total(log.rows), before);
      if (start >= midnight) expect(before, 180);
    },
  );
}
