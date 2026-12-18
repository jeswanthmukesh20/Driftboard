import 'history.dart';

import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stub.dart' if (dart.library.io) 'desktop.dart';

String id() =>
    base64Url.encode(List.generate(15, (_) => Random.secure().nextInt(256)));
String day(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
DateTime date(int t) => DateTime.fromMillisecondsSinceEpoch(t);
String duration(int s) => s >= 3600
    ? '${s ~/ 3600}h ${s % 3600 ~/ 60}m'
    : s >= 60
    ? '${s ~/ 60}m'
    : '${s}s';
int total(Iterable<Span> rows) => rows.fold(0, (n, r) => n + r.seconds);

class Span {
  final String app, device;
  final int start, end;
  Span(this.app, this.start, this.end, this.device);
  int get seconds => (end - start) ~/ 1000;
  List toJson() => [app, start, end, device];
  Span.from(List v) : this(v[0], v[1], v[2], v[3]);
  Iterable<Span> split() sync* {
    var a = start;
    while (a < end) {
      final t = date(a);
      final b = min(
        end,
        a + 3600000 - (t.minute * 60000 + t.second * 1000 + t.millisecond),
      );
      yield Span(app, a, b, device);
      a = b;
    }
  }
}

class Cloud {
  static Map<String, dynamic> settings = {};
  static String get key =>
      settings['apiKey'] ?? const String.fromEnvironment('FIREBASE_API_KEY');
  static String get url =>
      settings['databaseURL'] ?? const String.fromEnvironment('DATABASE_URL');
  static String get domain =>
      settings['authDomain'] ?? 'demo-driftboard.firebaseapp.com';
  static void configure(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    for (final name in [
      'apiKey',
      'databaseURL',
      'authDomain',
      'projectId',
      'appId',
      'serverClientId',
    ]) {
      if (map[name] is! String || (map[name] as String).isEmpty) {
        throw FormatException(name);
      }
    }
    if (map.length != 6) throw const FormatException('Unexpected fields');
    if (!RegExp(
          r'^https://[a-z0-9-]+(?:\.[a-z0-9-]+)*\.(firebaseio\.com|firebasedatabase\.app)$',
        ).hasMatch(map['databaseURL']) ||
        !RegExp(r'^[a-z0-9-]+\.firebaseapp\.com$')
            .hasMatch(map['authDomain'])) {
      throw const FormatException('Firebase host');
    }
    settings = map;
  }

  static bool get ready => key.isNotEmpty && url.startsWith('https://');
  String uid = '', token = '', refresh = '';
  String? owner;
  String get grant => 'links/$owner/$uid';
  bool get paired => owner != null;
  DateTime expires = DateTime(0);
  Future<void> authenticate(String credential) async {
    refresh = credential;
    await renew();
  }

  Future<void> renew() async {
    final r = await http.post(
      Uri.parse('https://securetoken.googleapis.com/v1/token?key=$key'),
      body: {'grant_type': 'refresh_token', 'refresh_token': refresh},
    );
    if (r.statusCode != 200) throw Exception('Sign in again');
    final v = jsonDecode(r.body);
    if (uid.isNotEmpty && v['user_id'] != uid) {
      throw StateError('Sign in again');
    }
    uid = v['user_id'];
    token = v['id_token'];
    refresh = v['refresh_token'];
    expires = DateTime.now().add(const Duration(minutes: 50));
  }

  Future<Map> db(String path, [Map? patch]) async =>
      await value(path, patch) ?? {};
  Future<dynamic> value(String path, [Map? patch]) async {
    if (DateTime.now().isAfter(expires)) await renew();
    final uri = Uri.parse('$url/$path.json')
        .replace(queryParameters: {'auth': token});
    final r =
        await (patch == null
                ? http.get(uri)
                : http.patch(uri, body: jsonEncode(patch)))
            .timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) {
      throw Exception('Firebase request failed (${r.statusCode})');
    }
    return jsonDecode(r.body);
  }
}

class Log {
  final SharedPreferences prefs;
  final Cloud cloud;
  Log(this.prefs, this.cloud);
  String get uid => cloud.owner ?? cloud.uid;
  String get platform => kIsWeb ? 'Web' : defaultTargetPlatform.name;
  String get device =>
      "${platform == 'iOS' && !phone ? 'iPad' : platform} · ${prefs.getString("device")!.substring(0, 5)}";
  String get key => 'log-$uid';
  List<Span> rows = [];
  bool tracking = false, busy = false;
  String? trackingIssue;
  bool needsUsageAccess = false;
  bool get supported => ['android', 'macOS', 'linux'].contains(platform);
  bool get enabled => supported && uid.isNotEmpty;
  Future<void> collect() async {
    trackingIssue = null;
    needsUsageAccess = false;
    tracking = enabled;
    if (!tracking) return;
    try {
      await sample();
    } catch (e) {
      tracking = false;
      needsUsageAccess = e is PlatformException && e.code == "permission";
      trackingIssue = e is PlatformException
          ? e.message
          : 'Foreground tracking is unavailable. Check device permissions.';
    }
  }

  int? last;
  String? previous;
  static const channel = MethodChannel('drift/usage');
  Future<void> load() async {
    if (platform == 'iOS') {
      _phone = await screen.invokeMethod<bool>('isPhone') ?? true;
    }
    if (!prefs.containsKey('firstLaunch')) {
      await prefs.setInt('firstLaunch', DateTime.now().millisecondsSinceEpoch);
    }
    if (!prefs.containsKey('device')) await prefs.setString('device', id());
    if (uid.isEmpty) {
      categories = jsonDecode(prefs.getString('categories') ?? '{}');
    }
    tracking = enabled;
    rows = [
      for (final v in jsonDecode(prefs.getString(key) ?? '[]')) Span.from(v),
    ];
  }

  Future<void> save() async {
    final cutoff = DateTime.now()
        .subtract(const Duration(days: 35))
        .millisecondsSinceEpoch;
    rows.removeWhere((r) => r.end < cutoff);
    await prefs.setString(key, jsonEncode(rows));
  }

  Future<void> sample() async {
    if (!tracking || busy) return;
    busy = true;
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (platform == 'android') {
        // The background engine has a separate SharedPreferences cache.
        await prefs.reload();
        if (!enabled) return;
        rows = [
          for (final v in jsonDecode(prefs.getString(key) ?? '[]'))
            Span.from(v),
        ];
        // Android can expose events late. Replay a short overlap and recover
        // today's history if an earlier empty read advanced the cursor.
        final cursor = prefs.getInt('cursor-$uid');
        final t = date(now);
        final midnight = DateTime(
          t.year,
          t.month,
          t.day,
        ).millisecondsSinceEpoch;
        final earliest = now - 31 * 86400000;
        final recent = rows.any((r) => r.end > midnight && r.seconds > 0);
        final since = cursor == null
            ? earliest
            : max(earliest, min(cursor, recent ? now - 120000 : midnight));
        final list = await channel.invokeListMethod('read', since);
        final events = [
          for (final v in list!) Span(v[0], v[1], min<int>(now, v[2]), device),
        ];
        if (!tracking) return;
        rows.addAll(
          uncovered(
            events.where((e) => userApp(e.app)).toList(),
            rows,
            since,
            now,
          ),
        );
        await save();
        if (events.isNotEmpty || cursor != null) {
          await prefs.setInt('cursor-$uid', now);
        }
        if (!rows.any((r) => r.end > midnight && r.seconds > 0)) {
          trackingIssue = 'Android returned no foreground time today. Use another app for a minute, then return to retry.';
        }
        for (final app in events.map((r) => r.app).toSet()) {
          await resolveIcon(app);
        }
      } else {
        final String? app = platform == 'linux'
            ? await foreground()
            : await channel.invokeMethod<String>('read');
        if (last != null &&
            now > last! &&
            now - last! < 30000 &&
            previous != null) {
          final a = previous!;
          final start =
              rows.isNotEmpty && rows.last.end == last && rows.last.app == a
              ? rows.removeLast().start
              : last!;
          rows.add(Span(a, start, now, device));
          await save();
        }
        previous = app != null && userApp(app) ? app : null;
        last = now;
        if (previous != null) await resolveIcon(previous!);
      }
    } finally {
      busy = false;
    }
  }

  Map groups = {};
  Map categories = {};
  String category(String app) {
    if (categories.containsKey(app)) return categories[app];
    if (RegExp(
      r'instagram|youtube|tiktok|twitter|reddit|facebook|netflix|snapchat|shorts',
      caseSensitive: false,
    ).hasMatch(app)) {
      return 'Distraction';
    }
    if (RegExp(
      r'xcode|studio|code|cursor|terminal|notion|figma|docs',
      caseSensitive: false,
    ).hasMatch(app)) {
      return 'Focus';
    }
    return 'Other';
  }

  String categoryKey(String app) =>
      base64Url.encode(utf8.encode(app)).replaceAll('=', '');
  Map score(String who, List<Span> spans) => {
    'name': who,
    'seconds': total(spans) + phoneTotal(day(DateTime.now())),
    'distraction': total(spans.where((r) => category(r.app) == 'Distraction')),
  };
  Future<void> classify(String app, String value) async {
    if (uid.isNotEmpty) {
      await cloud.db('profiles/$uid/categories', {
        categoryKey(app): {'app': app, 'value': value},
      });
    }
    categories[app] = value;
    if (uid.isEmpty) {
      await prefs.setString('categories', jsonEncode(categories));
    }
  }

  bool public = false;
  bool consentPending = false;
  Map identity = {};
  String name = 'You';
  String get publicName => identity['handle'] ?? 'player_$uid';
  Map remote = {};
  String get deviceId => prefs.getString('device')!;
  Map machines = {};
  Map phoneDays = {};
  static const screen = MethodChannel('drift/screen');
  bool _phone = true;
  bool get phone => platform == 'iOS' && _phone;
  String get monitorKey => '$uid-$deviceId';
  bool get monitoring => phone && prefs.getBool('monitor-$monitorKey') == true;

  Future<Map<String, int>> thresholdDays() async {
    if (!monitoring) return {};
    final result = await screen.invokeMethod('totals', monitorKey);
    return result is Map ? Map<String, int>.from(result) : {};
  }

  Map shortcutState = {};
  Future<Map<String, int>> shortcutDays() async {
    if (!phone || uid.isEmpty) return {};
    try {
      final value = await screen.invokeMethod('shortcutState', monitorKey);
      if (value is Map) {
        shortcutState = value;
        return Map<String, int>.from(value['days'] ?? {});
      }
    } on MissingPluginException {
      return {};
    }
    return {};
  }

  Future<void> syncPhone() async {
    final days = <String, int>{};
    for (final r
        in rows.expand((row) => row.split()).where((r) => userApp(r.app))) {
      final d = day(date(r.start));
      days[d] = (days[d] ?? 0) + r.seconds;
    }
    for (final e in (await shortcutDays()).entries) {
      days[e.key] = max(days[e.key] ?? 0, e.value);
    }
    for (final e in (await thresholdDays()).entries) {
      days[e.key] = max(days[e.key] ?? 0, e.value);
    }
    final updates = <String, int>{};
    for (final e in days.entries) {
      if (e.value > 0 &&
          e.value <= 86400 &&
          e.value > (phoneDays[deviceId]?[e.key] ?? 0)) {
        updates[e.key] = e.value;
      }
    }
    if (updates.isNotEmpty) {
      await cloud.db('profiles/$uid/phoneDays/$deviceId', updates);
      phoneDays[deviceId] = <String, dynamic>{
        ...?phoneDays[deviceId],
        ...updates,
      };
    }
  }

  Map<String, int> phonesOn(String d, {bool allDevices = true}) => {
    for (final e in phoneDays.entries)
      if ((allDevices || e.key == deviceId) &&
          e.value[d] is int &&
          e.value[d] > 0)
        e.key: e.value[d],
  };
  int phoneTotal(String d, {bool allDevices = true}) =>
      phonesOn(d, allDevices: allDevices).values.fold(0, (a, b) => a + b);
  List<Map<String, dynamic>> withPhones(
    List<Map<String, dynamic>> detailed, {
    bool personal = false,
  }) {
    for (final e in phonesOn(day(DateTime.now())).entries) {
      detailed.add({
        'platform': 'iPhone',
        'seconds': e.value,
        'aggregate': true,
        if (personal) 'name': machineName(e.key, 'iPhone'),
      });
    }
    return detailed
      ..sort((a, b) => (b['seconds'] as int).compareTo(a['seconds']));
  }

  Future<void> refreshMachines() async {
    if (uid.isEmpty || cloud.paired) return;
    machines = await cloud.db('profiles/$uid/machines');
    remote = await cloud.db('private/$uid');
  }

  Map<String, String> get machineLabels {
    final labels = {deviceId: device};
    for (final entry in machines.entries) {
      if (entry.value['label'] is String) {
        labels[entry.key] = entry.value['label'];
      }
    }
    for (final key in remote.keys) {
      if (labels.containsKey(key)) continue;
      final days = remote[key] as Map;
      final rows = days.values
          .expand((hours) => (hours as Map).values)
          .whereType<List>()
          .where((hour) => hour.isNotEmpty);
      if (rows.isNotEmpty) {
        labels[key] = (rows.first.first[3] as String).replaceFirst(
          RegExp(r' \((manual|history)\)$'),
          '',
        );
      }
    }
    return labels;
  }

  String machineName(String key, String fallback) =>
      machines[key]?['name'] ?? fallback;

  Future<void> renameMachine(String key, String input) async {
    final name = input.trim();
    final label = machineLabels[key];
    if (uid.isEmpty ||
        cloud.paired ||
        label == null ||
        name.isEmpty ||
        name.runes.length > 40) {
      throw Exception('Choose a device name of 1–40 characters.');
    }
    final record = {'label': label, 'name': name};
    await cloud.db('profiles/$uid/machines/$key', record);
    machines[key] = record;
  }

  List<Map<String, dynamic>> myDevices(List<Span> spans) {
    final labels = machineLabels;
    return withPhones(
      deviceList(
        spans,
        icons,
        names: {
          for (final entry in labels.entries)
            entry.value: machineName(entry.key, entry.value),
        },
      ),
      personal: true,
    );
  }

  final Map<String, String> icons = {};
  int get editsLeft {
    final cutoff = DateTime.now()
        .subtract(const Duration(days: 30))
        .millisecondsSinceEpoch;
    return 3 - ['a', 'b', 'c'].where((k) => (identity[k] ?? 0) > cutoff).length;
  }

  Future<void> rename(String input) async {
    final handle = input.trim().toLowerCase();
    if (!RegExp(r'^[a-z][a-z0-9_]{2,23}$').hasMatch(handle) ||
        handle.startsWith('player_')) {
      throw Exception(
        'Use 3–24 letters, numbers or underscores. Start with a letter. The player_ prefix is reserved.',
      );
    }
    await profile();
    final old = identity['handle'];
    if (old == handle) return;
    if (editsLeft == 0) {
      throw Exception('Three changes used in the last 30 days.');
    }
    if (await cloud.value('handles/$handle') != null) {
      throw Exception('That username is already taken.');
    }
    try {
      await cloud.db('', {
        if (old != null) 'handles/$old': null,
        'handles/$handle': uid,
        'people/$uid': handle,
        'identity/$uid': {
          'handle': handle,
          'a': identity['b'] ?? 0,
          'b': identity['c'] ?? 0,
          'c': {'.sv': 'timestamp'},
        },
        if (public) 'leaders/$uid': null,
      });
    } catch (e) {
      if (await cloud.value('handles/$handle') != null) {
        throw Exception('That username is already taken.');
      }
      rethrow;
    }
    await profile();
  }

  Future<void> sharing(bool value) async {
    await cloud.db('', {
      'profiles/$uid/shareTopTen': value,
      'profiles/$uid/public': false,
      'global/${day(DateTime.now())}/$uid': null,
      if (!value) 'leaders/$uid': null,
    });
    public = value;
    consentPending = false;
  }

  String mood = '';
  String? photo;
  Map goals = {};
  Map achievements = {};
  int get goal => goalFor(goals, day(DateTime.now()));
  Future<void> profile() async {
    final p = await cloud.db('profiles/$uid');
    phoneDays = p['phoneDays'] ?? {};
    machines = p['machines'] ?? {};
    mood = p['mood'] ?? '';
    photo = p['photo'];
    goals = p['goals'] ?? {};
    identity = await cloud.db('identity/$uid');
    name = displayName(publicName);
    categories = {
      for (final item in (p['categories'] ?? {}).values)
        item['app']: item['value'],
    };
    groups = p['groups'] ?? {};
    public = p['shareTopTen'] == true;
    consentPending = p['shareTopTen'] == null;
  }

  final _missed = <String, DateTime>{};
  Future<void> resolveIcon(String app) async {
    if (icons.containsKey(app) || app.length > 160 || !userApp(app)) return;
    final missed = _missed[app];
    if (missed != null && DateTime.now().difference(missed).inMinutes < 5) {
      return;
    }
    _missed[app] = DateTime.now();
    try {
      final bytes = platform == 'linux'
          ? await linuxIcon(app)
          : ['android', 'macOS'].contains(platform)
          ? await channel.invokeMethod<Uint8List>('icon', app)
          : null;
      if (bytes != null && bytes.isNotEmpty && bytes.length <= 12288) {
        icons[app] = base64Encode(bytes);
      }
    } on Exception {
      // A missing launcher icon must never prevent activity sync.
    }
  }

  Future<void> syncIcons() async {
    final stored = await cloud.db('icons/$uid');
    icons.addAll({
      for (final item in stored.values)
        if (item is Map && item['app'] is String && item['icon'] is String)
          item['app'] as String: item['icon'] as String,
    });
    final patch = <String, dynamic>{};
    if (phone) return;
    for (final app in rows.reversed.map((r) => r.app).toSet().where(userApp)) {
      final id = categoryKey(app);
      if (stored.containsKey(id)) continue;
      await resolveIcon(app);
      if (icons.containsKey(app)) patch[id] = {'app': app, 'icon': icons[app]};
    }
    if (patch.isNotEmpty) await cloud.db('icons/$uid', patch);
  }

  Future<void> join(String code, String? title) async {
    if (groups.containsKey(code)) return;
    if (title != null) {
      await cloud.db('clubs/$code', {'title': title, 'owner': uid});
    }
    final club = await cloud.db('clubs/$code');
    if (club['title'] == null) throw Exception('Invalid invite');
    await cloud.db('members/$code', {uid: true});
    await cloud.db('profiles/$uid/groups', {
      code: {'title': club['title'], 'share': true},
    });
    await profile();
  }

  Future<void> pulse() async {
    if (phone) return;
    final today = day(DateTime.now());
    final slots = quarters(report(today, allDevices: false));
    await cloud.db('', {
      'live/$uid/${prefs.getString("device")}': {
        'day': today,
        'slots': slots.join(','),
        'at': {'.sv': 'timestamp'},
      },
    });
  }

  Future<void> sync() async {
    if (uid.isEmpty) return;
    if (!cloud.paired) {
      await profile();
      if (machines[deviceId]?['label'] != device) {
        await cloud.db('profiles/$uid/machines/$deviceId', {'label': device});
      }
    }
    if (phone) await syncPhone();
    final Map<String, dynamic> days = {};
    for (final r in (phone ? <Span>[] : rows).expand((r) => r.split())) {
      final t = date(r.start);
      final hours = days.putIfAbsent(day(t), () => <String, List>{});
      (hours['h${t.hour}'] ??= []).add(r.toJson());
    }
    final dev = prefs.getString('device');
    final changed = <String, dynamic>{};
    for (final d in days.keys) {
      if (jsonEncode(remote[dev]?[d]) != jsonEncode(days[d])) {
        changed[d] = days[d];
      }
    }
    if (changed.isNotEmpty) await cloud.db('private/$uid/$dev', changed);
    await pulse();
    if (cloud.paired) {
      remote[dev] = days;
      return;
    }
    remote = await cloud.db('private/$uid');
    final today = day(DateTime.now());
    await syncIcons();
    final totals = <String, int>{};
    // Keep old iPhone imports in totals, never re-publish their app details.
    for (final entry in remote.entries) {
      for (final d in entry.value.keys) {
        int legacy = 0;
        for (final hour in entry.value[d].values) {
          for (final row in hour) {
            final span = Span.from(row);
            if (!userApp(span.app)) continue;
            if (span.device.startsWith('iOS · ')) {
              legacy += span.seconds;
            } else {
              totals[d] = (totals[d] ?? 0) + span.seconds;
            }
          }
        }
        if (legacy > 0) {
          final values = phoneDays.putIfAbsent(
            entry.key,
            () => <String, dynamic>{},
          );
          values[d] = max<int>(legacy, values[d] ?? 0);
        }
      }
    }
    final current = report(today);
    final top = topApps(current, icons);
    final summary = score(name, current);
    for (final values in phoneDays.values) {
      for (final d in values.keys) {
        totals[d] = (totals[d] ?? 0) + (values[d] as int);
      }
    }
    achievements = rewardSummary(totals, goals, DateTime.now());
    final updates = <String, dynamic>{
      'people/$uid': publicName,
      'friendStats/$uid': {
        'devices': withPhones(deviceList(current, icons)),
        'mood': mood,
        'photo': ?photo,
        'rewards': achievements,
        ...summary,
        'day': today,
        if (top.isNotEmpty) 'apps': top,
      },
      'leaders/$uid': public
          ? {
              ...summary,
              'name': publicName,
              'day': today,
              if (top.isNotEmpty) 'apps': top,
            }
          : null,
    };
    for (final g in groups.keys) {
      updates['scores/$g/$today/$uid'] = {
        ...summary,
        if (groups[g]['share'] == true && top.isNotEmpty) 'apps': top,
      };
      updates['details/$g/$uid'] = groups[g]['share'] == true
          ? {
              'day': today,
              'rows': report(today).map((r) => r.toJson()).toList(),
            }
          : null;
    }
    await cloud.db('', updates);
  }

  List<Span> report(String d, {bool allDevices = true}) => [
    if (!phone)
      for (final r in rows.expand((r) => r.split()))
        if (day(date(r.start)) == d && userApp(r.app)) r,
    if (allDevices)
      for (final dev in remote.keys)
        if (dev != prefs.getString('device'))
          for (final list in (remote[dev][d] ?? {}).values)
            for (final v in list)
              if (!(v[3] as String).startsWith('iOS · ') && userApp(v[0]))
                Span.from(v),
  ];
}

bool userApp(String name) {
  const services = {
    'windowserver',
    'loginwindow',
    'dock',
    'systemuiserver',
    'control center',
    'notification center',
    'screensaverengine',
    'com.apple.loginwindow',
    'com.apple.dock',
    'com.apple.controlcenter',
    'com.apple.systemuiserver',
    'com.apple.notificationcenterui',
    'com.android.systemui',
    'com.google.android.apps.restore',
    'com.android.launcher3',
    'com.google.android.apps.nexuslauncher',
    'system ui',
    'pixel launcher',
    'gnome-shell',
    'plasmashell',
    'xfce4-panel',
    'xscreensaver',
    'kscreenlocker_greet',
    'xorg',
    'unknown',
  };
  return name.trim().isNotEmpty &&
      !services.contains(name.trim().toLowerCase());
}

// Competition ranking for descending scores. Zero usage has no rank.
List<int?> usageRanks(List<int> scores) {
  final ranks = <int?>[];
  for (final (i, value) in scores.indexed) {
    ranks.add(
      value <= 0
          ? null
          : i > 0 && value == scores[i - 1]
          ? ranks.last
          : i + 1,
    );
  }
  return ranks;
}

String displayName(String value) =>
    value.startsWith('player_') && value.length > 15
    ? 'player_${value.substring(7, 15)}'
    : value;
List<String> rankedApps(Iterable<Span> spans) {
  final sums = <String, int>{};
  for (final item in spans) {
    if (item.seconds > 0 && userApp(item.app)) {
      sums[item.app] = (sums[item.app] ?? 0) + item.end - item.start;
    }
  }
  return sums.keys.toList()..sort((a, b) {
    final cmp = sums[b]!.compareTo(sums[a]!);
    return cmp == 0 ? a.compareTo(b) : cmp;
  });
}

List<Map<String, String>> topApps(
  List<Span> spans,
  Map<String, String> icons,
) => [
  for (final app in rankedApps(spans).where((s) => s.length <= 200).take(10))
    {'app': app, if (icons.containsKey(app)) 'icon': icons[app]!},
];

// Only share platform labels. Each installation is ranked separately.
List<Map<String, dynamic>> deviceList(
  List<Span> spans,
  Map<String, String> icons, {
  Map<String, String> names = const {},
}) {
  final byDevice = <String, List<Span>>{};
  for (final span in spans) {
    if (span.seconds > 0 && userApp(span.app)) {
      final key = span.device.replaceFirst(
        RegExp(r' \((manual|history)\)$'),
        '',
      );
      (byDevice[key] ??= []).add(span);
    }
  }
  if (byDevice.isEmpty) return [];
  final devices = byDevice.keys.toList()
    ..sort((a, b) {
      final diff = total(byDevice[b]!).compareTo(total(byDevice[a]!));
      return diff == 0 ? a.compareTo(b) : diff;
    });
  return devices.map((winner) {
    final records = byDevice[winner]!;
    final platform = switch (winner.split(' · ').first.toLowerCase()) {
      'macos' || 'mac' => 'Mac',
      'android' => 'Android',
      'iphone' || 'ios' => 'iPhone',
      'ipad' => 'iPad',
      'linux' => 'Linux',
      _ => 'Other device',
    };
    return {
      'platform': platform,
      if (names.containsKey(winner)) 'name': names[winner],
      'seconds': total(records),
      'apps': topApps(records, icons).take(5).toList(),
    };
  }).toList();
}

int goalFor(Map goals, String date) {
  final dates =
      goals.keys.cast<String>().where((d) => d.compareTo(date) <= 0).toList()
        ..sort();
  return dates.isEmpty ? 14400 : goals[dates.last];
}

// Only completed local days with recorded usage count. Late uploads correct the result.
Map rewardSummary(Map<String, int> totals, Map goals, DateTime now) {
  final today = day(now);
  final hits = <String>{};
  final grid = <int>[];
  for (final entry in totals.entries) {
    if (entry.key.compareTo(today) < 0 &&
        entry.value > 0 &&
        entry.value <= goalFor(goals, entry.key)) {
      hits.add(entry.key);
    }
  }
  String ago(int n) => day(DateTime(now.year, now.month, now.day - n));
  int streak = 0;
  while (hits.contains(ago(streak + 1))) {
    streak++;
  }
  for (int i = 91; i > 0; i--) {
    final d = ago(i);
    final seconds = totals[d] ?? 0;
    grid.add(
      seconds <= 0
          ? 0
          : !hits.contains(d)
          ? 1
          : seconds <= goalFor(goals, d) * .75
          ? 3
          : 2,
    );
  }
  return {
    'wins': hits.length,
    'streak': streak,
    'grid': grid,
    'goal': goalFor(goals, today),
    'asOf': today,
  };
}

List<int> quarters(Iterable<Span> rows) {
  final values = List.filled(96, 0);
  for (final row in rows) {
    var cursor = row.start;
    while (cursor < row.end) {
      final t = date(cursor);
      final stop = min(
        row.end,
        cursor +
            900000 -
            (t.minute % 15 * 60000 + t.second * 1000 + t.millisecond),
      );
      values[t.hour * 4 + t.minute ~/ 15] += stop - cursor;
      cursor = stop;
    }
  }
  return values.map((ms) => ms ~/ 1000).toList();
}
