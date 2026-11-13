import 'dart:ui';

import '../data/yaga_kitchen_config.dart';
import 'yaga_kitchen.dart';

enum GuidePose { point, herbs }

/// Where a step's soft glow goes. [ceiling], [shelves] and [aloe] are in the
/// picture; the board and the vessels are glowed by the table itself.
enum GuideGlow { ceiling, shelves, aloe, board, vessels, none }

/// Baba Yaga's step-by-step lead through the kitchen, without any UI. The
/// step only moves forward: it is the first one whose work is not done yet,
/// and it never goes back, whatever order the player picks things in.
class KitchenGuide {
  KitchenGuide(this.game, this.cfg) {
    update();
  }

  final KitchenGame game;
  final YagaKitchenConfig cfg;

  static const List<String> _bundles = ['thyme', 'marjoram', 'rosemary'];
  static const List<String> _jars = ['ginger', 'turmeric'];

  /// Steps 1..5 are orders; 6 means nothing is left to say but the base.
  static const int lastOrder = 5;
  static const int finished = 6;

  int _step = 1;
  int get step => _step;

  bool done(int s) {
    switch (s) {
      case 1:
        return _bundles.every(game.has);
      case 2:
        return _jars.every(game.has);
      case 3:
        return game.has(cfg.aloe.item);
      case 4:
        return game.stage == KitchenStage.vessels ||
            game.stage == KitchenStage.done;
      case 5:
        return game.baseMade;
    }
    return true;
  }

  /// Moves over finished steps. True when the step changed.
  bool update() {
    final before = _step;
    while (_step <= lastOrder && done(_step)) {
      _step++;
    }
    return _step != before;
  }

  /// The text key Baba Yaga says for the current step; null when none.
  String? get textKey => _step <= lastOrder ? 'step$_step' : null;

  /// The same step in other words (after the player waited).
  String? get againKey => _step <= lastOrder ? 'step${_step}_again' : null;

  /// Pointing while she gives an order; holding the herbs right after the
  /// three bundles were found.
  GuidePose get pose => _step == 2 && !_jars.any(game.has)
      ? GuidePose.herbs
      : GuidePose.point;

  GuideGlow get glow {
    switch (_step) {
      case 1:
        return GuideGlow.ceiling;
      case 2:
        // Ginger and turmeric can be anywhere; each pickable jar shows its
        // own rim glow, so the shelves are not lit (they could be empty).
        return GuideGlow.none;
      case 3:
        return GuideGlow.aloe;
      case 4:
        return GuideGlow.board;
      case 5:
        return GuideGlow.vessels;
    }
    return GuideGlow.none;
  }

  /// The picture rectangles that glow now (picture pixels).
  List<Rect> glowRects() {
    switch (glow) {
      case GuideGlow.ceiling:
        final bundles = [for (final h in cfg.herbs) h.rect];
        return [bundles.reduce((a, b) => a.expandToInclude(b))];
      case GuideGlow.shelves:
        return [for (final s in cfg.shelves) s.rect];
      case GuideGlow.aloe:
        return [cfg.aloe.hitRect];
      case GuideGlow.board:
      case GuideGlow.vessels:
      case GuideGlow.none:
        return const [];
    }
  }
}
