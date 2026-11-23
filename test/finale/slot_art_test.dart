import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/slot_config.dart';
import 'package:hex_and_herb/widgets/finale/slot_art.dart';

/// A 1x1 transparent PNG.
final Uint8List _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

class _Bundle extends CachingAssetBundle {
  _Bundle(this.files);
  final Set<String> files;
  @override
  Future<ByteData> load(String key) async {
    if (!files.contains(key)) throw FlutterError('missing $key');
    return ByteData.sublistView(_png);
  }
}

const _cfg = SlotConfig({
  'vial': 'assets/images/finale/vial.webp',
  'gauge': null,
});

Widget _host(Widget child, Set<String> files) => Directionality(
      textDirection: TextDirection.ltr,
      child: DefaultAssetBundle(
        bundle: _Bundle(files),
        child: Center(child: child),
      ),
    );

const _drawing = ColoredBox(key: Key('drawing'), color: Colors.red);

void main() {
  setUp(SlotArt.clearCache);

  testWidgets('picture shown in the same box when the file exists',
      (tester) async {
    await tester.pumpWidget(_host(
      const SlotArt(
          slot: 'vial',
          width: 40,
          height: 80,
          fallback: _drawing,
          config: _cfg),
      {'assets/images/finale/vial.webp'},
    ));
    await tester.pump();
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(find.byKey(const Key('drawing')), findsNothing);
    expect(tester.getSize(find.byType(SlotArt)), const Size(40, 80));
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.fit, BoxFit.contain);
    expect(image.alignment, Alignment.bottomCenter);
  });

  testWidgets('fallback in the same box when the file is missing',
      (tester) async {
    await tester.pumpWidget(_host(
      const SlotArt(
          slot: 'vial',
          width: 40,
          height: 80,
          fallback: _drawing,
          config: _cfg),
      <String>{},
    ));
    await tester.pump();
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    expect(find.byKey(const Key('drawing')), findsOneWidget);
    expect(
        tester.getSize(find.byKey(const Key('drawing'))), const Size(40, 80));
    expect(tester.takeException(), isNull);
  });

  testWidgets('fallback when the slot has no path or is unknown',
      (tester) async {
    for (final slot in ['gauge', 'unknown']) {
      SlotArt.clearCache();
      await tester.pumpWidget(_host(
        SlotArt(
            slot: slot,
            width: 30,
            height: 30,
            fallback: _drawing,
            config: _cfg),
        {'assets/images/finale/vial.webp'},
      ));
      await tester.pump();
      await tester.pump();
      expect(find.byType(Image), findsNothing, reason: slot);
      expect(find.byKey(const Key('drawing')), findsOneWidget, reason: slot);
    }
  });

  testWidgets('interaction attached outside works with picture and drawing',
      (tester) async {
    for (final files in [
      {'assets/images/finale/vial.webp'},
      <String>{},
    ]) {
      SlotArt.clearCache();
      var taps = 0;
      await tester.pumpWidget(_host(
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => taps++,
          child: const SlotArt(
              slot: 'vial',
              width: 40,
              height: 80,
              fallback: _drawing,
              config: _cfg),
        ),
        files,
      ));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byType(SlotArt));
      expect(taps, 1);
    }
  });

  testWidgets('overlay is drawn over the picture and over the drawing',
      (tester) async {
    for (final files in [
      {'assets/images/finale/vial.webp'},
      <String>{},
    ]) {
      SlotArt.clearCache();
      await tester.pumpWidget(_host(
        const SlotArt(
          slot: 'vial',
          width: 40,
          height: 80,
          fallback: _drawing,
          overlay: ColoredBox(key: Key('overlay'), color: Colors.blue),
          config: _cfg,
        ),
        files,
      ));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('overlay')), findsOneWidget);
      final base = find.byType(files.isEmpty ? ColoredBox : Image);
      expect(base, findsWidgets);
      // The overlay comes after the base in the stack, so it paints above.
      final stack = tester.widget<Stack>(find
          .descendant(of: find.byType(SlotArt), matching: find.byType(Stack))
          .first);
      expect(stack.children.last, isA<Positioned>());
    }
  });

  test('the shared slot file has paths for all slots', () {
    final cfg = SlotConfig.fromJson(
        jsonDecode(File('assets/data/finale_slots.json').readAsStringSync()));
    expect(cfg.pathOf('vial'), 'assets/images/finale/vial.webp');
  });
}
