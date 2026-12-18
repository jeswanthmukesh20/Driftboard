import 'dart:convert';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app_icons.dart';
import 'data.dart';
import 'visual.dart';

Future<String?> pickPortrait() async {
  final f = await openFile(
    acceptedTypeGroups: [
      const XTypeGroup(
        label: 'Photo',
        extensions: ['jpg', 'jpeg', 'png'],
        uniformTypeIdentifiers: ['public.jpeg', 'public.png'],
        mimeTypes: ['image/jpeg', 'image/png'],
      ),
    ],
  );
  if (f == null) return null;
  if (await f.length() > 12000000) {
    throw Exception('Choose a photo under 12 MB.');
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(await f.readAsBytes());
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width * descriptor.height > 50000000 ||
          descriptor.width > descriptor.height * 12 ||
          descriptor.height > descriptor.width * 12) {
        throw Exception('Choose a smaller photo.');
      }
      final codec = await descriptor.instantiateCodec(
        targetWidth: descriptor.width <= descriptor.height ? 112 : null,
        targetHeight: descriptor.height < descriptor.width ? 112 : null,
      );
      try {
        final img = (await codec.getNextFrame()).image;
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawImage(
          img,
          Offset((112 - img.width) / 2, (112 - img.height) / 2),
          Paint(),
        );
        final picture = recorder.endRecording();
        final thumb = await picture.toImage(112, 112);
        final bytes = await thumb.toByteData(format: ui.ImageByteFormat.png);
        thumb.dispose();
        picture.dispose();
        img.dispose();
        return base64Encode(bytes!.buffer.asUint8List());
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Widget portrait(String name, dynamic photo) {
  final fallback = Center(
    child: label(name.isEmpty ? '?' : name[0].toUpperCase(), 32),
  );
  Widget face = fallback;
  if (photo is String && photo.length < 80000) {
    try {
      face = Image.memory(
        base64Decode(photo),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    } on FormatException {
      face = fallback;
    }
  }
  return Container(
    width: 78,
    height: 78,
    padding: const EdgeInsets.all(3),
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: SweepGradient(colors: [mint, cyan, amber, mint]),
    ),
    child: ClipOval(
      child: ColoredBox(color: const Color(0xff17373f), child: face),
    ),
  );
}

int levelStart(int level) => level * (level - 1);
int levelFor(int wins) {
  int n = 1;
  while (levelStart(n + 1) <= wins && n < 1000) {
    n++;
  }
  return n;
}

class ProfileBody extends StatelessWidget {
  final String name;
  final Map info;
  final int count;
  final VoidCallback friends;
  final Widget? action;
  const ProfileBody(
    this.name,
    this.info,
    this.count,
    this.friends, {
    this.action,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final Map rewards = info['rewards'] ?? {};
    final int wins = rewards['wins'] ?? 0, streak = rewards['streak'] ?? 0;
    final int level = levelFor(wins), next = levelStart(level + 1);
    final today = info['day'] == day(DateTime.now());
    final List devices = today
        ? (info['devices'] ?? [if (info['device'] != null) info['device']])
        : [];
    final List grid = rewards['grid'] ?? List.filled(91, 0);
    final end = DateTime.tryParse(rewards['asOf'] ?? '') ?? DateTime.now();
    final mood = info['mood'] ?? '';
    Widget stat(String text, String title) =>
        Column(children: [label(text, 19), label(title, 12, muted)]);
    const tiers = {
      1: 'First spark',
      3: 'On a roll',
      7: 'In rhythm',
      14: 'Deep focus',
      30: 'Zen master',
      90: 'Legend',
    };
    final badge =
        tiers.entries.where((e) => e.key <= streak).lastOrNull?.value ??
        'Start a streak';
    void milestones() {
      showModalBottomSheet(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label('Level $level  ·  $wins goal days', 21),
                gap,
                label(
                  'Stay within the daily limit to earn a goal day. Each level takes two more days than the last. A break resets streak badges, but keeps earned levels.',
                  14,
                  muted,
                ),
                gap,
                for (final e in tiers.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      streak >= e.key
                          ? Icons.workspace_premium_rounded
                          : Icons.lock_outline_rounded,
                      color: streak >= e.key ? mint : muted,
                    ),
                    title: Text(e.value),
                    trailing: label(
                      '${e.key} ${e.key == 1 ? 'day' : 'days'}',
                      14,
                      streak >= e.key ? mint : muted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        glass(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: label('@$name', 22)),
                  ?action,
                ],
              ),
              gap,
              Row(
                children: [
                  portrait(name, info['photo']),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      onTap: friends,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: stat('$count', 'Friends'),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: milestones,
                      child: stat('$level', 'Level'),
                    ),
                  ),
                  Expanded(child: stat('$streak', 'Streak')),
                ],
              ),
              gap,
              if (mood.isNotEmpty) ...[label(mood, 15), gap],
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final e in [
                    badge,
                    '$wins goal days',
                    if (today) '${duration(info['seconds'] ?? 0)} today',
                  ].indexed)
                    InkWell(
                      onTap: milestones,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              [
                                Icons.local_fire_department_rounded,
                                Icons.verified_rounded,
                                Icons.schedule_rounded,
                              ][e.$1],
                              size: 16,
                              color: [amber, mint, cyan][e.$1],
                            ),
                            const SizedBox(width: 5),
                            label(e.$2, 12),
                            if (e.$1 == 0)
                              const Icon(Icons.chevron_right, size: 14),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              gap,
              TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 650),
                tween: Tween(
                  begin: 0,
                  end: (wins - levelStart(level)) / (2 * level),
                ),
                builder: (_, v, _) => LinearProgressIndicator(
                  value: v,
                  backgroundColor: Colors.white12,
                  color: mint,
                  borderRadius: BorderRadius.circular(8),
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 8),
              label(
                '${next - wins} more goal days to level ${level + 1}',
                13,
                muted,
              ),
            ],
          ),
          hero: true,
        ),
        gap,
        glass(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: label('Streak badges', 18)),
                  label(
                    '${tiers.keys.where((k) => k <= streak).length} unlocked',
                    12,
                    amber,
                  ),
                ],
              ),
              gap,
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in tiers.entries)
                      InkWell(
                        onTap: milestones,
                        child: SizedBox(
                          width: 87,
                          child: Column(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: entry.key <= streak
                                      ? amber.withAlpha(25)
                                      : Colors.white.withAlpha(8),
                                  border: Border.all(
                                    color: entry.key <= streak
                                        ? amber
                                        : Colors.white12,
                                  ),
                                ),
                                child: Icon(
                                  entry.key > streak
                                      ? Icons.lock_outline_rounded
                                      : const {
                                          1: Icons.local_fire_department,
                                          3: Icons.bolt,
                                          7: Icons.graphic_eq,
                                          14: Icons.nights_stay,
                                          30: Icons.spa,
                                          90: Icons.workspace_premium,
                                        }[entry.key],
                                  size: 22,
                                  color: entry.key <= streak ? amber : muted,
                                ),
                              ),
                              const SizedBox(height: 7),
                              label(entry.value, 12),
                              label('${entry.key}d', 11, muted),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        gap,
        LayoutBuilder(
          builder: (context, c) {
            final activity = glass(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  label('Goal streak', 19),
                  const SizedBox(height: 4),
                  label(
                    '13 weeks through ${DateFormat.MMMd().format(end.subtract(const Duration(days: 1)))}',
                    12,
                    muted,
                  ),
                  gap,
                  if (grid.length == 91)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (int col = 0; col < 13; col++)
                          Expanded(
                            child: Column(
                              children: [
                                for (int row = 0; row < 7; row++)
                                  Builder(
                                    builder: (_) {
                                      final i = col * 7 + row;
                                      final value = grid[i] is int
                                          ? (grid[i] as int).clamp(0, 3)
                                          : 0;
                                      final date = DateTime(
                                        end.year,
                                        end.month,
                                        end.day - 91 + i,
                                      );
                                      return Tooltip(
                                        message:
                                            '${DateFormat.MMMEd().format(date)} · ${['No data', 'Over goal', 'Goal met', 'Under 75%'][value]}',
                                        triggerMode: TooltipTriggerMode.tap,
                                        child: AspectRatio(
                                          aspectRatio: 1.15,
                                          child: Container(
                                            margin: const EdgeInsets.all(1.6),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              color: [
                                                Colors.white10,
                                                const Color(0xffba5366),
                                                const Color(0xff259775),
                                                mint,
                                              ][value],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  gap,
                  Wrap(
                    spacing: 12,
                    children: [
                      label('●  Met', 12, mint),
                      label('●  Over', 12, pink),
                      label('●  No data', 12, muted),
                    ],
                  ),
                  gap,
                  label(
                    'Daily limit  ·  ${duration(rewards['goal'] ?? 14400)}',
                    14,
                  ),
                  label(
                    'Completed days only. Missing days break the streak.',
                    12,
                    muted,
                  ),
                ],
              ),
            );
            final usage = glass(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  label('Devices', 19),
                  label('Today  ·  Most used first', 12, muted),
                  if (devices.isEmpty) ...[
                    gap,
                    label('No activity synced today.', 14, muted),
                  ],
                  for (final d in devices)
                    if (d is Map) ...[
                      gap,
                      Row(
                        children: [
                          Icon(
                            ['Mac', 'Linux'].contains(d['platform'])
                                ? Icons.laptop_mac_rounded
                                : Icons.phone_iphone_rounded,
                            color: cyan,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: label(d['name'] ?? d['platform'], 16),
                          ),
                          label(duration(d['seconds']), 15, mint),
                        ],
                      ),
                      if (d['aggregate'] == true)
                        label('Daily total only · May be delayed', 12, muted),
                      if (d['apps'] is List)
                        Padding(
                          padding: const EdgeInsets.only(left: 34),
                          child: AppStrip((d['apps'] as List).take(5).toList()),
                        ),
                    ],
                  if (info['apps'] is List && today) ...[
                    const Divider(color: Colors.white12, height: 32),
                    label('All devices', 14, muted),
                    AppStrip(info['apps']),
                  ],
                ],
              ),
            );
            if (c.maxWidth >= 650) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: activity),
                  const SizedBox(width: 16),
                  Expanded(child: usage),
                ],
              );
            }
            return Column(children: [activity, gap, usage]);
          },
        ),
      ],
    );
  }
}
