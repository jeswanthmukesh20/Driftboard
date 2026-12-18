import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'visual.dart';

class Intervals extends StatefulWidget {
  final Cloud db;
  final String uid;
  const Intervals(this.db, this.uid, {super.key});
  @override
  State<Intervals> createState() => _IntervalsState();
}

class _IntervalsState extends State<Intervals> {
  late final Timer timer;
  Map devices = {};
  bool fetching = false, failed = false;
  int? selected;
  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) refresh();
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (fetching) return;
    fetching = true;
    try {
      devices = await widget.db.db('live/${widget.uid}');
      failed = false;
    } catch (_) {
      devices = {};
      failed = true;
    } finally {
      fetching = false;
      if (mounted) setState(() {});
    }
  }

  String clock(int i) =>
      '${(i ~/ 4).toString().padLeft(2, '0')}:${(i % 4 * 15).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final current = now.hour * 4 + now.minute ~/ 15;
    final index = (selected ?? current).clamp(0, current);
    final slots = List.filled(96, 0);
    int last = 0;
    for (final d in devices.values) {
      if (d is! Map ||
          d['day'] != day(now) ||
          d['slots'] is! String ||
          d['at'] is! int) {
        continue;
      }
      final values = (d['slots'] as String).split(',');
      if (values.length != 96) continue;
      for (int i = 0; i < 96; i++) {
        slots[i] += (int.tryParse(values[i]) ?? 0).clamp(0, 900);
      }
      if (d['at'] > last) last = d['at'];
    }
    return glass(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: label('Screen time today', 17)),
              IconButton(
                onPressed: refresh,
                tooltip: 'Refresh intervals',
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          label('iPhone totals are excluded from intervals.', 12, muted),
          if (last == 0)
            label(
              failed
                  ? 'Updates unavailable'
                  : 'Waiting for today’s device updates',
              13,
              muted,
            )
          else ...[
            label(
              '${duration(slots.fold<int>(0, (a, b) => a + b))}  ·  Latest sync ${DateFormat.Hms().format(date(last))}',
              13,
              muted,
            ),
            gap,
            Row(
              children: [
                IconButton(
                  onPressed: index == 0
                      ? null
                      : () => setState(() => selected = index - 1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Column(
                    children: [
                      label(duration(slots[index]), 23, mint),
                      label('${clock(index)} – ${clock(index + 1)}', 14),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: index == current
                      ? null
                      : () => setState(() => selected = index + 1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            gap,
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (int i = 0; i < 96; i++)
                  Expanded(
                    child: Container(
                      height: 4 + 40 * (slots[i] / 900).clamp(0, 1),
                      margin: const EdgeInsets.symmetric(horizontal: .4),
                      color: i == index
                          ? mint
                          : slots[i] > 0
                          ? cyan
                          : Colors.white12,
                    ),
                  ),
              ],
            ),
            if (current > 0)
              Slider(
                value: index.toDouble(),
                max: current.toDouble(),
                divisions: current,
                onChanged: (n) => setState(() => selected = n.round()),
              ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () => setState(() => selected = null),
                  child: const Text('Current interval'),
                ),
                label('15 min · Reporting devices only', 12, muted),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
