// Renders a CustomPainter into pixels so a test can look at real colours.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// RGBA pixels (straight alpha) of [painter] drawn on a [size] canvas.
Future<({Uint8List rgba, int width, int height})> paintToPixels(
    WidgetTester tester, CustomPainter painter, Size size) async {
  return (await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    painter.paint(canvas, size);
    final image = await recorder
        .endRecording()
        .toImage(size.width.round(), size.height.round());
    final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    return (
      rgba: data!.buffer.asUint8List(),
      width: image.width,
      height: image.height,
    );
  }))!;
}
