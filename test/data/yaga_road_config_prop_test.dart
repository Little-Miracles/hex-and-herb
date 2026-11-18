import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/data/yaga_road_texts.dart';

import '../helpers/prop_test.dart';

const String _assetFile = 'assets/data/scenes/yaga_road.json';

Map<String, dynamic> _realJson() =>
    jsonDecode(File(_assetFile).readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> _copy(Map<String, dynamic> m) =>
    jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

/// A random point as a two-item list of fractions.
List<double> _pt(Gen g) =>
    [g.doubleInRange(0.01, 0.99), g.doubleInRange(0.01, 0.99)];

List<List<double>> _pts(Gen g, int max) =>
    List.generate(g.intInRange(1, max), (_) => _pt(g));

/// Random min/max pair with min <= max inside [lo, hi].
List<int> _span(Gen g, int lo, int hi) {
  final a = g.intInRange(lo, hi);
  return [a, g.intInRange(a, hi)];
}

/// A random config as JSON, with every value inside the parser's ranges.
Map<String, dynamic> _randomJson(Gen g) {
  final j = _copy(_realJson());
  double frac() => g.doubleInRange(0.01, 0.99);
  const layouts = kRoadLayouts;

  final road = j['road'] as Map<String, dynamic>;
  road['backdrop'] = 'assets/images/${g.word()}.webp';
  road['fadeInSec'] = g.doubleInRange(0.1, 3);
  road['focus'] = {for (final l in layouts) l: _pt(g)};
  road['fog'] = {
    'coverTop': frac(),
    'startOpacity': g.doubleInRange(0.8, 1.0),
    'reducePerStep': g.doubleInRange(0.1, 0.3),
    'layers': List.generate(
      g.intInRange(3, 4),
      (_) => {
        'speed': g.doubleInRange(0.01, 0.2),
        'sway': frac(),
        'opacity': frac(),
        'billows': g.intInRange(3, 10),
        'size': g.doubleInRange(0.1, 0.5),
      },
    ),
  };
  final stepCount = g.intInRange(1, 5);
  road['steps'] = {
    'count': stepCount,
    'timesMs': List.generate(stepCount, (_) => g.intInRange(1, 3000)),
    'footstepsLeadMs': g.intInRange(0, 500),
    'footstepsStopMs': g.intInRange(1, 4000),
    'cameraMs': g.intInRange(1, 2000),
    'cameraRise': frac(),
    'cameraZoom': frac(),
  };
  road['footprints'] = _pts(g, 5);

  final dark = j['dark'] as Map<String, dynamic>;
  dark['candleOutSec'] = g.doubleInRange(0.1, 2);
  dark['windLeadMs'] = g.intInRange(1, 3000);
  final prints = _span(g, 4, 6);
  final gaps = _span(g, 1, 1500);
  dark['handPrints'] = {
    'min': prints[0],
    'max': prints[1],
    'gapMinMs': gaps[0],
    'gapMaxMs': gaps[1],
    'left': _pts(g, 4),
    'right': _pts(g, 4),
  };
  dark['ghost'] = {
    'seconds': g.doubleInRange(2, 4),
    'fps': g.intInRange(1, 60),
    'height': frac(),
    'y': frac(),
  };

  final ropes = j['ropes'] as Map<String, dynamic>;
  final pull = g.doubleInRange(0.05, 0.2);
  final minY = g.doubleInRange(0.05, 0.2);
  final startSpeed = g.doubleInRange(0.01, 0.05);
  final base = minY + pull + 0.05;
  ropes['timerSeconds'] = g.doubleInRange(1, 60);
  ropes['ropes'] = [
    for (var i = 0; i < 3; i++)
      {'x': frac(), 'length': base + i * 0.15 + g.doubleInRange(0, 0.1)},
  ];
  ropes['pullDistance'] = pull;
  ropes['tapTolerance'] = frac();
  ropes['climbStartSpeed'] = startSpeed;
  ropes['climbSpeed'] = startSpeed + g.doubleInRange(0.01, 0.2);
  ropes['climbRampSec'] = g.doubleInRange(0.1, 3);
  ropes['minY'] = minY;
  ropes['lowerSec'] = g.doubleInRange(0.1, 2);
  ropes['appearDelaySec'] = g.doubleInRange(0.1, 2);
  ropes['scrambleSec'] = g.doubleInRange(0.1, 2);
  ropes['restartPauseSec'] = g.doubleInRange(0.1, 3);
  ropes['creatureHeight'] = frac();
  ropes['bubbleSpeakerColor'] =
      '0xFF${g.intInRange(0, 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  ropes['candle'] = {
    'heightPx': g.doubleInRange(8, 200),
    'gapPx': g.doubleInRange(0, 100),
  };
  ropes['pullBubbleMs'] = g.intInRange(1, 5000);
  ropes['hint'] = {
    'breathSec': g.doubleInRange(0.5, 5),
    'handMs': g.intInRange(1, 5000),
  };
  final softAfter = g.intInRange(1, 10);
  final softGlow = g.doubleInRange(0, 0.5);
  ropes['assist'] = {
    'softAfter': softAfter,
    'strongAfter': softAfter + g.intInRange(0, 10),
    'softGlow': softGlow,
    'strongGlow': softGlow + g.doubleInRange(0, 0.5),
    'pulseSec': g.doubleInRange(0.3, 3),
    'wiggleMs': g.intInRange(1, 2000),
    'wiggleDeg': g.doubleInRange(0, 30),
  };

  final glade = j['glade'] as Map<String, dynamic>;
  glade['ringsSec'] = g.doubleInRange(0.5, 4);
  Map<String, dynamic> clip() => {
        'dir': 'assets/images/${g.word()}',
        'prefix': g.word(),
        'count': g.intInRange(1, 80),
        'fps': g.intInRange(1, 60),
      };
  glade['wait'] = clip();
  glade['turn'] = clip();
  glade['door'] = {
    'x': frac(),
    'y': frac(),
    'size': frac(),
    'pulseSec': g.doubleInRange(0.5, 4),
  };
  glade['imageCacheMiB'] = g.intInRange(1, 512);
  glade['turnWaitMaxMs'] = g.intInRange(1, 20000);
  glade['spellCards'] = {
    'glowMs': g.intInRange(1, 3000),
    'fadeMs': g.intInRange(1, 3000),
    'wobbleMs': g.intInRange(1, 3000),
    'wobblePx': g.doubleInRange(0, 24),
  };

  final wrong = j['wrong'] as Map<String, dynamic>;
  wrong['flashMs'] = g.intInRange(1, 1000);
  wrong['afterFlashMs'] = g.intInRange(1, 1000);
  wrong['fadeBackMs'] = g.intInRange(1, 1500);
  wrong['lines'] = g.boolean() ? <String>[] : List.generate(3, (_) => g.sentence());

  final wiz = j['wizardRoad'] as Map<String, dynamic>;
  wiz['backdrop'] = 'assets/images/${g.word()}.webp';
  wiz['fadeMs'] = g.intInRange(300, 800);
  wiz['balcony'] = _pt(g);
  wiz['clouds'] = _pt(g);
  final lMin = _span(g, 2, 3);
  final flash = _span(g, 1, 150);
  final gap = _span(g, 1, 900);
  final shake = _span(g, 1, 600);
  wiz['lightning'] = {
    'min': lMin[0],
    'max': lMin[1],
    'flashMinMs': flash[0],
    'flashMaxMs': flash[1],
    'gapMinMs': gap[0],
    'gapMaxMs': gap[1],
    'shakeMinMs': shake[0],
    'shakeMaxMs': shake[1],
    'shakePx': g.doubleInRange(0, 12),
    'darken': frac(),
    'flashOpacity': g.doubleInRange(0, 0.6),
  };
  wiz['whirlMs'] = g.intInRange(1, 1500);
  wiz['fadeToCrossroadsMs'] = g.intInRange(1, 1500);
  wiz['bats'] = {
    'image': 'assets/images/${g.word()}.webp',
    'count': g.intInRange(1, 4),
    'height': g.doubleInRange(0.01, 0.2),
    'flapHz': g.doubleInRange(1, 12),
    'flapMin': g.doubleInRange(0.5, 1),
    'centerDx': g.doubleInRange(-0.3, 0.3),
    'centerDy': g.doubleInRange(-0.3, 0.3),
    'radiusX': g.doubleInRange(0.02, 0.3),
    'radiusY': g.doubleInRange(0.01, 0.2),
    'radiusStep': g.doubleInRange(0, 0.1),
  };

  final hut = j['hut'] as Map<String, dynamic>;
  hut['backdrop'] = 'assets/images/${g.word()}.webp';
  hut['openFadeMs'] = g.intInRange(500, 1000);
  hut['focusX'] = {for (final l in layouts) l: frac()};
  hut['pan'] = {
    'enabled': g.boolean(),
    'windowX': frac(),
    'fireX': frac(),
    'periodSec': g.doubleInRange(1, 30),
  };
  hut['fire'] = _pt(g);
  hut['cauldron'] = _pt(g);
  hut['lantern'] = _pt(g);
  hut['fireParticles'] = g.intInRange(0, 14);
  hut['steamParticles'] = g.intInRange(0, 14);
  hut['lanternGlowSec'] = g.doubleInRange(0.5, 5);

  j['sounds'] = {
    for (final k in kRoadSoundNames) k: g.doubleInRange(0.1, 6),
    if (g.boolean()) 'extra_${g.word()}': g.doubleInRange(0.1, 6),
  };
  j['texts'] = {
    for (final k in kRoadTextKeys) k: '${g.sentence()}\u2026 ${g.sentence()}!',
    if (g.boolean()) 'extra_${g.word()}': g.sentence(),
  };
  return j;
}

/// Reads a nested value following [path] (map keys and list indexes).
dynamic _at(dynamic root, List<Object> path) {
  var cur = root;
  for (final p in path) {
    cur = p is int ? (cur as List)[p] : (cur as Map)[p];
  }
  return cur;
}

class _Case {
  const _Case(this.path);
  final List<Object> path;

  /// Dotted name the parser reports, e.g. `ropes.ropes[1].length`.
  String get field {
    final b = StringBuffer();
    for (final p in path) {
      if (p is int) {
        b.write('[$p]');
      } else {
        if (b.isNotEmpty) b.write('.');
        b.write(p);
      }
    }
    return b.toString();
  }
}

const List<_Case> _cases = [
  _Case(['scene']),
  _Case(['note']),
  _Case(['road']),
  _Case(['road', 'backdrop']),
  _Case(['road', 'fadeInSec']),
  _Case(['road', 'focus', 'landscape']),
  _Case(['road', 'fog', 'startOpacity']),
  _Case(['road', 'fog', 'reducePerStep']),
  _Case(['road', 'fog', 'layers']),
  _Case(['road', 'fog', 'layers', 0, 'billows']),
  _Case(['road', 'fog', 'layers', 2, 'size']),
  _Case(['road', 'steps', 'timesMs']),
  _Case(['road', 'footprints']),
  _Case(['dark', 'candleOutSec']),
  _Case(['dark', 'handPrints', 'min']),
  _Case(['dark', 'handPrints', 'left']),
  _Case(['dark', 'ghost']),
  _Case(['dark', 'ghost', 'seconds']),
  _Case(['ropes', 'timerSeconds']),
  _Case(['ropes', 'ropes']),
  _Case(['ropes', 'ropes', 1, 'length']),
  _Case(['ropes', 'ropes', 2, 'x']),
  _Case(['ropes', 'pullDistance']),
  _Case(['ropes', 'minY']),
  _Case(['ropes', 'climbSpeed']),
  _Case(['ropes', 'candle']),
  _Case(['ropes', 'candle', 'heightPx']),
  _Case(['ropes', 'hint', 'handMs']),
  _Case(['ropes', 'pullBubbleMs']),
  _Case(['ropes', 'assist']),
  _Case(['ropes', 'assist', 'strongAfter']),
  _Case(['ropes', 'assist', 'wiggleMs']),
  _Case(['glade', 'spellCards', 'wobbleMs']),
  _Case(['glade', 'turnWaitMaxMs']),
  _Case(['wizardRoad', 'lightning', 'flashOpacity']),
  _Case(['road', 'steps', 'footstepsLeadMs']),
  _Case(['glade', 'ringsSec']),
  _Case(['glade', 'wait', 'prefix']),
  _Case(['glade', 'turn', 'count']),
  _Case(['glade', 'door', 'pulseSec']),
  _Case(['glade', 'imageCacheMiB']),
  _Case(['wrong', 'flashMs']),
  _Case(['wrong', 'lines']),
  _Case(['wizardRoad', 'backdrop']),
  _Case(['wizardRoad', 'balcony']),
  _Case(['wizardRoad', 'lightning', 'shakePx']),
  _Case(['wizardRoad', 'whirlMs']),
  _Case(['wizardRoad', 'bats']),
  _Case(['wizardRoad', 'bats', 'flapHz']),
  _Case(['hut', 'pan', 'enabled']),
  _Case(['hut', 'focusX', 'phonePortrait']),
  _Case(['hut', 'fire']),
  _Case(['hut', 'lanternGlowSec']),
  _Case(['sounds']),
  _Case(['sounds', 'thunder']),
  _Case(['texts']),
  _Case(['texts', 'spell']),
  _Case(['texts', 'keeper_anger']),
];

/// The three helper lines and the other texts, as the author wrote them
/// (requirements 8.3, 9, 10 and 5).
const List<String> _authorWrongLines = [
  'Ha! The forest spun you round. Try again!',
  'Wrong rope, little one! The spiders are laughing.',
  'Back already? The hut won\'t come to you by itself!',
];

const Map<String, String> _authorTexts = {
  'apprentice_dark': 'Oh! Where did the light go? What\'s happening?',
  'creature_pull': 'Pull me!',
  'apprentice_hut':
      'A hut on chicken legs\u2026 I know the words! But which ones?',
  'apprentice_wrong_1': 'Hm\u2026 not those words.',
  'apprentice_wrong_2': 'The hut just snorted at me!',
  'apprentice_wrong_3': 'Wrong words \u2014 think again!',
  'rope_hint':
      'Three creatures know the way. Choose one and pull it down before the candle burns out!',
  'spell':
      'Little hut, little hut, turn your face to me and your back to the forest!',
  'spell_wrong_front':
      'Little hut, little hut, turn your face to the forest and your back to me!',
  'spell_wrong_moon':
      'Little hut, little hut, turn your face to the sea and your back to the moon!',
  'spell_wrong_hop':
      'Little hut, little hut, hop on one leg and dance for me!',
  'apprentice_inside':
      'Baba Yaga\'s hut\u2026 herbs, smoke \u2014 and somebody\'s eyes in the dark.',
  'apprentice_wizard':
      'Oops! This is the Wizard\'s castle\u2026 I was going to Baba Yaga!',
  'btn_go_on': 'Go on to the Wizard',
  'btn_crossroads': 'Back to the crossroads',
  'btn_back_yaga': 'Back to Baba Yaga',
  'wizard_angry': 'Who dares to come to my castle uninvited?!',
  'dragon_anger': 'You hop from road to road like a grasshopper!',
  'keeper_anger':
      'You were going to Baba Yaga. Dawn is coming, and your book is still empty!',
};

void main() {
  setUp(() => YagaRoadConfig.lastGood = null);
  tearDown(() => YagaRoadConfig.lastGood = null);

  // Feature: yaga-road, Property 10: Config round trip
  // Validates: Requirements 1.2, 1.6, 11.9
  propTest('Property 10: config round trip', (random) {
    final config = YagaRoadConfig.fromJson(_randomJson(Gen(random)));
    final back = YagaRoadConfig.fromJson(
      jsonDecode(jsonEncode(config.toJson())) as Map<String, dynamic>,
    );
    expect(back, config);
    expect(back.hashCode, config.hashCode);
  }, iterations: 200);

  // Feature: yaga-road, Property 11: Invalid config names the field and the kind
  // Validates: Requirements 1.7, 12.7, 12.8
  propTest('Property 11: invalid config names the field and the kind',
      (random) async {
    final g = Gen(random);
    final good = await YagaRoadConfig.load(
      source: jsonEncode(_randomJson(g)),
    );
    expect(YagaRoadConfig.lastGood, same(good));

    final c = g.pick(_cases);
    final broken = _copy(_randomJson(g));
    final parent = _at(broken, c.path.sublist(0, c.path.length - 1));
    final last = c.path.last;
    final remove = g.boolean();
    if (remove) {
      if (last is int) {
        (parent as List)[last] = null;
      } else {
        (parent as Map).remove(last);
      }
    } else {
      // A bool is the wrong type for every field except the one flag.
      (parent as Map)[last] = last == 'enabled' ? 'bad' : false;
    }

    await expectLater(
      YagaRoadConfig.load(source: jsonEncode(broken)),
      throwsA(
        isA<YagaRoadConfigError>()
            .having((e) => e.field, 'field', c.field)
            .having((e) => e.kind, 'kind',
                remove ? YagaRoadErrorKind.missing : YagaRoadErrorKind.invalid),
      ),
    );
    expect(YagaRoadConfig.lastGood, same(good));
  }, iterations: 200);

  test('Property 11: unreadable text and non-object root are invalid', () async {
    for (final source in ['{ not json', '[1, 2]']) {
      await expectLater(
        YagaRoadConfig.load(source: source),
        throwsA(isA<YagaRoadConfigError>()
            .having((e) => e.field, 'field', 'root')
            .having((e) => e.kind, 'kind', YagaRoadErrorKind.invalid)),
      );
      expect(YagaRoadConfig.lastGood, isNull);
    }
  });

  // Feature: yaga-road, Property 12: Text fidelity
  // Validates: Requirements 1.6, 11.8
  propTest('Property 12: present keys resolve exactly, removed keys show TODO',
      (random) {
    final g = Gen(random);
    final config = YagaRoadConfig.fromJson(_randomJson(g));
    final removed = <String>{
      for (final k in kRoadTextKeys)
        if (g.boolean()) k,
    };
    final partial = YagaRoadConfig(
      scene: config.scene,
      note: config.note,
      road: config.road,
      dark: config.dark,
      ropes: config.ropes,
      glade: config.glade,
      wrong: config.wrong,
      wizardRoad: config.wizardRoad,
      hut: config.hut,
      sounds: config.sounds,
      texts: {
        for (final e in config.texts.entries)
          if (!removed.contains(e.key)) e.key: e.value,
      },
    );
    for (final k in kRoadTextKeys) {
      final expected =
          removed.contains(k) ? 'TODO: text from author' : config.texts[k];
      expect(YagaRoadTexts.resolve(k, config: partial), expected);
    }
    expect(YagaRoadTexts.resolve('no_such_key_${g.word()}', config: partial),
        YagaRoadTexts.missing);

    // Without an explicit config the last good one is used.
    YagaRoadConfig.lastGood = partial;
    for (final k in kRoadTextKeys) {
      expect(YagaRoadTexts.resolve(k),
          removed.contains(k) ? YagaRoadTexts.missing : config.texts[k]);
    }
  }, iterations: 100);

  test('Property 12: no config at all shows the TODO marker', () {
    expect(YagaRoadTexts.missing, 'TODO: text from author');
    for (final k in kRoadTextKeys) {
      expect(YagaRoadTexts.resolve(k), 'TODO: text from author');
    }
  });

  test('the real yaga_road.json parses and holds the author wording', () async {
    final config =
        await YagaRoadConfig.load(source: File(_assetFile).readAsStringSync());
    expect(YagaRoadConfig.lastGood, same(config));
    expect(config.wrong.lines, _authorWrongLines);
    for (final e in _authorTexts.entries) {
      expect(config.texts[e.key], e.value, reason: e.key);
      expect(YagaRoadTexts.resolve(e.key, config: config), e.value);
    }
    expect(config.texts.keys.toSet(), containsAll(kRoadTextKeys));
  });
}
