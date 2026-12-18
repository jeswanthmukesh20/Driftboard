import 'shortcut_setup.dart';
import 'linking.dart';
import 'quick.dart';
import 'profile.dart';
import 'signup.dart';
import 'social.dart';
import 'app_icons.dart';
import 'background.dart';
import 'device_switch.dart';
import 'desktop_ui.dart';
import 'history.dart';
import 'configure.dart';

import 'dart:convert';

import 'welcome.dart';
import 'google_native.dart' if (dart.library.js_interop) 'google_web.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'visual.dart';
import 'orbit.dart';
part 'feed.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString('firebaseConfig');
  if (raw == null) {
    runApp(Configure(start: main));
    return;
  }
  Cloud.configure(raw);
  Log? saved;
  try {
    saved = await restore(prefs);
  } catch (_) {
    /* Locked credential store. Allow interactive login. */
  }
  final log = saved ?? Log(prefs, Cloud());
  if (saved == null) await log.load();
  runApp(Drift(log));
  if (saved != null) unawaited(_schedule());
}

Future<void> _schedule() async {
  try {
    await scheduleSync();
  } catch (_) {
    debugPrint('System background scheduling unavailable');
  }
}

class Drift extends StatelessWidget {
  final Log log;
  const Drift(this.log, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Driftboard',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      fontFamily: 'InstrumentSans',
      navigationBarTheme: const NavigationBarThemeData(
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'InstrumentSans',
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        indicatorColor: Color(0xff154651),
      ),
      dividerTheme: const DividerThemeData(color: Colors.white12),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withAlpha(10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: cyan,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xff0b0e14),
    ),
    home: Home(log),
  );
}

class Home extends StatefulWidget {
  final Log log;
  const Home(this.log, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  DateTime due = DateTime.now().add(const Duration(minutes: 1));
  bool allDevices = false;
  bool inBackground = false;
  String loginState = 'checking';
  Future<void> configureStartup([bool? enable]) async {
    final state = await startup(log, enable: enable);
    if (mounted) setState(() => loginState = state);
  }

  void heartbeat() {
    if (mobileJobs && online) {
      unawaited(
        log.prefs.setInt(
          'foregroundAt',
          inBackground ? 0 : now.millisecondsSinceEpoch,
        ),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    inBackground =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached;
    heartbeat();
    if (state == AppLifecycleState.resumed &&
        working &&
        online &&
        log.platform == 'android') {
      retryOnResume = true;
    }
    if (state == AppLifecycleState.resumed &&
        !working &&
        (online || log.tracking)) {
      unawaited(run(sync));
    }
  }

  late Log log = widget.log;
  int tab = 4, offset = 0;

  bool retryOnResume = false;
  bool working = false;
  DateTime get nextSync => log.platform == 'android'
      ? now.add(const Duration(minutes: 2))
      : DateTime(now.year, now.month, now.day, now.hour + 1);

  String get syncStatus => log.needsUsageAccess
      ? 'Usage Access needed'
      : log.trackingIssue != null
      ? 'Tracking unavailable'
      : 'Synced ${DateFormat.Hm().format(now)}';
  String scope = 'friends', status = 'Local only';
  Map scores = {};
  int incoming = 0, friendCount = 0;
  bool settings = false;
  Future<void> inbox() async {
    friendCount = (await log.cloud.db('friends/$me')).length;
    incoming = (await log.cloud.db('requests/$me')).values
        .where((v) => v != me)
        .length;
  }

  Future<void> social([String? id]) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => PeoplePage(log, id ?? me)));
    if (mounted) {
      await run(() async {
        await inbox();
        if (tab == 1 || tab == 4) await rank();
      });
    }
  }

  Widget connections() => GestureDetector(
    onTap: () => social(),
    child: glass(
      Row(
        children: [
          const Icon(Icons.people_alt_rounded, color: mint, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label('My friends', 18),
                Text(
                  incoming == 0 ? 'Profiles & requests' : '$incoming waiting',
                  style: const TextStyle(color: mint),
                ),
              ],
            ),
          ),
          FilledButton.tonalIcon(
            onPressed: () => social(),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Invite'),
          ),
        ],
      ),
      hero: true,
    ),
  );

  late Timer timer;
  DateTime get now => DateTime.now();
  DateTime when(int i) => DateTime(now.year, now.month, now.day - i);
  List<Span> report(int i) => log.report(day(when(i)), allDevices: allDevices);
  bool get online => log.uid.isNotEmpty;
  String get me => log.uid;
  Map get groups => log.groups;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (online && log.prefs.getString('activeAccount') == log.uid) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          heartbeat();
          unawaited(configureStartup());
          unawaited(publishPanel(log));
          unawaited(run(sync));
        }
      });
    }
    timer = Timer.periodic(const Duration(seconds: 5), (t) async {
      if (mobileJobs && inBackground) return;
      if (t.tick % 6 == 0) {
        heartbeat();
      }
      if (online && now.isAfter(due) && !working) {
        await run(sync);
        return;
      }
      if (!working && online && log.platform == 'android' && t.tick % 6 == 0) {
        await log.collect();
        if (!mounted || working) return;
        if (log.trackingIssue != null) {
          setState(() => status = syncStatus);
        }
      } else if (log.tracking && log.platform != 'android') {
        try {
          await log.sample();
          unawaited(publishPanel(log));
          if (mounted) setState(() {});
        } catch (e) {
          log.tracking = false;
          message('$e');
        }
      }
      if (t.tick % 6 == 0 && !working && mounted) {
        unawaited(sendPulse());
        if (online && !log.cloud.paired && (tab == 1 || tab == 4)) {
          await run(rank);
        } else if (log.platform == 'android') {
          setState(() {});
        }
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer.cancel();
    super.dispose();
  }

  void message(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (working) return;
    setState(() => working = true);
    try {
      await action();
    } catch (e) {
      message(
        e is PlatformException
            ? e.message ?? e.code
            : e.toString().contains('https://')
            ? 'Network unavailable. Try sync again.'
            : '$e',
      );
    } finally {
      if (mounted) {
        setState(() => working = false);
        if (retryOnResume && online && !inBackground) {
          retryOnResume = false;
          unawaited(run(sync));
        }
      }
    }
  }

  Future<void> sync() async {
    due = now.add(const Duration(minutes: 2));
    await log.collect();
    await log.sync();
    unawaited(publishPanel(log));
    if (log.prefs.getString('activeAccount') == log.uid) await remember(log);
    if (online) {
      due = nextSync;
      status = syncStatus;
      if (log.cloud.paired) return;
      if (tab == 1 || tab == 4) await rank();
      await finishSignup();
      await inbox();
    }
  }

  Future<void> finishSignup() async {
    if (!mounted || !online) return;
    if (log.consentPending) {
      asking = true;
      try {
        await Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => Signup(log)));
        if (!mounted) return;
        await log.sync();
      } finally {
        asking = false;
      }
    }
    await offerSharing();
    if (!mounted ||
        !log.needsUsageAccess ||
        log.prefs.getBool('usagePrompt') == true) {
      return;
    }
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Connect Android screen time'),
        content: const Text(
          'Allow Usage Access for Driftboard to read foreground app history and sync your totals. Without it, this phone cannot update your friends’ rankings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Open Usage Access'),
          ),
        ],
      ),
    );
    await log.prefs.setBool('usagePrompt', true);
    if (open == true) await Log.channel.invokeMethod('settings');
  }

  static const disclosure =
      'Anyone signed in to Driftboard can see your username, daily screen time, distraction time and top 10 apps, ordered by usage. Exact session times stay off the global board. You can change this in Settings.';
  bool asking = false;
  Future<void> offerSharing() async {
    if (!mounted || !online || !log.consentPending || asking) return;
    setState(() => asking = true);
    try {
      final answer = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.emoji_events_rounded, color: mint, size: 38),
          title: const Text('Join the global leaderboard?'),
          content: const Text(disclosure),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Stay private'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Join leaderboard'),
            ),
          ],
        ),
      );
      if (answer != null) {
        await log.sharing(answer);
        if (answer) await log.sync();
        if (tab == 1 || tab == 4) await rank();
        if (mounted) setState(() {});
      }
    } finally {
      asking = false;
    }
  }

  Future<void> rank() async {
    scores = {};
    if (!online) return;
    final d = day(now);
    if (scope == 'global') {
      final entries = await log.cloud.db('leaders');
      scores = {
        for (final entry in entries.entries)
          if (entry.value['day'] == d) entry.key: entry.value,
      };
    } else if (scope == 'friends') {
      final friends = await log.cloud.db('friends/$me');
      final current = log.report(d);
      scores = {
        me: {
          ...log.score(log.name, current),
          'photo': log.photo,
          'apps': topApps(current, log.icons),
        },
      };
      await Future.wait(
        friends.keys.map((id) async {
          final stats = await log.cloud.db('friendStats/$id');
          if (stats['day'] == d) scores[id] = stats;
        }),
      );
    } else {
      scores = await log.cloud.db('scores/$scope/$d');
    }
  }

  Future<List<String>?> prompt(String title, List<String> fields) async {
    final values = List.filled(fields.length, '');
    return showDialog<List<String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < fields.length; i++)
                TextField(
                  autofocus: i == 0,

                  decoration: InputDecoration(labelText: fields[i]),
                  onChanged: (v) => values[i] = v,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (values.every((s) => s.trim().isNotEmpty)) {
                Navigator.pop(ctx, values);
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  bool sending = false;
  Future<void> sendPulse() async {
    if (sending || !online) return;
    sending = true;
    final current = log;
    try {
      if (current.cloud.paired) {
        final grant = await current.cloud.db(current.cloud.grant);
        if (grant.isEmpty) {
          if (mounted && log == current) await disconnect();
          return;
        }
      }
      if (log == current && current.phone) {
        final days = [
          ...(await current.thresholdDays()).entries,
          ...(await current.shortcutDays()).entries,
        ];
        if (!working &&
            days.any(
              (e) =>
                  e.value > (current.phoneDays[current.deviceId]?[e.key] ?? 0),
            )) {
          await run(sync);
        }
      } else if (log == current) {
        await current.pulse();
      }
    } catch (_) {
      /* Retry at the next interval. */
    } finally {
      sending = false;
    }
  }

  Future<void> disconnect() async {
    final old = log;
    await forget(old);
    await publishPanel(old, clear: true);
    final empty = Log(old.prefs, Cloud());
    await empty.load();
    if (mounted) {
      setState(() {
        log = empty;
        tab = 4;
        settings = false;
        status = 'Local only';
      });
    }
  }

  Future<void> pairDesktop() async {
    final client = await showDialog<Cloud>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PairDesktop(log),
    );
    if (client == null || !mounted) return;
    await run(() => activateSession(Log(log.prefs, client)));
  }

  Future<void> login() async {
    final data = jsonDecode(await googleSession());
    final next = Log(log.prefs, Cloud());
    await next.cloud.authenticate(data['refresh']);
    await activateSession(next);
  }

  Future<void> activateSession(Log next) async {
    await next.load();
    await next.collect();
    await next.sync();
    var persistent = true;
    try {
      await remember(next);
    } catch (_) {
      persistent = false;
    }
    if (persistent) await _schedule();
    if (!mounted) return;
    setState(() {
      log = next;
      scope = 'friends';
      scores = {};
      status = syncStatus;
      due = nextSync;
      offset = 0;
      tab = 4;
      allDevices = false;
    });
    heartbeat();
    if (persistent) unawaited(configureStartup());
    unawaited(publishPanel(log));
    if (!next.cloud.paired) {
      await run(() async {
        await finishSignup();
        await rank();
      });
    }
    if (!persistent) {
      message('Secure storage unavailable. Sign in again after quitting.');
    }
  }

  Future<void> manual() async {
    final v = await prompt('Log a session', [
      'App name',
      'Date (YYYY-MM-DD)',
      'Start (HH:mm)',
      'Minutes',
    ]);
    if (v == null) return;
    final t = DateFormat('yyyy-MM-dd HH:mm').parseStrict('${v[1]} ${v[2]}');
    final n = int.parse(v.last);
    final end = t.add(Duration(minutes: n));
    if (n <= 0 ||
        n > 1440 ||
        end.isAfter(now) ||
        now.difference(t).inDays >= 35) {
      throw Exception(
        'Choose a past session of up to 24 hours within 35 days.',
      );
    }
    log.rows.add(
      Span(
        v.first.trim(),
        t.millisecondsSinceEpoch,
        end.millisecondsSinceEpoch,
        '${log.device} (manual)',
      ),
    );
    await log.save();

    await sync();
  }

  Future<void> group(bool create) async {
    final v = await prompt(create ? 'Create a group' : 'Join a group', [
      create ? 'Group name' : 'Invite code',
    ]);
    if (v == null) return;
    final code = create ? id() : v.first.trim();
    if (!RegExp(r'^[a-zA-Z0-9_-]{20}$').hasMatch(code)) {
      throw Exception('Invalid invite code');
    }
    await log.join(code, create ? v.first.trim() : null);
    scope = code;
    await sync();
  }

  void changeScope(bool v) => setState(() => allDevices = v);
  Future<void> navigate(int i) => run(() async {
    settings = false;
    tab = i;
    if (i == 4) {
      scope = 'friends';
      offset = 0;
    }
    if (i == 2) await log.refreshMachines();
    if (i == 1 || i == 3) await inbox();
    if (i == 1 || i == 4) await rank();
  });

  Widget dashboard() {
    final history = [
      for (int i = 1; i <= 7; i++)
        total(report(i)) + log.phoneTotal(day(when(i)), allDevices: allDevices),
    ]..removeWhere((s) => s == 0);
    final sum = history.fold(0, (a, b) => a + b);
    final projection = history.isEmpty ? 0 : sum * 365 / history.length / 86400;
    final punch = [
      'Your thumbs deserve PTO.',
      'Your charger has filed for overtime.',
      'The grass outside misses you.',
      'At least your phone feels seen.',
      'One more reel and you qualify for a pension.',
      'Your sofa remembers your exact coordinates.',
      'Your screen has separation anxiety.',
    ][now.weekday - 1];
    final roast = history.isEmpty
        ? 'Come back tomorrow for your first roast. Your thumbs are on probation.'
        : '${duration(sum)} in ${history.length} previous active days. At that pace, ${projection.toStringAsFixed(1)} days a year disappear into the glass. That’s ${(projection * 10 / 365).toStringAsFixed(1)} years per decade. $punch';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!log.cloud.paired)
          DeviceSwitch(
            all: allDevices,
            platform: log.platform,
            onChanged: (v) => setState(() => allDevices = v),
          ),
        if (log.phone)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: screenHistory(),
          ),
        if (log.trackingIssue != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(log.trackingIssue!),
            trailing: TextButton(
              onPressed: () => setState(() => tab = 2),
              child: const Text('Devices'),
            ),
          ),
        Row(
          children: [
            IconButton(
              onPressed: offset < 30 ? () => setState(() => offset++) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Flexible(
              flex: 10,
              child: TextButton(
                onPressed: () => setState(() => offset = 0),
                child: label(
                  offset == 0
                      ? 'Today, ${DateFormat.MMMd().format(now)}'
                      : DateFormat.MMMEd().format(when(offset)),
                  15,
                ),
              ),
            ),
            IconButton(
              onPressed: offset > 0 ? () => setState(() => offset--) : null,
              icon: const Icon(Icons.chevron_right),
            ),
            const Spacer(),
            if (online)
              IconButton(
                onPressed: () => run(sync),
                icon: const Icon(Icons.refresh),
              ),
          ],
        ),
        gap,
        if (log.phone &&
            !allDevices &&
            log.phoneTotal(day(when(offset)), allDevices: false) == 0)
          glass(label('No iPhone sessions recorded for this day.', 16, muted))
        else
          Report(
            report(offset),
            allDevices ? 'Combined screen time' : 'Screen time on this device',
            roast,
            phoneTotals: log.phonesOn(
              day(when(offset)),
              allDevices: allDevices,
            ),
            icons: log.icons,
            category: log.category,
            edit: (app, value) => run(() async {
              if (log.cloud.paired) {
                message('Manage categories from your Google account.');
                return;
              }
              await log.classify(app, value);
              await sync();
            }),
            key: ValueKey((offset, allDevices)),
          ),
        gap,
        label(
          allDevices
              ? 'Concurrent devices count separately. Projections use up to 7 previous days with data.'
              : 'Projections use up to 7 previous days on this device.',
          13,
          muted,
        ),
        if (history.isNotEmpty) ...[
          gap,
          label(
            'Personal best this week  ·  ${duration(history.reduce((a, b) => a < b ? a : b))}',
            15,
            mint,
          ),
        ],
      ],
    );
  }

  Future<void> inspect(String uid, String name) async {
    List<Span> rows = [];
    if (uid == me) {
      rows = log.report(day(now));
    } else {
      final data = await log.cloud.db('details/$scope/$uid');
      if (data['day'] == day(now)) {
        rows = [for (final v in data['rows'] ?? []) Span.from(v)];
      }
    }
    if (rows.isEmpty) {
      message('No app details shared today');
      return;
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(name)),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Report(
              rows,
              'Today',
              '',
              icons: uid == me
                  ? log.icons
                  : {
                      for (final entry in scores[uid]?['apps'] ?? [])
                        if (entry['icon'] != null) entry['app']: entry['icon'],
                    },
            ),
          ),
        ),
      ),
    );
  }

  bool distractions = false;
  Widget board() {
    final metric = distractions ? 'distraction' : 'seconds';
    final values = scores;
    final ids = values.keys.toList()
      ..sort((a, b) => values[b][metric].compareTo(values[a][metric]) as int);
    final ranks = usageRanks([for (final id in ids) values[id][metric] as int]);
    final mine = ids.contains(me) ? ranks[ids.indexOf(me)] : null;
    final winner =
        ranks.isNotEmpty &&
        ranks.first == 1 &&
        (ranks.length == 1 || ranks[1] != 1);
    final detail = groups.containsKey(scope);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label('Today  ·  Highest time takes the crown', 15, muted),
        gap,
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('All apps')),
            ButtonSegment(value: true, label: Text('Distractions')),
          ],
          selected: {distractions},
          onSelectionChanged: (set) => setState(() => distractions = set.first),
        ),
        gap,
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final entry in {
              'friends': 'Friends',
              'global': 'Global',
              for (final g in groups.keys) g: groups[g]['title'],
            }.entries)
              ChoiceChip(
                label: Text(entry.value),
                selected: scope == entry.key,
                onSelected: (_) => run(() async {
                  scope = entry.key;
                  await rank();
                }),
              ),
          ],
        ),
        gap,
        if (ranks.length >= 3 &&
            ranks[1] == 2 &&
            ranks[2] == 3 &&
            (ranks.length == 3 || ranks[3] != 3)) ...[
          podium(ids, metric),
          gap,
        ],
        if (ids.contains(me)) ...[
          label(
            mine == null
                ? (distractions
                      ? 'No distraction time today'
                      : 'No screen time today')
                : 'Your position  #$mine of ${ids.length}',
            18,
            mint,
          ),
          gap,
        ],
        glass(
          Column(
            children: [
              if (ids.isEmpty)
                label(
                  online
                      ? 'No scores yet. Enable global sharing or invite a friend.'
                      : 'Sign in from Devices to compete.',
                ),
              for (int i = 0; i < ids.length; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: detail
                      ? () => run(() => inspect(ids[i], values[ids[i]]['name']))
                      : () => social(ids[i]),
                  leading: CircleAvatar(
                    backgroundColor: colors[i % 5].withAlpha(40),
                    child: label(
                      ranks[i]?.toString() ?? '–',
                      16,
                      colors[i % 5],
                    ),
                  ),
                  title: label(
                    displayName(values[ids[i]]['name']),
                    16,
                    ids[i] == me ? mint : Colors.white,
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (i == 0 && winner)
                        label('Chief Scroll Officer', 12, amber),
                      if (values[ids[i]]['apps'] is List)
                        AppStrip(values[ids[i]]['apps']),
                    ],
                  ),
                  trailing: label(duration(values[ids[i]][metric]), 15),
                ),
            ],
          ),
        ),
        gap,
        if (scope == 'friends') ...[
          connections(),
          gap,
          if (ids.length == 1)
            label(
              'Invite friends to compare today’s activity. Scores appear after their first sync today.',
              13,
              muted,
            ),
          gap,
        ],
        if (online && scope != 'friends') ...[
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => run(() => group(true)),
                child: const Text('Create group'),
              ),
              OutlinedButton(
                onPressed: () => run(() => group(false)),
                child: const Text('Join with code'),
              ),
              if (detail)
                TextButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: scope));
                    message('Invite copied. Anyone with it can join.');
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy invite'),
                ),
            ],
          ),
          gap,
          if (detail)
            TextButton(
              onPressed: () => run(() async {
                await log.cloud.db('', {
                  'details/$scope/${log.uid}': null,
                  'scores/$scope/${day(now)}/${log.uid}': null,
                  'profiles/${log.uid}/groups/$scope': null,
                  'members/$scope/${log.uid}': null,
                });
                scope = 'friends';
                await sync();
              }),
              child: const Text('Leave group'),
            ),
          if (detail)
            SwitchListTile(
              title: const Text('Share app timeline'),
              subtitle: const Text(
                'Today’s app names, devices and intervals with this group',
              ),
              value: groups[scope]['share'] == true,
              onChanged: (v) => run(() async {
                await log.cloud.db('profiles/${log.uid}/groups/$scope', {
                  'share': v,
                });
                await sync();
              }),
            ),
          label(
            'Joining shares your name, totals and today’s app timeline with everyone holding the invite who joins. You can turn off the timeline.',
            13,
            muted,
          ),
          gap,
        ],
      ],
    );
  }

  Future<void> importHistory(bool mac) async {
    final input = await selectHistory(log, mac);
    if (input == null || !mounted) return;
    final end = log.prefs.getInt('firstLaunch')!;
    final additions = uncovered(
      input,
      log.rows,
      now.subtract(const Duration(days: 31)).millisecondsSinceEpoch,
      end,
    );
    if (additions.isEmpty) {
      message('No new pre-install sessions in the last 31 days.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import previous activity?'),
        content: Text(
          '${duration(total(additions))} across ${additions.length} intervals from ${day(date(additions.first.start))} to ${day(date(additions.last.end))}. ${log.phone ? 'Only daily totals sync from iPhone.' : 'App names and times will sync to your account. Today’s activity follows your group sharing settings.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    log.rows.addAll(additions);
    await log.save();
    await sync();
    message('Imported ${duration(total(additions))} of previous activity');
  }

  Future<void> editMachine(String key, String current) async {
    var value = current;
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename device'),
        content: TextFormField(
          initialValue: current,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Device name',
            helperText: 'Only visible to you',
          ),
          onChanged: (text) => value = text,
          onFieldSubmitted: (text) => Navigator.pop(ctx, text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, value),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name != null && mounted) await run(() => log.renameMachine(key, name));
  }

  static const screenChannel = MethodChannel('drift/screen');
  late final screenAvailable = screenChannel.invokeMethod<bool>(
    'available',
    log.monitorKey,
  );
  Widget screenHistory() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        icon: const Icon(Icons.bolt_rounded, color: cyan),
        label: Text(
          (log.shortcutState['names'] as List?)?.isNotEmpty == true
              ? 'Manage Shortcuts'
              : 'Set up Shortcuts',
        ),
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ShortcutSetup(log)),
          );
          if (mounted) await run(sync);
        },
      ),
      FutureBuilder<bool?>(
        future: screenAvailable,
        builder: (context, snapshot) {
          if (snapshot.data == true) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FilledButton.icon(
                  onPressed: () => run(() async {
                    await screenChannel.invokeMethod('show', log.monitorKey);
                  }),
                  icon: const Icon(Icons.history),
                  label: const Text('View iPhone Screen Time'),
                ),
                TextButton.icon(
                  icon: Icon(
                    log.monitoring ? Icons.sync : Icons.timer_outlined,
                  ),
                  label: Text(
                    log.monitoring
                        ? 'Check daily total sync'
                        : 'Enable daily total sync',
                  ),
                  onPressed: () => run(() async {
                    if (await screenChannel.invokeMethod<bool>(
                          'enable',
                          log.monitorKey,
                        ) ==
                        true) {
                      await log.prefs.setBool(
                        'monitor-${log.monitorKey}',
                        true,
                      );
                      await sync();
                      message('Daily total monitoring scheduled');
                    }
                  }),
                ),
                label(
                  'App details stay on this iPhone. Estimated daily totals sync in 15-minute steps and count toward shared rankings. Updates may be delayed.',
                  14,
                  muted,
                ),
              ],
            );
          }
          return label(
            log.shortcutState['closed'] != null
                ? 'Shortcuts · Last session ended ${DateFormat.MMMd().add_jm().format(date(log.shortcutState['closed'] * 1000))}'
                : 'Shortcuts records selected apps after you create open and close automations. No earlier activity is imported.',
            14,
            muted,
          );
        },
      ),
    ],
  );

  Widget devices() => Column(
    children: [
      glass(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label('My devices', 21),
            for (final entry in log.machineLabels.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  [
                        'macos',
                        'linux',
                        'mac',
                      ].contains(entry.value.split(' · ').first.toLowerCase())
                      ? Icons.laptop_mac_rounded
                      : Icons.phone_iphone_rounded,
                  color: cyan,
                ),
                title: Text(log.machineName(entry.key, entry.value)),
                subtitle: Text(
                  entry.key == log.deviceId
                      ? 'This device · ${log.platform}'
                      : entry.value,
                ),
                trailing: online && !log.cloud.paired
                    ? IconButton(
                        tooltip: 'Rename device',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => editMachine(
                          entry.key,
                          log.machineName(entry.key, entry.value),
                        ),
                      )
                    : null,
              ),
            const Divider(),
            gap,
            label('This device', 17),
            gap,
            if (['macOS', 'linux', 'android'].contains(log.platform)) ...[
              label(
                log.platform == 'android'
                    ? 'Grant Usage Access to automatically import up to 31 days of retained foreground activity.'
                    : log.platform == 'macOS'
                    ? 'Close or press ⌘Q to keep tracking in the menu bar. Tracking pauses after 3 minutes idle. Exit completely from the menu bar to stop.'
                    : 'Close or press Ctrl+Q to minimize and keep tracking. X11 requires xdotool, xprop and xprintidle.',
                14,
                muted,
              ),
              if (log.platform == 'android')
                TextButton(
                  onPressed: () => Log.channel.invokeMethod('settings'),
                  child: const Text('Open Usage Access'),
                ),
              gap,
              Row(
                children: [
                  Icon(
                    log.tracking
                        ? Icons.check_circle_rounded
                        : Icons.info_outline_rounded,
                    color: log.tracking ? mint : muted,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: label(
                      log.tracking && log.trackingIssue == null
                          ? 'Foreground tracking active'
                          : log.trackingIssue ?? 'Checking access…',
                      14,
                      log.tracking ? mint : muted,
                    ),
                  ),
                ],
              ),
            ] else if (log.phone)
              screenHistory()
            else
              label(
                'Dashboard and manual logging on this platform.',
                15,
                muted,
              ),
            gap,
            label('Previous activity', 17),
            gap,
            label(
              'Bring in up to 31 days before your first launch from a CSV (app,start,end) or ActivityWatch JSON export for this device.',
              14,
              muted,
            ),
            if (log.platform == 'macOS') ...[
              gap,
              label(
                'If available, choose a readable copy of your Mac’s knowledgeC.db. Only app usage intervals are imported.',
                14,
                muted,
              ),
              TextButton.icon(
                onPressed: () => run(() => importHistory(true)),
                icon: const Icon(Icons.history),
                label: const Text('Choose Mac history database'),
              ),
            ],
            Wrap(
              spacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () => run(() => importHistory(false)),
                  icon: const Icon(Icons.file_open_outlined),
                  label: const Text('Import history'),
                ),
                OutlinedButton.icon(
                  onPressed: () => run(manual),
                  icon: const Icon(Icons.add),
                  label: const Text('Log a session'),
                ),
              ],
            ),
            gap,
            label(
              mobileJobs
                  ? 'Background sync is requested every 15 minutes. Your system controls background timing.'
                  : 'Friend intervals update every 30 seconds. Full reports sync hourly and on resume.',
              13,
              muted,
            ),
          ],
        ),
      ),
      gap,
    ],
  );
  Widget profilePage() {
    if (settings) return settingsPage();
    final current = log.report(day(now));
    return ProfileBody(
      log.name,
      {
        'photo': log.photo,
        'mood': log.mood,
        'seconds': total(current) + log.phoneTotal(day(now)),
        'apps': topApps(current, log.icons),
        'devices': log.myDevices(current),
        'day': day(now),
        'rewards': log.achievements,
      },
      friendCount,
      () => social(),
      action: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Badge(
            isLabelVisible: incoming > 0,
            label: Text('$incoming'),
            child: IconButton(
              tooltip: 'Invite',
              onPressed: () => social(),
              icon: const Icon(Icons.person_add_alt_1_rounded),
            ),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => setState(() => settings = true),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
    );
  }

  Future<void> editProfile(Map changes) async {
    await log.cloud.db('profiles/$me', changes);
    await sync();
  }

  Widget settingsPage() => Column(
    children: [
      Row(
        children: [
          IconButton(
            tooltip: 'Back to profile',
            onPressed: () => setState(() => settings = false),
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
          ),
          label('Settings', 22),
        ],
      ),
      gap,
      glass(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                portrait(log.name, log.photo),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      label('@${log.name}', 21),
                      label(status, 13, mint),
                    ],
                  ),
                ),
              ],
            ),
            gap,
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.devices_rounded),
              title: const Text('Linked devices'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => LinkedDevices(log)),
              ),
            ),
            if (['macOS', 'linux'].contains(log.platform))
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Start at login'),
                subtitle: Text(switch (loginState) {
                  'checking' => 'Checking login settings…',
                  'approval' => 'Allow Driftboard in System Settings → General → Login Items.',
                  'unavailable' =>
                    log.platform == 'macOS'
                        ? 'Install in Applications on macOS 13+ or add Driftboard to Login Items manually.'
                        : 'Could not access the startup folder.',
                  _ => 'Keep quick stats available after you sign in to your computer.',
                }),
                value: loginState == 'enabled',
                onChanged: (value) => run(() => configureStartup(value)),
              )
            else if (mobileJobs)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Background startup'),
                subtitle: Text(
                  log.platform == 'android'
                      ? 'Android reschedules background sync after restart. Usage Access is required for tracking.'
                      : 'iOS chooses when to run background sync. Open Driftboard after a force quit.',
                ),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Profile photo'),
              subtitle: const Text('Friends can see your photo and status.'),
              onTap: () => run(() async {
                final value = await pickPortrait();
                if (value != null) await editProfile({'photo': value});
              }),
              trailing: log.photo == null
                  ? const Icon(Icons.add_a_photo_outlined)
                  : IconButton(
                      tooltip: 'Remove photo',
                      onPressed: () => run(() => editProfile({'photo': null})),
                      icon: const Icon(Icons.delete_outline),
                    ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Status'),
              subtitle: Text(
                log.mood.isEmpty ? 'Set a short status' : log.mood,
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => run(() async {
                final value = await showDialog<String>(
                  context: context,
                  builder: (c) {
                    var text = log.mood;
                    return AlertDialog(
                      title: const Text('Your status'),
                      content: TextFormField(
                        initialValue: text,
                        maxLength: 60,
                        decoration: const InputDecoration(
                          hintText: '🎧 Focus mode',
                        ),
                        onChanged: (v) => text = v,
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(c, ''),
                          child: const Text('Clear'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(c, text.trim()),
                          child: const Text('Save'),
                        ),
                      ],
                    );
                  },
                );
                if (value != null) await editProfile({'mood': value});
              }),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Daily screen-time limit'),
              subtitle: Text(
                '${duration(log.goal)} · Changes apply from today',
              ),
              trailing: const Icon(Icons.timer_outlined),
              onTap: () => run(() async {
                final value = await prompt('Daily limit', ['Minutes (1–1440)']);
                if (value == null) return;
                final minutes = int.tryParse(value.single);
                if (minutes == null || minutes < 1 || minutes > 1440) {
                  throw Exception('Enter 1 to 1440 minutes.');
                }
                await editProfile({'goals/${day(now)}': minutes * 60});
              }),
            ),
            const Divider(color: Colors.white12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Username'),
              subtitle: Text(
                '${log.editsLeft} of 3 changes available in a rolling 30-day period.',
              ),
              trailing: IconButton(
                tooltip: 'Edit username',
                icon: const Icon(Icons.edit_rounded),
                onPressed: log.editsLeft == 0
                    ? null
                    : () => run(() async {
                        final input = await prompt('Change username', [
                          'Username',
                        ]);
                        if (input == null) return;
                        await log.rename(input.single);
                        await sync();
                        message('Username updated');
                      }),
              ),
            ),
            const Divider(color: Colors.white12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Global leaderboard'),
              subtitle: const Text(disclosure),
              value: log.public,
              onChanged: (v) => run(() async {
                await log.sharing(v);
                if (!v) scores.remove(log.uid);
                await sync();
              }),
            ),
            gap,
            ...[
              Wrap(
                spacing: 12,
                children: [
                  FilledButton(
                    onPressed: () => run(sync),
                    child: const Text('Sync now'),
                  ),
                  TextButton(
                    onPressed: () => run(() async {
                      await forget(log);
                      await publishPanel(log, clear: true);
                      log = Log(log.prefs, Cloud());
                      await log.load();
                      scores = {};
                      incoming = 0;
                      friendCount = 0;
                      settings = false;
                      scope = 'friends';
                      tab = 4;
                      status = 'Local only';
                    }),
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      gap,
    ],
  );
  @override
  Widget build(BuildContext context) {
    if (!online) {
      return Welcome(
        introduced: log.prefs.getBool('introduced') ?? false,
        login: login,
        pair: ['macOS', 'linux'].contains(log.platform) ? pairDesktop : null,
        finish: () async {
          await log.prefs.setBool('introduced', true);
        },
      );
    }
    if (log.cloud.paired) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Linked desktop'),
          actions: [
            TextButton(
              onPressed: () => run(() async {
                await log.cloud.db('', {log.cloud.grant: null});
                await disconnect();
              }),
              child: const Text('Unlink'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            label('This computer  ·  $status', 14, mint),
            gap,
            dashboard(),
          ],
        ),
      );
    }
    final wide = MediaQuery.sizeOf(context).width > 750;
    if (MediaQuery.sizeOf(context).width >= 900) {
      return desktopHome(
        tab,
        log.name,
        log.tracking ? "Tracking" : status,
        working && !asking,
        navigate,
        [dashboard, board, devices, profilePage, homeFeed][tab](),
      );
    }
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-.65, -.9),
            radius: 1.35,
            colors: [Color(0xff12282e), Color(0xff10151c), Color(0xff0b0e14)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1050),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(wide ? 32 : 18, 16, 18, 12),
                    child: Row(
                      children: [
                        emblem(35),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FittedBox(
                            alignment: Alignment.centerLeft,
                            fit: BoxFit.scaleDown,
                            child: label(
                              [
                                'Insights',
                                'Wall of Shame',
                                'Devices',
                                'Profile',
                                'Driftboard',
                              ][tab],
                              23,
                            ),
                          ),
                        ),
                        label(log.tracking ? '● Live' : status, 12, mint),
                        if (tab != 3)
                          IconButton(
                            onPressed: () => social(),
                            icon: const Icon(
                              Icons.person_add_alt_1_outlined,
                              color: cyan,
                            ),
                            tooltip: 'Friends',
                          ),
                      ],
                    ),
                  ),
                  if (working && !asking)
                    const LinearProgressIndicator(minHeight: 2),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 320),
                      child: ListView(
                        key: ValueKey(tab),
                        padding: EdgeInsets.symmetric(
                          horizontal: wide ? 32 : 16,
                          vertical: 12,
                        ),
                        children: [
                          [
                            dashboard,
                            board,
                            devices,
                            profilePage,
                            homeFeed,
                          ][tab](),
                          gap,
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(34),
                        child: NavigationBar(
                          height: 66,
                          backgroundColor: const Color(0xff191f27),
                          indicatorColor: const Color(0xff154651),
                          selectedIndex: const [4, 0, 1, 2, 3].indexOf(tab),
                          onDestinationSelected: (i) =>
                              navigate(const [4, 0, 1, 2, 3][i]),
                          destinations: [
                            for (final d in destinations)
                              NavigationDestination(
                                icon: Icon(d.$2),
                                label: d.$1,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
