// Spec game-start, task 7.4: AudioService gates and error handling.
//
// The service is a singleton and `allowPlayback()` cannot be undone, so the
// "not allowed yet" checks come first in this file (every test file runs in
// its own isolate, so nothing leaks in from other files).
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/audio_service.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/prop_test.dart';

/// The platform channel of audioplayers; every call that reaches it is
/// recorded here instead of making a sound.
const MethodChannel _backend = MethodChannel('xyz.luan/audioplayers');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <String>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_backend, (call) async {
      calls.add(call.method);
      return 1;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_backend, null);
  });

  Future<AudioState> stateWithSound(bool on) async {
    SharedPreferences.setMockInitialValues({'sound_on': on});
    final state = AudioState();
    await state.init();
    return state;
  }

  Future<void> playAll(AudioState state) async {
    const path = 'assets/audio/footsteps.mp3';
    final service = AudioService.instance;
    await service.play(path, state);
    await service.playOnce(path, state);
    await service.loop(path, state);
    await service.playThenLoop(path, path, state, 1, 0.5);
  }

  // Feature: game-start, Property 5: Audio blocked unless explicitly allowed
  // and sound on
  // **Validates: Requirements 8.5, 8.6**
  propTest('Property 5: nothing plays before Play is tapped, whatever the '
      'sound setting', (random) async {
    final state = await stateWithSound(random.nextBool());
    await playAll(state);
    expect(calls, isEmpty);
  }, iterations: 20);

  test('Property 5: after allowPlayback() the sound switch still blocks',
      () async {
    AudioService.instance.allowPlayback();
    final off = await stateWithSound(false);
    await playAll(off);
    expect(calls, isEmpty);
  });

  test('allowed and sound on: play() reaches the audio backend', () async {
    final on = await stateWithSound(true);
    await AudioService.instance.play('assets/audio/footsteps.mp3', on);
    expect(calls, isNotEmpty);
  });

  test('a playback error is caught and does not crash', () async {
    // In the test environment the platform side (path_provider) is missing,
    // so every attempt to start a sound fails with a plugin exception: the
    // service must log it and carry on.
    final on = await stateWithSound(true);
    const path = 'assets/audio/footsteps.mp3';
    final service = AudioService.instance;
    await service.play(path, on);
    await service.playOnce(path, on);
    await service.loop(path, on);
    await service.playThenLoop(path, path, on, 1, 0.5);
    // Still usable afterwards.
    await service.stop();
  });
}
