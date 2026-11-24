import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'revisit_config.dart';

/// Where a speaker's bubble tail points and on which side the bubble sits.
@immutable
class SpeakerAnchor {
  const SpeakerAnchor({
    required this.onImage,
    required this.x,
    required this.y,
    required this.side,
    required this.color,
    this.faceW = 0,
    this.faceH = 0,
  });

  /// True: x/y are fractions of the square backdrop; false: of the screen.
  final bool onImage;
  final double x;
  final double y;

  /// 'left', 'right', 'above' or 'player' (bottom centre, tail down).
  final String side;

  /// Rim colour of the bubble.
  final Color color;

  /// The speaker's face as fractions of the screen height (0 = none).
  final double faceW;
  final double faceH;

  bool get isPlayer => side == 'player';
}

/// Loads the crossroads story texts and speaker anchors from
/// `assets/data/crossroads_story.json` and `assets/data/scenes/intro_speakers.json`.
/// The author's text lives only in the JSON.
class StoryData {
  StoryData._();
  static final StoryData instance = StoryData._();

  Map<String, String> _dialogue = const {};
  String _spellHeading = '';
  List<String> _spellLines = const [];
  List<String> _decoys = const [];
  Map<String, SpeakerAnchor> _speakers = const {};
  Map<String, int> _pauses = const {};
  bool _loaded = false;

  /// The keepers who turn the player away from a finished road.
  RevisitConfig _revisit = const RevisitConfig();
  RevisitConfig get revisit => _revisit;

  bool get loaded => _loaded;
  String get spellHeading => _spellHeading;
  List<String> get spellLines => _spellLines;

  /// Scroll II (14 Nov): short charms for Baba Yaga and the Magician.
  String _scroll2Heading = '';
  List<String> _scroll2Lines = const [];
  String get scroll2Heading => _scroll2Heading;
  List<String> get scroll2Lines => _scroll2Lines;

  /// The heading and lines written on a satchel scroll ([itemId] from the
  /// storeroom); null for anything that is not a scroll.
  (String, List<String>)? scrollText(String itemId) => switch (itemId) {
        'crossroads_spell' => (_spellHeading, _spellLines),
        'scroll_2' => (_scroll2Heading, _scroll2Lines),
        _ => null,
      };
  List<String> get decoys => _decoys;

  /// A calm pause between story steps, in milliseconds (data).
  int pauseMs(String key) => _pauses[key] ?? 1000;

  /// The text for [key], or '' (logged) when it is missing; never the key.
  String line(String key) {
    final text = _dialogue[key];
    if (text == null) {
      debugPrint('[StoryData] Miss (key not found): $key');
      return '';
    }
    return text;
  }

  SpeakerAnchor speaker(String id) =>
      _speakers[id] ??
      const SpeakerAnchor(
          onImage: false,
          x: 0.5,
          y: 1.0,
          side: 'above',
          color: Color(0xFF6B4A2B));

  Future<void> load() async {
    if (_loaded) return;
    try {
      final story = jsonDecode(
              await rootBundle.loadString('assets/data/crossroads_story.json'))
          as Map<String, dynamic>;
      _dialogue = {
        for (final e in (story['dialogue'] as Map<String, dynamic>).entries)
          e.key: e.value.toString(),
      };
      _pauses = {
        for (final e in ((story['pauses_ms'] as Map<String, dynamic>?) ?? const {}).entries)
          e.key: (e.value as num).toInt(),
      };
      final spell = story['spell'] as Map<String, dynamic>;
      _spellHeading = spell['heading'].toString();
      _spellLines = [for (final s in spell['lines'] as List) s.toString()];
      _decoys = [for (final s in spell['decoys'] as List) s.toString()];
      final revisit = story['revisit'];
      if (revisit is Map) {
        _revisit = RevisitConfig.fromJson(Map<String, dynamic>.from(revisit));
      }
      final scroll2 = story['scroll_2'];
      if (scroll2 is Map) {
        _scroll2Heading = scroll2['heading']?.toString() ?? '';
        _scroll2Lines = [
          for (final s in (scroll2['lines'] as List? ?? const [])) s.toString()
        ];
      }

      final sp = jsonDecode(await rootBundle
          .loadString('assets/data/scenes/intro_speakers.json'))
          as Map<String, dynamic>;
      _speakers = {
        for (final e in (sp['speakers'] as Map<String, dynamic>).entries)
          e.key: _parseSpeaker(e.value as Map<String, dynamic>),
      };
      _loaded = true;
    } catch (e) {
      debugPrint('[StoryData] could not load story data: $e');
    }
  }

  static SpeakerAnchor _parseSpeaker(Map<String, dynamic> m) => SpeakerAnchor(
        onImage: m['space'] == 'image',
        x: (m['x'] as num).toDouble(),
        y: (m['y'] as num).toDouble(),
        side: m['side'].toString(),
        color: Color(int.parse(m['color'].toString())),
        faceW: m['face'] == null ? 0 : (m['face'][0] as num).toDouble(),
        faceH: m['face'] == null ? 0 : (m['face'][1] as num).toDouble(),
      );
}
