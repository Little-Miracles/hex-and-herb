import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';

import 'hunt_zones.dart';
import 'yaga_kitchen.dart' show KitchenLedger;

/// The three steps of Baba Yaga's hut, in order.
enum HutStep { herbHunt, mortar, done }

/// What a tap on a bundle did.
enum BundleTap { found, alreadyFound, decoyFirst, decoyAgain, ignored }

/// Where the cat's eyes are in the hut picture (picture pixels).
class CatEyesCfg {
  const CatEyesCfg({
    this.x = 1079,
    this.y = 160,
    this.gap = 10,
    this.radius = 3,
    this.imageW = 1536,
    this.imageH = 719,
  });
  final double x, y, gap, radius, imageW, imageH;
}

/// Numbers and texts of the herb hunt. The data file builds it (see
/// `huntFromJson`); tests build it with [HuntConfig.forTesting].
class HuntConfig {
  const HuntConfig({
    required this.zones,
    this.grindSteps = 10,
    this.pointsHerb = 5,
    this.pointsDecoy = 1,
    this.pointsDone = 15,
    this.pointsBase = 20,
    this.doneItems = const ['ginger', 'turmeric', 'aloe'],
    this.texts = const {},
    this.swayHerbIds = const {},
    this.catEyes = const CatEyesCfg(),
    this.tableViewX = 0.5,
    this.mortarGlideMs = 900,
    this.circleDeg = 330,
    this.tapMaxMs = 300,
    this.tapMaxMovePx = 10,
    this.maxLeafBits = 30,
    this.leafLifeMs = 2000,
    this.minHitPx = 44,
    this.decoyBubbleMs = 2000,
    this.flyToSlotMs = 450,
    this.pourMs = 700,
    this.pouchFlyMs = 1000,
  });

  /// The seven zones of the design (3 right, 4 decoys), same numbers as the
  /// data file.
  factory HuntConfig.forTesting() => const HuntConfig(zones: [
        HuntZone('thyme', true, Rect.fromLTRB(640, 95, 681, 195)),
        HuntZone('wormwood', false, Rect.fromLTRB(683, 95, 719, 205)),
        HuntZone('rosemary', true, Rect.fromLTRB(721, 105, 744, 190)),
        HuntZone('garlic', false, Rect.fromLTRB(746, 95, 796, 195)),
        HuntZone('marjoram', true, Rect.fromLTRB(798, 105, 838, 205)),
        HuntZone('dill', false, Rect.fromLTRB(1005, 55, 1040, 125)),
        HuntZone('hops', false, Rect.fromLTRB(1042, 60, 1076, 130)),
      ]);

  final List<HuntZone> zones;
  final int grindSteps;
  final int pointsHerb, pointsDecoy, pointsDone, pointsBase;

  /// The satchel herbs that are paid when the hut is done.
  final List<String> doneItems;

  /// Journal texts by key (`herb_found_<id>`, `decoy_<id>`, `base_ready`).
  final Map<String, String> texts;

  /// Zone id -> id of the swaying bundle in `herbs` (same picture region).
  final Map<String, String> swayHerbIds;
  final CatEyesCfg catEyes;

  /// Where the camera looks at the table (0 = left edge, 1 = right edge).
  final double tableViewX;
  final int mortarGlideMs;
  final double circleDeg;
  final int tapMaxMs;
  final double tapMaxMovePx;
  final int maxLeafBits, leafLifeMs;
  final double minHitPx;
  final int decoyBubbleMs;

  /// A found bundle flies to its strip slot in this time (400 to 800 ms).
  final int flyToSlotMs;

  /// The pouch animation: herbs pour, then the pouch flies (at most 2 s in all).
  final int pourMs, pouchFlyMs;

  HuntZone? zone(String id) {
    for (final z in zones) {
      if (z.id == id) return z;
    }
    return null;
  }

  Iterable<String> get rightIds => zones.where((z) => z.right).map((z) => z.id);

  String text(String key) => texts[key] ?? '';
}

/// Rules of the hut quest without any UI: find the three right bundles, grind
/// them, collect the reward. The step only moves forward, one at a time; an
/// event of another step is ignored.
class HutSteps extends ChangeNotifier {
  HutSteps(this.cfg, this.ledger);

  final HuntConfig cfg;
  final KitchenLedger ledger;

  HutStep _step = HutStep.herbHunt;
  final Set<String> _found = <String>{};
  final Set<String> _penalised = <String>{};
  int _grind = 0;
  bool _rewards = false;
  bool _introSeen = false;

  HutStep get step => _step;
  int get stepIndex => _step.index;
  Set<String> get found => Set<String>.unmodifiable(_found);
  Set<String> get penalised => Set<String>.unmodifiable(_penalised);
  int get grindSteps => _grind;
  bool get mortarOpen => _step == HutStep.mortar;
  bool get rewardsGiven => _rewards;

  /// True once the herb hunt has started after Baba Yaga's intro. Leaving
  /// before that keeps it false, so the next entry repeats the intro.
  bool get introSeen => _introSeen;

  void markIntroSeen() {
    if (_introSeen) return;
    _introSeen = true;
    notifyListeners();
  }

  /// Bundle [zoneId] was tapped (only counts while the step is herbHunt).
  BundleTap tapBundle(String zoneId) {
    final z = cfg.zone(zoneId);
    if (z == null || _step != HutStep.herbHunt) return BundleTap.ignored;
    if (z.right) {
      if (!_found.add(z.id)) return BundleTap.alreadyFound;
      ledger.record('yaga_got_${z.id}',
          text: cfg.text('herb_found_${z.id}'), points: cfg.pointsHerb);
      if (_found.length >= cfg.rightIds.length) _step = HutStep.mortar;
      notifyListeners();
      return BundleTap.found;
    }
    if (!_penalised.add(z.id)) return BundleTap.decoyAgain;
    ledger.record('yaga_wrong_${z.id}',
        text: cfg.text('decoy_${z.id}'), points: -cfg.pointsDecoy);
    notifyListeners();
    return BundleTap.decoyFirst;
  }

  /// One grind step. False when the step is not mortar.
  bool grind() {
    if (_step != HutStep.mortar) return false;
    _grind++;
    if (_grind >= cfg.grindSteps) {
      _grind = cfg.grindSteps;
      _step = HutStep.done;
    }
    notifyListeners();
    return true;
  }

  /// Pays the herbs and the base once. Safe to call again.
  void payDoneRewards() {
    if (_step != HutStep.done || _rewards) return;
    _rewards = true;
    final each = cfg.doneItems.isEmpty ? 0 : cfg.pointsDone ~/ cfg.doneItems.length;
    for (final item in cfg.doneItems) {
      ledger.record('yaga_got_$item', text: cfg.text('herb_found_$item'), points: each);
    }
    ledger.record('yaga_base', text: cfg.text('base_ready'), points: cfg.pointsBase);
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
        'v': 2,
        'step': _step.name,
        'found': _found.toList()..sort(),
        'penalised': _penalised.toList()..sort(),
        'grind': _grind,
        'rewards': _rewards,
        'introSeen': _introSeen,
      };

  /// Restores what [toJson] wrote. The old format (`gathered`, no `v`) becomes
  /// done when [baseTaskDone], else herbHunt. Anything unreadable is "no
  /// save". Never throws and never touches the journal.
  void restore(Object? raw, {required bool baseTaskDone}) {
    _reset();
    if (raw is Map) {
      try {
        if (raw['v'] == 2) {
          _restoreNew(raw);
        } else if (raw.containsKey('gathered') && !raw.containsKey('v')) {
          if (baseTaskDone) _setDone(rewards: true);
        }
      } catch (e) {
        debugPrint('[HutSteps] could not restore: $e');
        _reset();
      }
    }
    notifyListeners();
  }

  void _reset() {
    _step = HutStep.herbHunt;
    _found.clear();
    _penalised.clear();
    _grind = 0;
    _rewards = false;
    _introSeen = false;
  }

  void _setDone({required bool rewards}) {
    _found.addAll(cfg.rightIds);
    _grind = cfg.grindSteps;
    _step = HutStep.done;
    _rewards = rewards;
    _introSeen = true;
  }

  void _restoreNew(Map raw) {
    final right = cfg.rightIds.toSet();
    final decoys = cfg.zones.where((z) => !z.right).map((z) => z.id).toSet();
    final name = raw['step'];
    final saved = HutStep.values.where((s) => s.name == name);
    if (saved.isEmpty) return;
    for (final f in raw['found'] as List) {
      if (right.contains(f)) _found.add(f as String);
    }
    for (final p in raw['penalised'] as List) {
      if (decoys.contains(p)) _penalised.add(p as String);
    }
    final g = raw['grind'];
    final grind = g is int ? g.clamp(0, cfg.grindSteps) : 0;
    // A step needs what leads to it; a saved step that is too far is lowered.
    var step = saved.first;
    if (_found.length < right.length) step = HutStep.herbHunt;
    if (step == HutStep.herbHunt && _found.length == right.length) {
      step = HutStep.mortar;
    }
    if (step == HutStep.done && grind < cfg.grindSteps) step = HutStep.mortar;
    if (step == HutStep.mortar && grind >= cfg.grindSteps) step = HutStep.done;
    _step = step;
    _grind = step == HutStep.herbHunt ? 0 : grind;
    _rewards = step == HutStep.done && raw['rewards'] == true;
    _introSeen = step != HutStep.herbHunt || raw['introSeen'] == true;
  }
}
