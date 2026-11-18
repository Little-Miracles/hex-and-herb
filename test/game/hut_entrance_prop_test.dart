// Baba Yaga's stop on the first visit never covers the book on the table.
import 'package:flutter/painting.dart' show Alignment;
import 'package:flutter_test/flutter_test.dart';
import 'dart:ui';
import 'package:hex_and_herb/game/hut_entrance.dart';
import 'package:hex_and_herb/game/hut_hit.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/prop_test.dart';

void main() {
  final kc = kitchenConfig();

  void check(Size screen) {
    final stop = chooseEntranceStop(screen, kc);
    final map = PictureMap(
        screen, hutAlignment(screen, kc.picture, stop.view), kc.picture);
    final book = map.rectToScreen(kc.tableBook);
    final sprite = stop.layout.sprite;
    final msg = 'screen $screen side ${stop.side} view ${stop.view} '
        'scale ${stop.scale}';
    expect(sprite.overlaps(book), isFalse, reason: msg);
    expect(Offset.zero & screen, predicate<Rect>((s) =>
        s.contains(book.topLeft) && s.contains(book.bottomRight)),
        reason: 'the book is on the screen: $msg');
    expect(sprite.left, greaterThanOrEqualTo(-0.01), reason: msg);
    expect(sprite.right, lessThanOrEqualTo(screen.width + 0.01), reason: msg);
  }

  test('the measured book lies inside the hut picture', () {
    expect(kc.tableBook.left, greaterThanOrEqualTo(0));
    expect(kc.tableBook.right, lessThanOrEqualTo(kc.picture.width));
    expect(kc.tableBook.bottom, lessThanOrEqualTo(kc.picture.height));
  });

  test('the laptop and the phone', () {
    check(const Size(1280, 800));
    check(const Size(390, 844));
  });

  propTest('for any screen from a narrow phone to a wide laptop her stop '
      'never meets the book', (random) {
    final g = Gen(random);
    final w = g.doubleInRange(340, 1920);
    // Aspect between 0.45 (tall phone) and 2.2 (phone on its side).
    final aspect = g.doubleInRange(0.45, 2.2);
    check(Size(w, w / aspect));
  }, iterations: 300);

  test('the alignment is the one the screen uses', () {
    expect(hutAlignment(const Size(390, 844), kc.picture, 0),
        const Alignment(-1, 0));
  });
}
