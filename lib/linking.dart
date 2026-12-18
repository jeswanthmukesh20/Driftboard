import 'dart:math';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'data.dart';
import 'visual.dart';

final pairingPattern = RegExp(
  r'^driftboard:1:([A-Za-z0-9_-]{16,128}):([A-Za-z0-9_-]{40})$',
);
const stamp = {'.sv': 'timestamp'};

class PairDesktop extends StatefulWidget {
  final Log log;
  const PairDesktop(this.log, {super.key});
  @override
  State<PairDesktop> createState() => _PairDesktopState();
}

class _PairDesktopState extends State<PairDesktop> {
  String? payload, problem, account;
  String? verification;
  String entered = '';
  final cloud = Cloud();
  final nonce = id() + id();
  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    try {
      final response = await http
          .post(
            Uri.https('identitytoolkit.googleapis.com', '/v1/accounts:signUp', {
              'key': Cloud.key,
            }),
            headers: {'Content-Type': 'application/json'},
            body: '{"returnSecureToken":true}',
          )
          .timeout(const Duration(seconds: 15));
      final json = jsonDecode(response.body);
      cloud
        ..uid = json['localId']
        ..refresh = json['refreshToken']
        ..token = json['idToken']
        ..expires = DateTime.now().add(const Duration(minutes: 50));
      final path = 'tickets/${cloud.uid}/$nonce';
      final until = DateTime.now().add(const Duration(minutes: 2));
      await cloud.db(path, {
        'start': stamp,
        'device': widget.log.prefs.getString('device'),
        'platform': widget.log.platform,
      });
      if (!mounted) return;
      setState(() => payload = 'driftboard:1:${cloud.uid}:$nonce');
      while (mounted && DateTime.now().isBefore(until)) {
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!mounted) return;
        final ticket = await cloud.db(path);
        if (ticket['owner'] is String) {
          cloud.owner = ticket['owner'];
          final grant = await cloud.db(cloud.grant);
          if (grant['nonce'] != nonce) break;
          if (mounted) {
            setState(() {
              account = grant['name'];
              verification = grant['verification'];
            });
          }
          return;
        }
      }
      if (mounted) {
        setState(
          () => problem = 'Code expired. Close and reopen to get another.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => problem = 'Couldn’t connect. Close and try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Link this computer'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (problem != null)
              Text(problem!)
            else if (account != null) ...[
              label('@$account', 22, mint),
              gap,
              const Text(
                'Enter the six digits shown on your phone. This computer will upload its usage and show its local dashboard. Use Google for full account access.',
              ),
              TextField(
                autofocus: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Phone confirmation code',
                ),
                onChanged: (v) => setState(() => entered = v),
              ),
            ] else if (payload == null)
              const CircularProgressIndicator()
            else ...[
              QrImageView(
                data: payload!,
                size: 238,
                backgroundColor: Colors.white,
                padding: const EdgeInsets.all(16),
              ),
              gap,
              label(nonce.substring(0, 6), 19, mint),
              gap,
              const Text(
                'On your phone, open Settings → Linked devices → Scan QR code. This code expires in two minutes. Never share it.',
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () async {
          if (account != null) {
            try {
              await cloud.db('', {cloud.grant: null});
            } catch (_) {}
          }
          if (context.mounted) Navigator.pop(context);
        },
        child: const Text('Cancel'),
      ),
      if (account != null)
        FilledButton(
          onPressed: entered.length == 6 && entered == verification
              ? () => Navigator.pop(context, cloud)
              : null,
          child: const Text('Link computer'),
        ),
    ],
  );
}

class LinkedDevices extends StatefulWidget {
  final Log log;
  const LinkedDevices(this.log, {super.key});
  @override
  State<LinkedDevices> createState() => _LinksState();
}

class _LinksState extends State<LinkedDevices> {
  Map links = {};
  bool busy = false;
  String? error;
  Cloud get db => widget.log.cloud;
  String get root => 'links/${db.uid}';
  @override
  void initState() {
    super.initState();
    run();
  }

  Future<void> run([Future<void> Function()? task]) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task?.call();
      links = await db.db(root);
    } catch (_) {
      error = 'Couldn’t update devices. Check your connection or request a fresh code.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> confirm(String title, String body, String button) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(button),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> scan() async {
    bool handled = false;
    final raw = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: const Text('Scan Driftboard QR')),
          body: MobileScanner(
            onDetect: (capture) {
              final value = capture.barcodes.firstOrNull?.rawValue;
              if (handled || value == null) return;
              handled = true;
              Navigator.pop(ctx, value);
            },
          ),
        ),
      ),
    );
    if (raw == null) return;
    final match = pairingPattern.firstMatch(raw);
    if (match == null) {
      error = 'This is not a Driftboard code.';
      return;
    }
    final key = match[1]!, nonce = match[2]!, path = 'tickets/$key/$nonce';
    final ticket = await db.db(path);
    if (!mounted ||
        !await confirm(
          'Link ${ticket['platform']}?',
          'Check that ${nonce.substring(0, 6)} matches your computer. Allow it to upload screen time and app usage to @${widget.log.name}?',
          'Link device',
        )) {
      return;
    }
    final verification = (100000 + Random.secure().nextInt(900000)).toString();
    await db.db('', {
      '$path/owner': db.uid,
      '$root/$key': {
        'device': ticket['device'],
        'verification': verification,
        'nonce': nonce,
        'name': widget.log.name,
        'platform': ticket['platform'],
        'at': stamp,
      },
    });
    if (mounted) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Finish on your computer'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              label(verification, 32, mint),
              gap,
              const Text(
                'Enter these digits only on your own computer. If you cancel there, check Linked devices and remove any unused entry.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Linked devices'),
      actions: [
        IconButton(
          onPressed: busy ? null : () => run(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        if (['android', 'iOS'].contains(widget.log.platform))
          FilledButton.icon(
            onPressed: busy ? null : () => run(scan),
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan QR code'),
          ),
        gap,
        label('Computers linked by QR', 18),
        gap,
        if (busy) const LinearProgressIndicator(),
        if (error != null) Text(error!, style: const TextStyle(color: pink)),
        if (!busy && links.isEmpty)
          const Text(
            'No linked computers. Google sign-ins are managed separately.',
          ),
        for (final e in links.entries)
          ListTile(
            leading: const Icon(Icons.laptop_mac),
            title: Text(
              '${e.value['platform']} · ${e.value['device'].substring(0, 5)}',
            ),
            subtitle: Text('Linked ${day(date(e.value['at']))}'),
            trailing: TextButton(
              onPressed: busy
                  ? null
                  : () => run(() async {
                      if (await confirm(
                        'Unlink computer?',
                        'Future uploads will stop. Previously synced activity stays in your reports.',
                        'Unlink',
                      )) {
                        await db.db('', {'$root/${e.key}': null});
                      }
                    }),
              child: const Text('Unlink'),
            ),
          ),
      ],
    ),
  );
}
