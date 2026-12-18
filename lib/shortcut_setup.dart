import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'visual.dart';

class ShortcutSetup extends StatefulWidget {
  final Log log;
  const ShortcutSetup(this.log, {super.key});
  @override
  State<ShortcutSetup> createState() => _ShortcutSetupState();
}

class _ShortcutSetupState extends State<ShortcutSetup>
    with WidgetsBindingObserver {
  final selected = <String>{}, matches = <String>{};
  Map<String, String?> catalog = {};
  String filter = '', problem = '';
  bool loading = true, scanned = false, saving = false, ready = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    await widget.log.shortcutDays();
    if (mounted) setState(() {});
  }

  Future<void> load() async {
    try {
      catalog = Map<String, String?>.from(
        jsonDecode(await rootBundle.loadString('assets/iphone_apps.json')),
      );
      await widget.log.shortcutDays();
      if (widget.log.shortcutState['names'] == null) {
        problem = 'Shortcuts actions require iOS 16 or later.';
      } else {
        selected.addAll(List<String>.from(widget.log.shortcutState['names']));
        ready = selected.isNotEmpty;
      }
    } catch (_) {
      problem = 'Could not load the app list. Reopen setup to retry.';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> scan() async {
    try {
      final schemes =
          await Log.screen.invokeListMethod<String>('shortcutMatches') ?? [];
      if (!mounted) return;
      setState(() {
        scanned = true;
        matches
          ..clear()
          ..addAll(catalog.keys.where((n) => schemes.contains(catalog[n])));
      });
    } catch (_) {
      notice('Could not check apps. You can still search the catalog.');
    }
  }

  void notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> save() async {
    setState(() => saving = true);
    try {
      final saved = await Log.screen.invokeMethod<bool>('configureShortcuts', {
        'owner': widget.log.monitorKey,
        'names': selected.toList(),
      });
      if (saved != true) throw StateError('Failed');
      await widget.log.shortcutDays();
      if (!mounted) return;
      if (selected.isEmpty) {
        Navigator.pop(context);
        return;
      }
      setState(() => ready = true);
    } catch (_) {
      notice('Could not save apps. Try again.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget guide() {
    final snapshot = widget.log.shortcutState;
    final closed = snapshot['closed'];
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        label('Connect your apps', 26),
        gap,
        label(
          'Create two personal automations per app in Apple Shortcuts. Selecting an app here only adds it to the Driftboard action picker.',
          15,
          muted,
        ),
        gap,
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [for (final name in selected) Chip(label: Text(name))],
        ),
        TextButton(
          onPressed: () => setState(() => ready = false),
          child: const Text('Edit selected apps'),
        ),
        for (final open in [true, false]) ...[
          glass(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label(open ? '1   Is Opened' : '2   Is Closed', 20, cyan),
                gap,
                label(
                  'Automation → + → App → Choose. Select one app, enable only “${open ? 'Is Opened' : 'Is Closed'}” and choose Run Immediately.',
                  14,
                ),
                gap,
                label(
                  'Choose a blank automation, search for Driftboard and add this action.',
                  14,
                  muted,
                ),
                const SizedBox(height: 6),
                label(
                  open ? 'Start Driftboard Session' : 'End Driftboard Session',
                  17,
                  cyan,
                ),
                const SizedBox(height: 6),
                label('Tap the App field, select the same app and save.', 14),
              ],
            ),
          ),
          gap,
        ],
        FilledButton.icon(
          onPressed: () async {
            if (await Log.screen.invokeMethod<bool>('openShortcuts') != true) {
              notice('Open Apple Shortcuts manually.');
            }
          },
          icon: const Icon(Icons.open_in_new),
          label: const Text('Open Shortcuts'),
        ),
        gap,
        label('Test the connection', 18),
        label(
          'Open a configured app for 10 seconds, then return here. Remove its automations in Shortcuts if you deselect it.',
          14,
          muted,
        ),
        gap,
        if (snapshot['active'] != null)
          label('Open event received · ${snapshot['active']}', 14, cyan),
        label(
          closed == null
              ? 'Waiting for a completed session'
              : 'Last session ended ${DateFormat.MMMd().add_jm().format(date(closed * 1000))}',
          15,
          closed == null ? amber : mint,
        ),
        TextButton(onPressed: refresh, child: const Text('Refresh status')),
        label(
          'Missed triggers and locks can affect estimates. Sessions over six hours are discarded. Only daily totals sync to Firebase on return or scheduled sync.',
          13,
          muted,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final items =
        catalog.keys.where((n) => n.toLowerCase().contains(filter)).toList()
          ..sort(
            (a, b) => matches.contains(a) == matches.contains(b)
                ? a.toLowerCase().compareTo(b.toLowerCase())
                : matches.contains(a)
                ? -1
                : 1,
          );
    return Scaffold(
      appBar: AppBar(title: const Text('Shortcuts')),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : problem.isNotEmpty
            ? Center(child: Text(problem))
            : ready
            ? guide()
            : Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    label('Choose apps', 25),
                    label(
                      'Search 500 apps. iOS lets us check 50 URL schemes locally. A match is a hint. Confirm each app in Shortcuts.',
                      14,
                      muted,
                    ),
                    TextButton.icon(
                      onPressed: scan,
                      icon: const Icon(Icons.radar),
                      label: Text(
                        scanned
                            ? '${matches.length} possible matches · Check again'
                            : 'Check this iPhone',
                      ),
                    ),
                    TextField(
                      onChanged: (v) =>
                          setState(() => filter = v.trim().toLowerCase()),
                      decoration: const InputDecoration(
                        hintText: 'Search apps',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                    Expanded(
                      child: items.isEmpty
                          ? const Center(child: Text('No matching apps'))
                          : ListView.builder(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              itemCount: items.length,
                              itemBuilder: (_, i) {
                                final name = items[i];
                                return CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(name),
                                  subtitle: matches.contains(name)
                                      ? label('Possible match', 12, mint)
                                      : null,
                                  value: selected.contains(name),
                                  onChanged: saving
                                      ? null
                                      : (on) => setState(() {
                                          if (on == true) {
                                            selected.add(name);
                                          } else {
                                            selected.remove(name);
                                          }
                                        }),
                                );
                              },
                            ),
                    ),
                    FilledButton(
                      onPressed:
                          saving ||
                              selected.isEmpty &&
                                  (widget.log.shortcutState['names'] as List? ??
                                          [])
                                      .isEmpty
                          ? null
                          : save,
                      child: Text(
                        selected.isEmpty
                            ? 'Save selection'
                            : 'Set up ${selected.length} selected',
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
