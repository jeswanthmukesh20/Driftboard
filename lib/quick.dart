import 'package:flutter/services.dart';

import 'data.dart';
import 'stub.dart' if (dart.library.io) 'desktop.dart';

const panel = MethodChannel('drift/panel');

Map<String, dynamic> quickData(Log log, DateTime now) {
  final rows = log.report(day(now), allDevices: false);
  final hours = List.filled(24, 0);
  final sums = <String, int>{};
  for (final row in rows) {
    hours[date(row.start).hour] += row.seconds;
    sums[row.app] = (sums[row.app] ?? 0) + row.seconds;
  }
  final seconds = total(rows);
  final used = total(log.report(day(now))) + log.phoneTotal(day(now));
  return {
    'time': duration(seconds),
    'all': duration(used),
    'goal': duration(log.goal),
    'percent': (100 * used / log.goal).round(),
    'hours': hours,
    'focus': duration(total(rows.where((r) => log.category(r.app) == 'Focus'))),
    'apps': [
      for (final name in rankedApps(rows).take(3))
        '$name   ·   ${duration(sums[name]!)}',
    ],
  };
}

Future<void> publishPanel(Log log, {bool clear = false}) async {
  if (!['macOS', 'linux'].contains(log.platform)) return;
  try {
    await panel.invokeMethod(
      'stats',
      clear ? <String, dynamic>{} : quickData(log, DateTime.now()),
    );
  } on PlatformException catch (_) {
    return;
  } on MissingPluginException catch (_) {
    return;
  }
}

Future<String> startup(Log log, {bool? enable}) async {
  if (!['macOS', 'linux'].contains(log.platform)) return '';
  final first = !log.prefs.containsKey('startupConfigured');
  final request = enable ?? (first ? true : null);
  try {
    final result = log.platform == 'linux'
        ? await linuxStartup(request)
        : await panel.invokeMethod<String>('startup', request);
    if (result == 'enabled' || result == 'approval' || result == 'disabled') {
      await log.prefs.setBool('startupConfigured', true);
    }
    return result ?? 'unavailable';
  } catch (_) {
    return 'unavailable';
  }
}
