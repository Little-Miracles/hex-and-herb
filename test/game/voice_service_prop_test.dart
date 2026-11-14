// Property test: voice sounds never overlap, and none plays with sound off.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';

import '../helpers/prop_test.dart';

/// A worst-case backend: every play is its own player that keeps going until
/// stop() is called, and stop/play take a moment. A start-then-loop call is ONE
/// player (the loop continues on it). If the service ever starts a sound
/// without stopping the previous one, [maxActive] goes above 1.
class _FakeBackend implements VoiceBackend {
  _FakeBackend(this.delayFor);

  final Duration Function() delayFor;
  final List<String> active = [];
  final List<String> started = [];
  int maxActive = 0;
  bool startedWhileOff = false;

  /// Players that will keep looping until stopped.
  int get loopsActive => active.where((a) => a.contains('_loop')).length;

  void _add(String path, AudioState audio) {
    if (!audio.isSoundOn) startedWhileOff = true;
    active.add(path);
    started.add(path);
    if (active.length > maxActive) maxActive = active.length;
  }

  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {
    await Future<void>.delayed(delayFor());
    _add(assetPath, audio);
  }

  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {
    await Future<void>.delayed(delayFor());
    // One player: it ends up looping, so it is recorded as the loop.
    _add(loopPath, audio);
  }

  @override
  Future<void> stop() async {
    await Future<void>.delayed(delayFor());
    active.clear();
  }
}

const _voices = <String, VoiceDef>{
  'dragon': VoiceDef('voice_dragon', 'voice_dragon_loop'),
  'keeper': VoiceDef('voice_keeper', 'voice_keeper_loop'),
  'vodyanoy': VoiceDef('voice_vodyanoy', 'voice_vodyanoy_loop'),
  'yaga': VoiceDef('laugh_witch_cackle'),
};

const _lineSounds = <String, String>{
  'player_arrival': 'apprentice_sigh',
  'forgot_words': 'apprentice_hm',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  propTest('at most one voice plays at any moment', (random) async {
    final gen = Gen(random);
    SharedPreferences.setMockInitialValues({});
    final audio = AudioState();
    final backend = _FakeBackend(
        () => Duration(microseconds: gen.intInRange(0, 800)));
    final service = VoiceService(backend: backend)
      ..setVoicesForTesting(_voices, lineSounds: _lineSounds);
    final speakers = [..._voices.keys, 'player', 'unknown'];
    final lines = [null, ..._lineSounds.keys, 'rules_1'];

    final pending = <Future<void>>[];
    for (var i = 0; i < gen.intInRange(1, 25); i++) {
      final speaker = gen.pick(speakers);
      if (gen.boolean()) {
        // Rapid fire: several speakers start before the first one is done.
        pending.add(service.speak(speaker, audio, lineKey: gen.pick(lines)));
      } else {
        await service.speak(speaker, audio, lineKey: gen.pick(lines));
      }
      if (gen.intInRange(0, 3) == 0) service.stop(gen.pick(speakers));
      expect(backend.active.length, lessThanOrEqualTo(1));
    }
    await Future.wait(pending);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(backend.maxActive, lessThanOrEqualTo(1));
  });

  propTest('with sound off no voice plays', (random) async {
    final gen = Gen(random);
    SharedPreferences.setMockInitialValues({'sound_on': false});
    final audio = AudioState();
    await audio.init();
    expect(audio.isSoundOn, isFalse);
    final backend = _FakeBackend(() => Duration.zero);
    final service = VoiceService(backend: backend)
      ..setVoicesForTesting(_voices, lineSounds: _lineSounds);
    for (var i = 0; i < gen.intInRange(1, 15); i++) {
      await service.speak(gen.pick(['dragon', 'keeper', 'player', 'x']), audio,
          volume: gen.doubleInRange(0, 1),
          lineKey: gen.pick(['player_arrival', 'forgot_words', 'x']));
      await service.speakFile('voice_vodyanoy', audio);
    }
    expect(backend.started, isEmpty);
  });

  propTest('sound turned off in between: nothing starts after that', (random) async {
    final gen = Gen(random);
    SharedPreferences.setMockInitialValues({});
    final audio = AudioState();
    final backend = _FakeBackend(
        () => Duration(microseconds: gen.intInRange(0, 500)));
    final service = VoiceService(backend: backend)
      ..setVoicesForTesting(_voices);
    final futures = <Future<void>>[];
    for (var i = 0; i < gen.intInRange(1, 10); i++) {
      futures.add(service.speak(gen.pick(['dragon', 'keeper', 'vodyanoy']), audio));
    }
    await audio.toggle(); // off while the calls are still in flight
    await Future.wait(futures);
    expect(backend.startedWhileOff, isFalse);
    expect(backend.maxActive, lessThanOrEqualTo(1));
  });

  propTest('a loop never outlives its bubble', (random) async {
    final gen = Gen(random);
    SharedPreferences.setMockInitialValues({});
    final audio = AudioState();
    final backend = _FakeBackend(
        () => Duration(microseconds: gen.intInRange(0, 600)));
    final service = VoiceService(backend: backend)
      ..setVoicesForTesting(_voices, lineSounds: _lineSounds);
    final speakers = [..._voices.keys, 'player'];
    String? open; // the bubble that is on screen now
    for (var i = 0; i < gen.intInRange(1, 15); i++) {
      final speaker = gen.pick(speakers);
      if (gen.boolean()) {
        await service.speak(speaker, audio);
      } else {
        service.speak(speaker, audio).ignore();
      }
      open = speaker; // a new bubble replaces the one before it
      // While a bubble is open its loop may play; never two sounds.
      await Future<void>.delayed(const Duration(milliseconds: 2));
      expect(backend.active.length, lessThanOrEqualTo(1));
      if (gen.intInRange(0, 2) == 0) {
        service.skipTyping(open); // tap to show the whole text
      }
    }
    // The bubble closes: no loop may be left playing.
    service.stop(open!);
    await Future<void>.delayed(const Duration(milliseconds: 8));
    expect(backend.loopsActive, 0);
    expect(backend.maxActive, lessThanOrEqualTo(1));
  });

  test('a looping voice goes on when the typing is skipped, a short one stops', () async {
    SharedPreferences.setMockInitialValues({});
    final audio = AudioState();
    final backend = _FakeBackend(() => Duration.zero);
    final service = VoiceService(backend: backend)
      ..setVoicesForTesting(_voices, lineSounds: _lineSounds);
    await service.speak('dragon', audio);
    service.skipTyping('dragon');
    await Future<void>.delayed(const Duration(milliseconds: 2));
    expect(backend.loopsActive, 1);
    service.stop('dragon');
    await Future<void>.delayed(const Duration(milliseconds: 2));
    expect(backend.active, isEmpty);

    await service.speak('yaga', audio);
    service.skipTyping('yaga');
    await Future<void>.delayed(const Duration(milliseconds: 2));
    expect(backend.active, isEmpty);
  });

  test('the apprentice plays a human sound only for lines that have one', () async {
    SharedPreferences.setMockInitialValues({});
    final audio = AudioState();
    final backend = _FakeBackend(() => Duration.zero);
    final service = VoiceService(backend: backend)
      ..setVoicesForTesting(_voices, lineSounds: _lineSounds);
    await service.speak('player', audio, lineKey: 'rules_1');
    expect(backend.started, isEmpty);
    await service.speak('player', audio, lineKey: 'player_arrival');
    expect(backend.started, ['assets/audio/apprentice_sigh.mp3']);
  });

  test('the real dialogue.json maps every speaker to an existing sound', () async {
    final service = VoiceService();
    await service.load();
    for (final id in [
      'dragon', 'keeper', 'vodyanoy', 'yaga', 'skeleton',
      'werewolf', 'vampire', 'mummy', 'dragon_road', 'keeper_road',
    ]) {
      expect(service.voices[id], isNotNull, reason: id);
    }
    for (final id in ['dragon', 'dragon_road', 'keeper', 'keeper_close', 'keeper_road', 'vodyanoy']) {
      expect(service.voices[id]!.loop, '${service.voices[id]!.start}_loop', reason: id);
    }
    expect(service.voices['yaga']!.start, 'laugh_witch_cackle');
    expect(service.voices['yaga']!.loop, isNull);
    // The apprentice has no voice of his own, only human line sounds.
    expect(service.voices['player'], isNull);
    expect(service.lineSounds, {
      'player_arrival': 'apprentice_sigh',
      'player_dark': 'apprentice_oh',
      'satchel_idle': 'apprentice_hm',
      'spell_hint': 'apprentice_hm',
      'player_apprentice_1': 'apprentice_oh',
      'player_apprentice_2': 'apprentice_sigh',
      'forgot_words': 'apprentice_hm',
      'rules_8': 'apprentice_hm',
      'player_where_first': 'apprentice_hm',
      'road_apprentice_dark': 'apprentice_oh',
      'road_apprentice_hut': 'apprentice_hm',
      'road_apprentice_inside': 'apprentice_oh',
      'road_apprentice_wizard': 'apprentice_hm',
      'wizard_road_vanished': 'apprentice_oh',
      'wizard_lab_apprentice': 'apprentice_oh',
    });
    // Every named file exists.
    final names = [
      for (final v in service.voices.values) ...[v.start, if (v.loop != null) v.loop!],
      ...service.lineSounds.values,
    ];
    for (final n in names) {
      expect(File('assets/audio/$n.mp3').existsSync(), isTrue, reason: n);
    }
  });
}
