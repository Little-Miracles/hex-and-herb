// The telescope rings: solved if and only if both marks are within 8 degrees
// of the top, whatever the order of the drags.
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/finale/telescope_game.dart';

import '../helpers/prop_test.dart';

/// Distance from the top, folded to 0..180.
double _off(double a) {
  final n = ((a % 360) + 360) % 360;
  return n > 180 ? 360 - n : n;
}

void main() {
  propTest('solved iff both rings are within 8 degrees, order independent',
      (random) {
    final gen = Gen(random);
    final start = [
      gen.intInRange(-360, 360).toDouble(),
      gen.intInRange(-360, 360).toDouble(),
    ];
    // Whole and half degrees add up exactly, so a reordering cannot move a
    // ring across the boundary by rounding.
    final drags = <(int, double)>[
      for (var i = 0; i < gen.intInRange(0, 28); i++)
        (gen.intInRange(0, 1), gen.intInRange(-720, 720) / 2),
    ];
    final total = [start[0], start[1]];
    for (final d in drags) {
      total[d.$1] += d.$2;
    }
    // Half of the runs end near the top (-12..12), so both sides of the
    // boundary are well covered.
    if (gen.boolean()) {
      for (var ring = 0; ring < 2; ring++) {
        final target = gen.intInRange(-24, 24) / 2;
        final delta = target - total[ring];
        drags.add((ring, delta));
        total[ring] += delta;
      }
    }
    final a = TelescopeGame(start: start);
    var latched = a.everSolved;
    for (final d in drags) {
      a.dragRing(d.$1, d.$2);
      latched = latched || a.solved;
      expect(a.everSolved, latched);
      expect(a.inner, inInclusiveRange(-180, 180));
      expect(a.outer, inInclusiveRange(-180, 180));
    }
    final expected = _off(total[0]) <= 8 && _off(total[1]) <= 8;
    expect(a.solved, expected);

    // The same drags in another order end the same way.
    final shuffled = List.of(drags)..shuffle(random);
    final b = TelescopeGame(start: start);
    for (final d in shuffled) {
      b.dragRing(d.$1, d.$2);
    }
    expect(b.solved, a.solved);
    expect(b.inner, closeTo(a.inner, 1e-9));
    expect(b.outer, closeTo(a.outer, 1e-9));
  });

  test('the boundary of 8 degrees counts, 8.5 does not', () {
    final g = TelescopeGame(start: [8, -8]);
    expect(g.solved, isTrue);
    g.setRing(0, 8.5);
    expect(g.solved, isFalse);
    g.setRing(0, 352);
    expect(g.solved, isTrue, reason: '352 is -8');
  });

  test('the start is not solved and the latch holds', () {
    final g = TelescopeGame(start: [70, -110]);
    expect(g.solved, isFalse);
    expect(g.everSolved, isFalse);
    g.dragRing(0, -70);
    g.dragRing(1, 110);
    expect(g.solved, isTrue);
    g.dragRing(1, 40);
    expect(g.solved, isFalse);
    expect(g.everSolved, isTrue);
  });

  test('unknown rings and bad numbers change nothing', () {
    final g = TelescopeGame(start: [70, -110]);
    g.dragRing(2, 10);
    g.dragRing(-1, 10);
    g.dragRing(0, double.nan);
    expect(g.inner, 70);
    expect(g.outer, -110);
  });
}
