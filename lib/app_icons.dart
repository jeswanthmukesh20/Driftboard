import 'dart:convert';

import 'package:flutter/material.dart';

class AppIcon extends StatelessWidget {
  final String name;
  final String? encoded;
  final double size;
  const AppIcon(this.name, {this.encoded, this.size = 34, super.key});
  @override
  Widget build(BuildContext context) {
    final lower = name.toLowerCase();
    final symbol = switch (lower) {
      'safari' ||
      'chrome' ||
      'google chrome' ||
      'firefox' => Icons.language_rounded,
      'music' || 'spotify' => Icons.music_note_rounded,
      'youtube' || 'netflix' => Icons.play_arrow_rounded,
      'instagram' || 'camera' => Icons.camera_alt_rounded,
      'xcode' || 'cursor' || 'editor' || 'code' => Icons.code_rounded,
      'notes' => Icons.note_alt_rounded,
      'messages' || 'whatsapp' || 'telegram' => Icons.chat_bubble_rounded,
      'mail' || 'gmail' => Icons.mail_rounded,
      _ => Icons.apps_rounded,
    };
    final hue = (name.codeUnits.fold(0, (a, b) => 31 * a + b) % 360).toDouble();
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            HSVColor.fromAHSV(1, hue, .54, .91).toColor(),
            HSVColor.fromAHSV(1, (hue + 34) % 360, .81, .64).toColor(),
          ],
        ),
      ),
      child: Icon(symbol, size: size * .65, color: Colors.white),
    );
    Widget image = fallback;
    if (lower == 'driftboard') {
      image = Image.asset('assets/driftboard.png');
    } else if (encoded != null && encoded!.length <= 16384) {
      try {
        image = Image.memory(
          base64Decode(encoded!),
          cacheWidth: 64,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => fallback,
        );
      } on FormatException {
        image = fallback;
      }
    }
    return Semantics(
      label: name,
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * .23),
        child: SizedBox.square(dimension: size, child: image),
      ),
    );
  }
}

class AppStrip extends StatelessWidget {
  final List items;
  const AppStrip(this.items, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 7, bottom: 6),
    child: Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final entry in items.take(10))
          if (entry is Map && entry['app'] is String)
            AppIcon(entry['app'], encoded: entry['icon'] as String?, size: 26),
      ],
    ),
  );
}
