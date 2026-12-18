import 'dart:convert';
import 'dart:math';

import 'package:file_selector/file_selector.dart';

import 'data.dart';

/// Import only app names and intervals. ActivityWatch's window titles never
/// leave the parser. Keep the current device's recorded sessions authoritative.
List<Span> parseHistory(String source, String device) {
  final text = source.trim();
  final spans = <Span>[];
  if (text.startsWith('{') || text.startsWith('[')) {
    final json = jsonDecode(text);
    final buckets = json is List
        ? [
            {'events': json},
          ]
        : json['buckets']?.values ?? [json];
    for (final bucket in buckets) {
      for (final event in bucket['events'] ?? []) {
        final app = event['data']?['app'];
        if (app is! String || app.trim().isEmpty || app == 'unknown') continue;
        final a = DateTime.parse(event['timestamp']).millisecondsSinceEpoch;
        spans.add(
          Span(app, a, a + ((event['duration'] as num) * 1000).round(), device),
        );
      }
    }
  } else {
    for (final line in const LineSplitter().convert(text)) {
      if (line.trim().isEmpty || line.trim().toLowerCase() == 'app,start,end') {
        continue;
      }
      final parts = line.split(',');
      if (parts.length < 3) {
        throw const FormatException('Expected app,start,end');
      }
      final end = DateTime.parse(parts.removeLast().trim());
      final start = DateTime.parse(parts.removeLast().trim());
      final name = parts.join(',').trim().replaceAll(RegExp(r'^"|"$'), '');
      spans.add(
        Span(
          name,
          start.millisecondsSinceEpoch,
          end.millisecondsSinceEpoch,
          device,
        ),
      );
    }
  }
  return spans;
}

List<Span> uncovered(
  List<Span> input,
  List<Span> existing,
  int cutoff,
  int until,
) {
  final ordered = [...input]..sort((a, b) => a.start.compareTo(b.start));
  final known = [...existing]..sort((a, b) => a.start.compareTo(b.start));
  final result = <Span>[];
  var cursor = cutoff, i = 0;
  for (final r in ordered) {
    if (r.app.isEmpty || r.end <= r.start) continue;
    var a = max(cursor, r.start);
    final b = min(r.end, until);
    if (b <= a) continue;
    while (i < known.length && known[i].end <= a) {
      i++;
    }
    for (var j = i; j < known.length && known[j].start < b; j++) {
      final k = known[j];
      if (k.start > a) result.add(Span(r.app, a, k.start, r.device));
      a = max(a, k.end);
      if (a >= b) break;
    }
    if (a < b) result.add(Span(r.app, a, b, r.device));
    cursor = b;
  }
  return result;
}

Future<List<Span>?> selectHistory(Log log, bool mac) async {
  final source = '${log.device} (history)';
  if (mac) {
    final data = await Log.channel.invokeListMethod('history');
    return data == null
        ? null
        : [for (final r in data) Span(r[0], r[1], r[2], source)];
  }
  final file = await openFile(
    acceptedTypeGroups: [
      const XTypeGroup(
        label: 'App history',
        extensions: ['csv', 'json'],
        uniformTypeIdentifiers: [
          'public.comma-separated-values-text',
          'public.json',
        ],
      ),
    ],
  );
  if (file == null) return null;
  return parseHistory(await file.readAsString(), source);
}
