import 'dart:convert';
// Run with flutter test test/overview_preview.dart on macOS.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:driftboard/main.dart';
import 'package:driftboard/data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SampleBoard extends Cloud {
  Map board = {};
  @override
  Future<dynamic> value(String path, [Map? patch]) async =>
      path.split('/').last;

  @override
  Future<Map> db(String path, [Map? patch]) async => path == 'leaders'
      ? board
      : path.startsWith('friends/')
      ? {'maya': true, 'theo': true, 'sam': true}
      : path.startsWith('friendStats/')
      ? board[path.split('/').last]
      : {};
}

void main() {
  testWidgets(
    'Render both device scopes with sample records',
    (t) async {
      const phone = bool.fromEnvironment('PHONE');
      const android = bool.fromEnvironment('ANDROID');
      const linux = bool.fromEnvironment('LINUX');
      const prefix = android
          ? 'android'
          : linux
          ? 'linux'
          : phone
          ? 'mobile'
          : 'overview';
      t.view.physicalSize = android
          ? const Size(360, 800)
          : phone
          ? const Size(390, 844)
          : const Size(1280, 900);
      t.view.devicePixelRatio = 1;
      await t.runAsync(() async {
        for (final font in [
          'SpaceGrotesk',
          'InstrumentSans',
          'InstrumentSerif',
          'SpaceMono',
        ]) {
          await (FontLoader(font)..addFont(
                rootBundle.load('assets/type/${font.toLowerCase()}.ttf'),
              ))
              .load();
        }
        for (final family in ['Preview', 'MaterialIcons']) {
          final file = family == 'MaterialIcons' ? 'material' : 'text';
          final data = file == 'text'
              ? ByteData.sublistView(
                  await File('/System/Library/Fonts/SFNS.ttf').readAsBytes(),
                )
              : await rootBundle.load('fonts/MaterialIcons-Regular.otf');
          await (FontLoader(family)..addFont(Future.value(data))).load();
        }
      });
      SharedPreferences.setMockInitialValues({});
      final client = SampleBoard()..uid = 'sample';
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        Log.screen,
        (call) async => call.method == 'isPhone' || call.method == 'available',
      );
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        Log.channel,
        (call) async => null,
      );
      final log = Log(await SharedPreferences.getInstance(), client);
      await log.load();
      if (android || linux) log.tracking = false;
      log.name = 'alex';
      log.mood = 'Focus mode · Building something new';
      log.achievements = {
        'goal': 14400,
        'wins': 45,
        'streak': 8,
        'grid': [
          for (int i = 0; i < 91; i++) i > 82 ? 3 : (i * 17 + i ~/ 3) % 4,
        ],
      };
      final file = File('build/sample-icons.json');
      if (file.existsSync()) {
        log.icons.addAll(
          Map<String, String>.from(jsonDecode(file.readAsStringSync())),
        );
      }
      final now = DateTime.now();
      final remote = <String, dynamic>{};
      for (int i = 0; i < 8; i++) {
        for (int h = 8; h < 19; h++) {
          final start = DateTime(
            now.year,
            now.month,
            now.day - i,
            h,
            5,
          ).millisecondsSinceEpoch;
          log.rows.add(
            Span(
              ['Xcode', 'Safari', 'Calendar', 'Notes'][h % 4],
              start,
              start + (12 + (i + h * 7) % 25) * 60000,
              log.device,
            ),
          );
          final slots = remote.putIfAbsent(
            day(date(start)),
            () => <String, dynamic>{},
          );
          slots['h$h'] = [
            Span(
              h.isEven ? 'Messages' : 'Music',
              start,
              start + 12 * 60000,
              'iPhone',
            ).toJson(),
          ];
        }
      }
      log.remote = {'phone': remote};
      if (phone) {
        log.phoneDays = {
          log.deviceId: {day(now): 8100},
        };
        log.rows.clear();
      }
      final apps = topApps(log.report(day(now)), log.icons);
      client.board = {
        for (final (i, user) in ['maya', 'sample', 'theo', 'sam'].indexed)
          user: {
            'day': day(now),
            'name': user,
            'device': {
              'platform': 'Mac',
              'seconds': 15120,
              'apps': apps.take(4).toList(),
            },
            'seconds': 29100 - i * 5700,
            'distraction': 12500 - i * 2200,
            'apps': i == 1
                ? apps
                : [
                    for (final app
                        in (i == 0
                                ? log.icons.keys
                                : log.icons.keys.toList().reversed)
                            .skip(i)
                            .take(10 - i * 2))
                      {'app': app, 'icon': log.icons[app]},
                  ],
          },
      };
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(key: key, child: Drift(log)));
      await t.runAsync(() async {
        await precacheImage(
          const AssetImage('assets/driftboard.png'),
          t.element(find.byType(Home)),
        );
      });
      await t.tap(find.text('Rankings'));
      await t.pumpAndSettle();
      await t.tap(find.text('Home').first);
      await t.pumpAndSettle();
      for (final scope in [
        'feed',
        'mac',
        'all',
        'rankings',
        'profile',
        'friends',
      ]) {
        if (scope == 'mac') await t.tap(find.text('Insights').first);
        if (scope == 'rankings') await t.tap(find.text('Rankings'));
        if (scope == 'friends') await t.tap(find.byTooltip('Invite'));
        if (scope == 'profile') await t.tap(find.text('Profile'));
        await t.pumpAndSettle();
        await t.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await t.pumpAndSettle();
        await t.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('verification/$prefix-$scope.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
        if (scope == 'mac') await t.tap(find.text('All devices'));
      }
    },
    variant: TargetPlatformVariant.only(
      const bool.fromEnvironment('ANDROID')
          ? TargetPlatform.android
          : const bool.fromEnvironment('LINUX')
          ? TargetPlatform.linux
          : const bool.fromEnvironment('PHONE')
          ? TargetPlatform.iOS
          : TargetPlatform.macOS,
    ),
  );
}
