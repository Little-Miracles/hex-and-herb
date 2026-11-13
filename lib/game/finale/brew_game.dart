import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../../data/finale_config.dart';
import '../artifacts_state.dart';
import '../yaga_kitchen.dart' show KitchenLedger;

enum BrewStage { needBase, stirring, needPart, done }

enum DropResult { accepted, rejected, outsideSwirl }

/// The Forest Keeper's mix, without any UI: the herbal base first, three
/// stirs, then the Magician's part in the middle of the swirl.
class BrewGame extends ChangeNotifier {
  BrewGame(this.cfg, this.ledger, this.satchel);

  static const String eventId = 'finale_elixir';
  static const String baseId = 'herbal_base';
  static const String partId = 'magician_part';
  static const String elixirId = 'elixir';
  static const String spoonId = 'flaxseed_oil_spoon';
  static const String container = 'satchel';

  final BrewConfig cfg;
  final KitchenLedger ledger;
  final ArtifactsState satchel;

  bool _baseAdded = false;
  int _stirs = 0;
  bool _done = false;

  bool get baseAdded => _baseAdded;
  int get stirs => _stirs;

  BrewStage get stage {
    if (_done) return BrewStage.done;
    if (!_baseAdded) return BrewStage.needBase;
    return _stirs >= cfg.stirsNeeded ? BrewStage.needPart : BrewStage.stirring;
  }

  /// Restores a saved state (after a reload). Never goes backwards.
  void restore({required bool baseAdded, required int stirs}) {
    if (_done) return;
    _baseAdded = baseAdded;
    _stirs = baseAdded ? math.min(math.max(stirs, 0), cfg.stirsNeeded) : 0;
    notifyListeners();
  }

  /// The base card was released; [overCauldron] says where.
  DropResult dropBase(bool overCauldron) {
    if (stage != BrewStage.needBase || !overCauldron) return DropResult.rejected;
    _baseAdded = true;
    notifyListeners();
    return DropResult.accepted;
  }

  /// One full circle was drawn over the cauldron.
  void addStir() {
    if (stage != BrewStage.stirring) return;
    _stirs++;
    notifyListeners();
  }

  /// The part card was released. Accepted only after the base and all the
  /// stirs, and only in the middle of the swirl; anything else changes
  /// nothing.
  DropResult dropPart({required bool overSwirlCentre}) {
    if (stage != BrewStage.needPart) return DropResult.rejected;
    if (!overSwirlCentre) return DropResult.outsideSwirl;
    _done = true;
    ledger.record(eventId,
        text: cfg.text('elixir_text'), points: cfg.pointsElixir);
    satchel.consume(container, baseId);
    satchel.consume(container, partId);
    satchel.collect(elixirId);
    satchel.collect(spoonId);
    notifyListeners();
    return DropResult.accepted;
  }

  /// Is [point] within the central part of a cauldron of [width] centred at
  /// [centreX] (`drop.centre_fraction` of the width)?
  bool isCentre(double point, double centreX, double width) =>
      (point - centreX).abs() <= width * cfg.centreFraction / 2;
}

/// Turns pointer positions around a centre into full circles. The signed
/// angle between successive pointer angles is added up; a half-turn jump in
/// one step is ignored (it has no direction); lifting the pointer forgets
/// the part circle.
class StirTracker {
  StirTracker({this.minDegrees = 330});

  final double minDegrees;

  double? _last; // radians
  double _acc = 0; // degrees, signed

  /// The turn so far in degrees (signed).
  double get turned => _acc;

  void start(Offset centre, Offset p) {
    _acc = 0;
    _last = _angle(centre, p);
  }

  /// Moves the pointer to [p]. Returns how many stirs were completed by
  /// this move (usually 0 or 1).
  int move(Offset centre, Offset p) {
    final prev = _last;
    final a = _angle(centre, p);
    if (prev == null || a == null) {
      _last = a ?? prev;
      return 0;
    }
    var d = a - prev;
    while (d > math.pi) {
      d -= 2 * math.pi;
    }
    while (d <= -math.pi) {
      d += 2 * math.pi;
    }
    _last = a;
    if (d.abs() >= math.pi - 1e-9) return 0; // half a turn in one step
    _acc += d * 180 / math.pi;
    var count = 0;
    while (_acc.abs() >= minDegrees) {
      _acc -= 360 * _acc.sign;
      count++;
    }
    return count;
  }

  /// The pointer was lifted: a part circle counts for nothing.
  void end() {
    _acc = 0;
    _last = null;
  }

  static double? _angle(Offset c, Offset p) {
    final v = p - c;
    if (v.distanceSquared < 1e-6) return null;
    return math.atan2(v.dy, v.dx);
  }
}
