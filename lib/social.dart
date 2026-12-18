import 'intervals.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'profile.dart';
import 'data.dart';
import 'visual.dart';

enum Connection { request, accept, dismiss, remove }

Map<String, dynamic> relationship(String me, String other, Connection action) {
  if (me == other) throw ArgumentError('Choose another account');
  final patch = <String, dynamic>{};
  void pair(String key, Object? value) {
    patch['$key/$me/$other'] = value;
    patch['$key/$other/$me'] = value;
  }

  if (action != Connection.remove) {
    pair('requests', action == Connection.request ? me : null);
  }
  if (action == Connection.accept || action == Connection.remove) {
    pair('friends', action == Connection.accept ? true : null);
  }
  return patch;
}

class PeoplePage extends StatefulWidget {
  final Log log;
  final String id;
  const PeoplePage(this.log, this.id, {super.key});
  @override
  State<PeoplePage> createState() => _PeopleState();
}

class _PeopleState extends State<PeoplePage> {
  String get me => widget.log.uid;
  String get id => widget.id;
  Cloud get db => widget.log.cloud;
  bool get mine => id == me;
  final search = TextEditingController();
  Map names = {}, friends = {}, requests = {}, roster = {}, stats = {};
  bool busy = true;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load([Future<void> Function()? action]) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (action != null) await action();
      final f = await db.db('friends/$me');
      final r = await db.db('requests/$me');
      final access = mine || f.containsKey(id);
      final list = mine
          ? f
          : access
          ? await db.db('friends/$id')
          : {};
      final s = access ? await db.db('friendStats/$id') : {};
      final n = <String, String>{me: widget.log.name};
      await Future.wait(
        {id, ...list.keys, if (mine) ...r.keys}.where((v) => v != me).map((
          v,
        ) async {
          final name = await db.value('people/$v');
          if (name is String) n[v] = displayName(name);
        }),
      );
      if (!mounted) return;
      names = n;
      friends = f;
      requests = r;
      roster = list;
      stats = s;
    } catch (_) {
      error = 'Couldn’t refresh this profile. Check your connection or refresh to see if the request changed.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> open(String target) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PeoplePage(widget.log, target)),
    );
    if (mounted) await load();
  }

  Future<void> find() async {
    final text = search.text.trim().replaceFirst(RegExp(r'^@'), '');
    String? target;
    try {
      if (RegExp(r'^drift:[A-Za-z0-9_-]{1,128}$').hasMatch(text)) {
        target = text.substring(6);
      } else if (RegExp(r'^[a-zA-Z][a-zA-Z0-9_]{2,23}$').hasMatch(text)) {
        target = await db.value('handles/${text.toLowerCase()}');
      }
      if (!mounted) return;
      if (target != null && target != me) {
        await open(target);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            target == me
                ? 'That’s your profile.'
                : 'No match. Try a custom username or a drift: invite code.',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Search unavailable. Try again.')),
        );
      }
    }
  }

  Future<void> change(String v, Connection action) async {
    if (action == Connection.remove) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Remove @${names[v]}?'),
          content: const Text(
            'You’ll both lose access to each other’s friends list and private scores.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    await load(() async {
      await db.db('', relationship(me, v, action));
    });
  }

  Widget avatar(String v, double size) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        colors: [colors[v.hashCode % colors.length], const Color(0xff166778)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      border: Border.all(color: Colors.white38),
    ),
    child: label((names[v] ?? '?')[0].toUpperCase(), size * .41),
  );
  Widget person(String v) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: avatar(v, 42),
    title: Text(
      '@${names[v] ?? "Unavailable"}',
      overflow: TextOverflow.ellipsis,
    ),
    subtitle: Text(
      v == me
          ? 'You'
          : friends.containsKey(v)
          ? 'Friends'
          : requests[v] == me
          ? 'Request sent'
          : requests.containsKey(v)
          ? 'Wants to be friends'
          : 'View profile',
      style: const TextStyle(color: muted),
    ),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: () {
      if (ModalRoute.of(context)?.isCurrent == false) Navigator.pop(context);
      open(v);
    },
  );
  Widget section(String title, Iterable ids) => glass(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label('$title  ·  ${ids.length}', 16, mint),
        for (final v in ids) person(v),
        if (ids.isEmpty) ...[
          gap,
          label(
            'Your first friend gets a guaranteed podium finish.',
            14,
            muted,
          ),
        ],
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final connected = friends.containsKey(id);
    final sent = requests[id] == me;
    final received = !sent && requests.containsKey(id);

    return Scaffold(
      backgroundColor: const Color(0xff0b0e14),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(mine ? 'My friends' : 'Profile'),
        actions: [
          IconButton(
            onPressed: busy ? null : () => load(),
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-.7, -1),
            radius: 1.4,
            colors: [Color(0xff12282e), Color(0xff0b0e14)],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 860),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                if (busy)
                  const LinearProgressIndicator()
                else if (error != null)
                  label(error!, 15, pink)
                else if (!names.containsKey(id))
                  label('This account hasn’t synced a profile yet.')
                else ...[
                  if (!mine) ...[
                    if (connected) ...[Intervals(db, id), gap],
                    if (connected)
                      ProfileBody(
                        names[id],
                        stats,
                        roster.length,
                        () => showModalBottomSheet(
                          context: context,
                          builder: (_) => SafeArea(
                            child: SingleChildScrollView(
                              child: section('Friends', roster.keys),
                            ),
                          ),
                        ),
                      )
                    else
                      glass(
                        Column(
                          children: [
                            avatar(id, 72),
                            gap,
                            label('@${names[id]}', 22),
                          ],
                        ),
                        hero: true,
                      ),
                    gap,
                    if (connected)
                      TextButton(
                        onPressed: () => change(id, Connection.remove),
                        child: const Text('Remove friend'),
                      )
                    else if (sent)
                      OutlinedButton(
                        onPressed: () => change(id, Connection.dismiss),
                        child: const Text('Cancel request'),
                      )
                    else if (received)
                      Wrap(
                        spacing: 10,
                        children: [
                          FilledButton(
                            onPressed: () => change(id, Connection.accept),
                            child: const Text('Accept'),
                          ),
                          OutlinedButton(
                            onPressed: () => change(id, Connection.dismiss),
                            child: const Text('Decline'),
                          ),
                        ],
                      )
                    else
                      FilledButton.icon(
                        onPressed: () => change(id, Connection.request),
                        icon: const Icon(Icons.person_add_alt_1_rounded),
                        label: const Text('Send friend request'),
                      ),

                    gap,
                  ],
                  label(
                    'Accepted friends share photos, status, friends, goals, streaks, daily totals, 15-minute usage, top apps and device activity. Session times stay private here.',
                    13,
                    muted,
                  ),
                  gap,
                  if (mine) ...[
                    glass(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          label('Add a friend', 18),
                          gap,
                          TextField(
                            controller: search,
                            autocorrect: false,
                            onSubmitted: (_) => find(),
                            decoration: InputDecoration(
                              hintText: '@username or invite code',
                              border: const OutlineInputBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(18),
                                ),
                              ),
                              suffixIcon: IconButton(
                                tooltip: 'Find profile',
                                onPressed: find,
                                icon: const Icon(
                                  Icons.arrow_circle_right_rounded,
                                  color: mint,
                                ),
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: 'drift:$me'),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Invite copied. Your friend can paste it in Add a friend.',
                                    ),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.copy_rounded),
                            label: const Text('Copy my invite code'),
                          ),
                          label(
                            'Use a custom username or share your code. Opening an invite lets someone request to connect.',
                            12,
                            muted,
                          ),
                        ],
                      ),
                    ),
                    gap,
                    if (requests.isNotEmpty) ...[
                      section('Requests', requests.keys),
                      gap,
                    ],
                  ],
                  if (mine || connected) section('Friends', roster.keys),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
