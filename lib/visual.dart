import 'app_icons.dart';

import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data.dart';

const amber = Color(0xffffb95f);
const cyan = Color(0xff52d7ed),
    mint = Color(0xff45dfa4),
    pink = Color(0xffffb2b7),
    muted = Color(0xff9caaaf);
const colors = [cyan, mint, pink, Color(0xffffcc80), Color(0xff78bdff)];
Text label(
  String s, [
  double size = 14,
  Color color = Colors.white,
  FontWeight weight = FontWeight.w600,
]) => Text(
  s,
  style: TextStyle(
    fontSize: size,
    fontFamily: size >= 18 ? 'SpaceGrotesk' : 'InstrumentSans',
    fontFeatures: const [FontFeature.tabularFigures()],
    color: color,
    fontWeight: weight,
    letterSpacing: size > 25
        ? -1.4
        : size >= 18
        ? -.55
        : 0,
  ),
);
Widget glass(Widget child, {bool hero = false}) => ClipRRect(
  borderRadius: BorderRadius.circular(22),
  child: BackdropFilter(
    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withAlpha(23)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: hero
              ? [const Color(0xaa174650), const Color(0x6616242e)]
              : [const Color(0xdb202832), const Color(0xe0151a22)],
        ),
      ),
      child: child,
    ),
  ),
);
const gap = SizedBox(height: 16);

class Rings extends CustomPainter {
  final List<int> parts;
  final double progress;
  Rings(this.parts, this.progress);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * .082;
    final sum = parts.fold(0, (a, b) => a + b);
    for (var i = 0; i < 3; i++) {
      final r = size.width * (.445 - .115 * i);
      canvas.drawCircle(c, r, p..color = Colors.white.withAlpha(28));
      if (i >= parts.length || sum == 0) continue;
      final angle = 2 * pi * progress * min(.96, parts[i] / sum * 2.5);
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -pi / 2,
        angle,
        false,
        p..color = colors[i],
      );
      canvas.drawCircle(
        c + Offset(sin(angle) * r, -cos(angle) * r),
        size.width * .023,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(Rings old) => true;
}

void sessions(BuildContext context, String title, List<Span> rows) {
  final sorted = [...rows]..sort((a, b) => a.start.compareTo(b.start));
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (_) => ListView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 36),
      children: [
        label(title, 24),
        gap,
        label(
          '${duration(total(rows))}  ·  ${rows.length} intervals',
          15,
          mint,
        ),
        gap,
        for (final r in sorted)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(r.app),
            subtitle: Text(
              '${r.device}\n${DateFormat.Hms().format(date(r.start))} – ${DateFormat.Hms().format(date(r.end))}',
            ),
            trailing: label(
              r.seconds == 0 && r.end > r.start ? '<1s' : duration(r.seconds),
            ),
          ),
      ],
    ),
  );
}

class Report extends StatefulWidget {
  final List<Span> rows;
  final String heading;
  final String roast;
  final String Function(String)? category;
  final void Function(String, String)? edit;
  final Map<String, String> icons;
  final Map<String, int> phoneTotals;
  const Report(
    this.rows,
    this.heading,
    this.roast, {
    this.phoneTotals = const {},
    super.key,
    this.icons = const {},
    this.category,
    this.edit,
  });
  @override
  State<Report> createState() => _ReportState();
}

class _ReportState extends State<Report> {
  bool distractions = false;
  @override
  Widget build(BuildContext context) {
    final Report(
      :rows,
      :heading,
      :roast,
      :icons,
      :category,
      :edit,
      :phoneTotals,
    ) = widget;
    final apps = rankedApps(rows);
    final shown = List.generate(apps.length, (i) => i)
        .where((i) => !distractions || category?.call(apps[i]) == 'Distraction')
        .toList();

    List<Span> of(String app) => rows.where((r) => r.app == app).toList();

    final parts = apps.map((a) => total(of(a))).toList();
    final phones = phoneTotals.values.fold(0, (a, b) => a + b);
    final sum = total(rows) + phones;
    final count =
        rows
            .map(
              (r) =>
                  r.device.replaceFirst(RegExp(r' \((manual|history)\)$'), ''),
            )
            .toSet()
            .length +
        phoneTotals.length;
    final hours = List.generate(
      24,
      (i) => rows.where((r) => date(r.start).hour == i).toList(),
    );
    final peak = hours.map(total).fold(3600, max);
    final hero = glass(
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label(heading, 14, const Color(0xffbcc9cc)),
                const SizedBox(height: 6),
                FittedBox(
                  child: label(
                    duration(sum),
                    46,
                    Colors.white,
                    FontWeight.w800,
                  ),
                ),
                gap,
                label(
                  '${apps.length} apps  ·  $count ${count == 1 ? 'device' : 'devices'}',
                  13,
                ),
              ],
            ),
          ),
          SizedBox.square(
            dimension: MediaQuery.sizeOf(context).width < 410 ? 95 : 136,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1100),
              curve: Curves.easeOutCubic,
              builder: (_, v, child) => CustomPaint(
                painter: Rings([...parts, if (phones > 0) phones], v),
                child: child,
              ),
              child: const Icon(Icons.bolt_rounded, size: 28),
            ),
          ),
        ],
      ),
      hero: true,
    );
    final timeline = glass(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label('Daily rhythm', 20),
          const SizedBox(height: 5),
          label('Tap an hour for exact times', 13, muted),
          gap,
          SizedBox(
            height: 126,
            child: Stack(
              children: [
                for (int i = 0; i < 4; i++)
                  Positioned(
                    top: i * 41,
                    left: 0,
                    right: 0,
                    child: Container(height: 1, color: Colors.white12),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (int i = 0; i < 24; i++)
                      Expanded(
                        child: Tooltip(
                          message: '$i:00  ·  ${duration(total(hours[i]))}',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => sessions(
                              context,
                              '$i:00 – ${i + 1}:00',
                              hours[i],
                            ),
                            child: Container(
                              height: 126,
                              alignment: Alignment.bottomCenter,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 1.5,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(5),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (int a = 0; a < apps.length; a++)
                                      TweenAnimationBuilder<double>(
                                        duration: const Duration(
                                          milliseconds: 650,
                                        ),
                                        curve: Curves.easeOut,
                                        tween: Tween(
                                          begin: 0,
                                          end:
                                              120 *
                                              total(
                                                hours[i].where(
                                                  (r) => r.app == apps[a],
                                                ),
                                              ) /
                                              peak,
                                        ),
                                        builder: (_, v, _) => Container(
                                          height: v,
                                          color: colors[a % 5],
                                        ),
                                      ),
                                    Container(height: 3, color: Colors.white12),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final s in ['00', '06', '12', '18', '24'])
                label(s, 12, muted),
            ],
          ),
        ],
      ),
    );
    final breakdown = glass(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label('App activity', 20),
          if (category != null && apps.isNotEmpty)
            Wrap(
              spacing: 8,
              children: [
                for (final option in [false, true])
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(option ? 'Distractions' : 'All'),
                    selected: option == distractions,
                    onSelected: (_) => setState(() => distractions = option),
                  ),
              ],
            ),
          const SizedBox(height: 4),
          label('Intervals across the day  ·  00–24h', 13, muted),
          gap,
          if (apps.isEmpty)
            label('Start tracking or add a session in Devices.', 15),
          if (distractions && shown.isEmpty)
            label('No distractions recorded.', 14, mint),
          for (final i in shown)
            InkWell(
              onTap: () => sessions(context, apps[i], of(apps[i])),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Column(
                  children: [
                    Row(
                      children: [
                        AppIcon(apps[i], encoded: icons[apps[i]]),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              label(apps[i], 16),
                              if (category != null)
                                PopupMenuButton<String>(
                                  onSelected: (v) => edit!(apps[i], v),
                                  itemBuilder: (_) => [
                                    for (final c in [
                                      'Focus',
                                      'Other',
                                      'Distraction',
                                    ])
                                      PopupMenuItem(value: c, child: Text(c)),
                                  ],
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: label(
                                          category(apps[i]),
                                          13,
                                          muted,
                                        ),
                                      ),
                                      const Icon(
                                        Icons.expand_more_rounded,
                                        size: 15,
                                        color: muted,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        label(duration(parts[i]), 14, muted),
                        const Icon(Icons.chevron_right, color: muted, size: 18),
                      ],
                    ),
                    const SizedBox(height: 9),
                    LayoutBuilder(
                      builder: (_, box) => Container(
                        height: 9,
                        decoration: BoxDecoration(
                          color: Colors.white10,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Stack(
                          children: [
                            for (final r in of(apps[i]))
                              Positioned(
                                left:
                                    (date(r.start).hour * 60 +
                                        date(r.start).minute) *
                                    box.maxWidth /
                                    1440,
                                width: max(2, box.maxWidth * r.seconds / 86400),
                                top: 0,
                                bottom: 0,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: colors[i % 5],
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    final left = Column(
      children: [
        hero,
        gap,
        if (phones > 0) ...[
          label(
            'iPhone · ${duration(phones)} included as daily totals only. App and hourly details exclude iPhone.',
            13,
            muted,
          ),
          gap,
        ],
        if (roast.isNotEmpty) ...[
          glass(
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: mint),
                const SizedBox(width: 14),
                Expanded(child: label(roast, 15)),
              ],
            ),
          ),
          gap,
        ],
        if (rows.isNotEmpty || phones == 0) timeline,
      ],
    );
    if (rows.isEmpty && phones > 0) return left;
    return LayoutBuilder(
      builder: (_, b) => b.maxWidth > 770
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: left),
                const SizedBox(width: 18),
                Expanded(child: breakdown),
              ],
            )
          : Column(children: [left, gap, breakdown]),
    );
  }
}
