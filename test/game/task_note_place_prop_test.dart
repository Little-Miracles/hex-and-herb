// The task note stays fully on the screen after any sequence of drags.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/task_note_place.dart';

import '../helpers/prop_test.dart';

const double _top = 54 + 24; // top bar and the status bar
const double _margin = 8;

void main() {
  const screens = [Size(1280, 800), Size(390, 844)];

  void checkInside(Offset p, Size note, Size screen) {
    final r = p & note;
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.top, greaterThanOrEqualTo(_top));
    expect(r.right, lessThanOrEqualTo(screen.width));
    expect(r.bottom, lessThanOrEqualTo(screen.height));
  }

  propTest('after any drag sequence the note stays inside the laptop and the '
      'phone screen', (random) {
    final g = Gen(random);
    for (final screen in screens) {
      final note = Size(g.doubleInRange(48, 280), g.doubleInRange(48, 260));
      var p = TaskNotePlace.initial(note, screen,
          phone: screen.width / screen.height < 0.65,
          top: _top,
          bottom: 0,
          margin: _margin,
          gap: 12,
          phoneBottomGap: 16);
      checkInside(p, note, screen);
      for (var i = 0; i < 40; i++) {
        final d = Offset(
            g.doubleInRange(-900, 900), g.doubleInRange(-900, 900));
        p = TaskNotePlace.clamp(p + d, note, screen,
            top: _top, margin: _margin);
        checkInside(p, note, screen);
      }
    }
  }, iterations: 100);

  propTest('on a phone the first place is near the bottom, on a laptop at '
      'the top', (random) {
    final g = Gen(random);
    final note = Size(g.doubleInRange(48, 280), g.doubleInRange(48, 260));
    const phone = Size(390, 844), laptop = Size(1280, 800);
    Offset first(Size s, bool ph) => TaskNotePlace.initial(note, s,
        phone: ph,
        top: _top,
        bottom: 0,
        margin: _margin,
        gap: 12,
        phoneBottomGap: 16);
    expect(first(phone, true).dy + note.height, greaterThan(phone.height * 0.7));
    expect(first(laptop, false).dy, lessThan(laptop.height * 0.2));
  }, iterations: 50);
}
