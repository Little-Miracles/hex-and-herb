import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/widgets/cover_frames.dart';
import 'package:hex_and_herb/widgets/hut_inside_effects.dart';

import '../helpers/prop_test.dart';

/// A screen from 9:19.5 to 19.5:9, 300 to 1600 logical pixels high.
Size _screen(Gen g) {
  final h = g.doubleInRange(300, 1600);
  final ratio = g.doubleInRange(9 / 19.5, 19.5 / 9);
  return Size(h * ratio, h);
}

void main() {
  // Feature: wizard-road, Property 23: Anchors stay on the picture
  // Validates: Requirements 9.10, 13.1, 13.2
  propTest('P23 wide picture: one scale, covers the screen, round trip',
      (r) {
    final g = Gen(r);
    final screen = _screen(g);
    final aspect = g.doubleInRange(1.0, 3.0);
    final align = Alignment(g.doubleInRange(-1, 1), 0);
    const o = Pt(0, 0);

    final origin = coverPoint(screen, aspect, align, o);
    final right = coverPoint(screen, aspect, align, const Pt(1, 0));
    final down = coverPoint(screen, aspect, align, const Pt(0, 1));
    final w = right.dx - origin.dx;
    final h = down.dy - origin.dy;

    // One uniform scale: the picture keeps its proportions.
    expect(w / h, closeTo(aspect, 1e-9));
    // Covers the whole screen in both dimensions: no bars.
    expect(w, greaterThanOrEqualTo(screen.width - 1e-6));
    expect(h, greaterThanOrEqualTo(screen.height - 1e-6));
    expect(origin.dx, lessThanOrEqualTo(1e-6));
    expect(origin.dy, lessThanOrEqualTo(1e-6));
    expect(origin.dx + w, greaterThanOrEqualTo(screen.width - 1e-6));
    expect(origin.dy + h, greaterThanOrEqualTo(screen.height - 1e-6));

    // Fraction -> screen -> fraction returns the same fraction.
    for (var i = 0; i < 10; i++) {
      final fx = g.doubleInRange(0, 1);
      final fy = g.doubleInRange(0, 1);
      final s = coverPoint(screen, aspect, align, Pt(fx, fy));
      expect((s.dx - origin.dx) / w, closeTo(fx, 1e-9));
      expect((s.dy - origin.dy) / h, closeTo(fy, 1e-9));
    }
  });

  // Feature: wizard-road, Property 23: Anchors stay on the picture
  propTest('P23 square picture: one scale, covers the screen, round trip',
      (r) {
    final g = Gen(r);
    final screen = _screen(g);
    final m = CoverMapper(screen);
    final origin = m.toScreen(0, 0);
    final end = m.toScreen(1, 1);
    final w = end.dx - origin.dx;
    final h = end.dy - origin.dy;

    expect(w, closeTo(h, 1e-9));
    expect(w, closeTo(m.side, 1e-9));
    expect(w, greaterThanOrEqualTo(math.max(screen.width, screen.height) - 1e-6));
    expect(origin.dx, lessThanOrEqualTo(1e-6));
    expect(origin.dy, lessThanOrEqualTo(1e-6));
    expect(end.dx, greaterThanOrEqualTo(screen.width - 1e-6));
    expect(end.dy, greaterThanOrEqualTo(screen.height - 1e-6));

    for (var i = 0; i < 10; i++) {
      final fx = g.doubleInRange(0, 1);
      final fy = g.doubleInRange(0, 1);
      final s = m.toScreen(fx, fy);
      expect((s.dx - origin.dx) / w, closeTo(fx, 1e-9));
      expect((s.dy - origin.dy) / h, closeTo(fy, 1e-9));
    }
  });

  // Feature: wizard-road, Property 23: Anchors stay on the picture
  propTest('P23 a resize keeps the point on the same spot of the picture',
      (r) {
    final g = Gen(r);
    final aspect = g.doubleInRange(1.0, 3.0);
    final fx = g.doubleInRange(0, 1);
    final fy = g.doubleInRange(0, 1);
    for (var i = 0; i < 4; i++) {
      final screen = _screen(g);
      final align = Alignment(g.doubleInRange(-1, 1), 0);
      final o = coverPoint(screen, aspect, align, const Pt(0, 0));
      final p = coverPoint(screen, aspect, align, Pt(fx, fy));
      final e = coverPoint(screen, aspect, align, const Pt(1, 1));
      expect((p.dx - o.dx) / (e.dx - o.dx), closeTo(fx, 1e-9));
      expect((p.dy - o.dy) / (e.dy - o.dy), closeTo(fy, 1e-9));
    }
  });
}
