import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';

class Configure extends StatefulWidget {
  const Configure({super.key, required this.start});
  final VoidCallback start;

  @override
  State<Configure> createState() => _ConfigureState();
}

class _ConfigureState extends State<Configure> {
  String? error;
  Future<void> load() async {
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(
            label: 'Firebase JSON',
            extensions: ['json'],
            uniformTypeIdentifiers: ['public.json'],
            mimeTypes: ['application/json'],
          ),
        ],
      );
      if (file == null) return;
      if (await file.length() > 16384) throw const FormatException();
      final raw = await file.readAsString();
      Cloud.configure(raw);
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString('firebaseConfig', raw)) {
        throw StateError('Save failed');
      }
      if (mounted) widget.start();
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not load the file. Check the six fields in the README and try again.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xff146566)),
    home: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.asset('assets/driftboard.png', width: 84),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Connect Driftboard',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Choose your own Firebase client JSON to get started. Your screen time will sync to that project. Only use a project you trust. Never import a service account key.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: load,
                  icon: const Icon(Icons.folder_open),
                  label: const Text('Choose client JSON'),
                ),
                if (error != null)
                  Text(error!, style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
