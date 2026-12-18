import 'dart:convert';
import 'dart:ui' as ui;

import 'package:driftboard/profile.dart';
// Override only the native picker, keeping the production image codec.
// ignore: depend_on_referenced_packages
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

class Picker extends FileSelectorPlatform {
  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => XFile('assets/driftboard.png');
}

void main() {
  testWidgets('Upload produces only a bounded square avatar', (t) async {
    final saved = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = Picker();
    addTearDown(() => FileSelectorPlatform.instance = saved);
    await t.runAsync(() async {
      final photo = await pickPortrait();
      expect(photo!.length, lessThan(80000));
      final codec = await ui.instantiateImageCodec(base64Decode(photo));
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 112);
      expect(frame.image.height, 112);
      frame.image.dispose();
      codec.dispose();
    });
  });
}
