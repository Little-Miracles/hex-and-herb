import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'yaga_kitchen_config.dart' show kMissingText;

/// `assets/data/play_clear.json`: the rules and texts shared by the hut, the
/// laboratory and the crossroads. Parsing is tolerant: a wrong value falls
/// back to a safe default, a missing text shows the author marker.
class PlayClearConfig {
  const PlayClearConfig({
    this.idleMs = 6000,
    this.pulsePeriodMs = 1600,
    this.pulseFadeMs = 250,
    this.doneGapMaxMs = 2000,
    this.handHideMs = 250,
    this.goalGapPx = 4,
    this.goalTopGapPx = 2,
    this.goalSwitchMs = 250,
    this.goalMaxLinesPhone = 2,
    this.signPulseMaxMs = 10000,
    this.texts = const {},
  });

  static const String assetPath = 'assets/data/play_clear.json';

  /// The last config that loaded.
  static PlayClearConfig? lastGood;

  final int idleMs, pulsePeriodMs, pulseFadeMs, doneGapMaxMs, handHideMs;
  final double goalGapPx, goalTopGapPx;
  final int goalSwitchMs;
  final int goalMaxLinesPhone, signPulseMaxMs;
  final Map<String, String> texts;

  /// A text by key; a missing key shows the author marker.
  String text(String key) => texts[key] ?? kMissingText;

  factory PlayClearConfig.fromJson(Object? raw) {
    final j = _m(raw);
    final pulse = _m(j['pulse']);
    return PlayClearConfig(
      idleMs: _i(j['idleMs'], 6000),
      pulsePeriodMs: _i(pulse['periodMs'], 1600),
      pulseFadeMs: _i(pulse['fadeMs'], 250),
      doneGapMaxMs: _i(pulse['doneGapMaxMs'], 2000),
      handHideMs: _i(_m(j['hand'])['hideMs'], 250),
      goalGapPx: _i(_m(j['goalLine'])['gapPx'], 4).toDouble(),
      goalTopGapPx: _i(_m(j['goalLine'])['topGapPx'], 2).toDouble(),
      goalSwitchMs: _i(_m(j['goalLine'])['switchMs'], 250),
      goalMaxLinesPhone: _i(_m(j['goalLine'])['maxLinesPhone'], 2),
      signPulseMaxMs: _i(j['signPulseMaxMs'], 10000),
      texts: {
        for (final e in _m(j['texts']).entries)
          if (e.value is String) e.key: e.value as String,
      },
    );
  }

  /// Reads the asset once; [source] is for tests. Null when unreadable.
  static Future<PlayClearConfig?> load({String? source}) async {
    final cached = lastGood;
    if (cached != null && source == null) return cached;
    try {
      final text = source ?? await rootBundle.loadString(assetPath);
      final parsed = PlayClearConfig.fromJson(jsonDecode(text));
      lastGood = parsed;
      return parsed;
    } catch (e) {
      debugPrint('$assetPath could not be read: $e');
      return null;
    }
  }
}

Map<String, dynamic> _m(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

int _i(Object? v, int dflt) => v is num && v.isFinite ? v.toInt() : dflt;
