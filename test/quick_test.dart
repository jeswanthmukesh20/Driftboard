import 'package:driftboard/data.dart';
import 'package:driftboard/quick.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Panel separates device hours and synced goal, filtering background services', () async {
    SharedPreferences.setMockInitialValues({});
    final log = Log(
      await SharedPreferences.getInstance(),
      Cloud()..uid = 'sample',
    );
    await log.load();
    final time = DateTime(2026, 12, 17, 9, 30);
    final t = time.millisecondsSinceEpoch;
    log.rows.addAll([
      Span('Xcode', t, t + 3600000, log.device),
      Span('Dock', t, t + 100000, log.device),
    ]);
    log.remote = {
      'other': {
        day(time): {
          'h9': [Span('Video', t, t + 3600000, 'Phone').toJson()],
        },
      },
    };
    final stats = quickData(log, time);
    expect(stats['hours'].sublist(9, 11), [1800, 1800]);
    expect(stats['percent'], 50);
    expect(stats['apps'], ['Xcode   ·   1h 0m']);
    expect(stats['focus'], '1h 0m');
  });
  test('Register on first login only and respect disabling startup', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(panel, null);
    });
    final requests = [];
    messenger.setMockMethodCallHandler(panel, (call) async {
      requests.add(call.arguments);
      return call.arguments == true ? 'enabled' : 'disabled';
    });
    SharedPreferences.setMockInitialValues({});
    final log = Log(
      await SharedPreferences.getInstance(),
      Cloud()..uid = 'sample',
    );
    await startup(log);
    await startup(log, enable: false);
    await startup(log);
    expect(requests, [true, false, null]);
  });
}
