import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'data.dart';

const _job = 'dev.glassminute.driftboard.sync';
const _store = FlutterSecureStorage(
  mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  ),
);
bool get mobileJobs =>
    !kIsWeb &&
    [
      TargetPlatform.android,
      TargetPlatform.iOS,
    ].contains(defaultTargetPlatform);

String? _storedSession;
Future<void> remember(Log log) async {
  if (kIsWeb) return;
  final session = jsonEncode({
    'uid': log.uid,
    'refresh': log.cloud.refresh,
    'database': Cloud.url,
    if (log.cloud.paired) 'deviceAuth': log.cloud.uid,
  });
  if (session != _storedSession) {
    await _store.write(key: _job, value: session);
    _storedSession = session;
  }
  await log.prefs.setString('activeAccount', log.uid);
}

Future<Log?> restore(SharedPreferences prefs) async {
  if (kIsWeb || !prefs.containsKey('activeAccount')) return null;
  final raw = prefs.getString('firebaseConfig');
  if (raw == null) return null;
  Cloud.configure(raw);
  final data = await _store.read(key: _job);
  if (data == null) return null;
  final saved = jsonDecode(data);
  if (saved['database'] != Cloud.url) return null;
  if (prefs.getString('activeAccount') != saved['uid']) return null;
  _storedSession = data;
  final cloud = Cloud()
    ..uid = saved['deviceAuth'] ?? saved['uid']
    ..owner = saved['deviceAuth'] == null ? null : saved['uid']
    ..refresh = saved['refresh'];
  final log = Log(prefs, cloud);
  await log.load();
  return log;
}

Future<void> forget(Log log) async {
  if (log.phone) {
    await Log.screen.invokeMethod('detachShortcuts', log.monitorKey);
  }
  if (log.monitoring) {
    try {
      await Log.screen.invokeMethod('stop', log.monitorKey);
    } catch (_) {
      /* Account-scoped totals stay isolated. */
    }
    await log.prefs.remove('monitor-${log.monitorKey}');
  }
  _storedSession = null;
  log.tracking = false;
  await log.prefs.remove('activeAccount');
  if (mobileJobs) {
    try {
      await Workmanager().cancelByUniqueName(_job);
    } catch (_) {
      /* A worker with no active account returns immediately. */
    }
  }
  if (!kIsWeb) await _store.delete(key: _job);
}

Future<void> scheduleSync() async {
  if (!mobileJobs) return;
  await Workmanager().initialize(dispatcher);
  await Workmanager().registerPeriodicTask(
    _job,
    _job,
    frequency: const Duration(minutes: 15),
    initialDelay: const Duration(minutes: 15),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    constraints: Constraints(networkType: NetworkType.connected),
  );
}

@pragma('vm:entry-point')
void dispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final log = await restore(prefs);
      if (log == null) return true;
      final heartbeat = prefs.getInt('foregroundAt') ?? 0;
      if (DateTime.now().millisecondsSinceEpoch - heartbeat < 90000) {
        return true;
      }
      await log.cloud.renew();
      await prefs.reload();
      if (prefs.getString('activeAccount') != log.uid) return true;
      await log.collect();
      await prefs.reload();
      if (prefs.getString('activeAccount') != log.uid) return true;
      await log.sync();
      await prefs.setInt(
        'lastSync-${log.uid}',
        DateTime.now().millisecondsSinceEpoch,
      );
      return true;
    } catch (_) {
      return false;
    }
  });
}
