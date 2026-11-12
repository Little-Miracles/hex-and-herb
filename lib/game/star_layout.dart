// Where the three gates, their words, the hint and the candle go in the star
// space. Pure geometry, so "everything fits" can be tested.
import 'dart:math';
import 'dart:ui';

import '../data/wizard_road_config.dart' show StarLayoutCfg;

/// Smallest comfortable touch size.
const double kMinHoldSide = 44;

class StarLayoutResult {
  const StarLayoutResult({
    required this.gates,
    required this.hits,
    required this.words,
    required this.hint,
    required this.candle,
    this.clue = Rect.zero,
  });

  /// The three arches.
  final List<Rect> gates;

  /// Hold areas: each gate grown to at least 44 x 44.
  final List<Rect> hits;

  /// The label under each gate.
  final List<Rect> words;
  final Rect hint;
  final Rect candle;

  /// The one line of text above the gates (empty rect when not asked for).
  final Rect clue;
}

class StarLayout {
  /// [hintTop] is the config fraction of the screen height where the hint
  /// starts; it moves up when hint and candle would not fit below it.
  static StarLayoutResult compute({
    required Size screen,
    required double topInset,
    required StarLayoutCfg cfg,
    required double hintTop,
    required double wordHeight,
    required double hintHeight,
    required double candleWidth,
    required double candleHeight,
    double candleGap = 6,
    double clueHeight = 0,
  }) {
    final w = screen.width;
    final h = screen.height;
    final gap = cfg.margin * h;
    final edge = cfg.margin * w;

    // Hint block and candle, centred at the bottom.
    final hintW = 0.8 * w;
    final lowestHintTop = h - gap - candleHeight - candleGap - hintHeight;
    final hTop = min(hintTop * h, lowestHintTop);
    final hint = Rect.fromLTWH((w - hintW) / 2, hTop, hintW, hintHeight);
    final candle = Rect.fromLTWH(
        (w - candleWidth) / 2, hint.bottom + candleGap, candleWidth, candleHeight);

    // Band for gates and their words.
    final clue = clueHeight > 0
        ? Rect.fromLTWH(0.1 * w, topInset + gap, 0.8 * w, clueHeight)
        : Rect.zero;
    final bandTop = clueHeight > 0 ? clue.bottom + gap : topInset + gap;
    final bandBottom = hint.top - gap;
    final bandH = bandBottom - bandTop;

    final h0 = cfg.heightFraction * h;
    final w0 = cfg.aspect * h0;
    final cxs = [for (final x in cfg.xs) x * w];

    // One uniform shrink so gates and words fit the band and the width.
    var s = 1.0;
    s = min(s, (bandH - gap - wordHeight) / h0);
    for (var i = 0; i < cxs.length; i++) {
      final room = 2 * min(cxs[i] - edge, w - edge - cxs[i]);
      s = min(s, room / w0);
      if (i > 0) s = min(s, (cxs[i] - cxs[i - 1] - gap) / w0);
    }
    s = max(s, 0.01);

    final gh = h0 * s;
    final gw = w0 * s;
    final groupH = gh + gap + wordHeight;
    final cy = cfg.y * h;
    final groupTop =
        (cy - gh / 2).clamp(bandTop, max(bandTop, bandBottom - groupH)).toDouble();

    final gates = <Rect>[];
    final words = <Rect>[];
    final hits = <Rect>[];
    for (final cx in cxs) {
      final g = Rect.fromLTWH(cx - gw / 2, groupTop, gw, gh);
      gates.add(g);
      words.add(Rect.fromLTWH(g.left, g.bottom + gap, gw, wordHeight));
      hits.add(_grow(g, screen));
    }
    return StarLayoutResult(
      gates: gates,
      hits: hits,
      words: words,
      hint: hint,
      candle: candle,
      clue: clue,
    );
  }

  /// Grows [r] around its centre to at least 44 x 44, kept inside [screen].
  static Rect _grow(Rect r, Size screen) {
    final hw = max(r.width, kMinHoldSide);
    final hh = max(r.height, kMinHoldSide);
    final left = (r.center.dx - hw / 2)
        .clamp(0.0, max(0.0, screen.width - hw))
        .toDouble();
    final top = (r.center.dy - hh / 2)
        .clamp(0.0, max(0.0, screen.height - hh))
        .toDouble();
    return Rect.fromLTWH(left, top, hw, hh);
  }
}
