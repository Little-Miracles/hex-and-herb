import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/audio_service.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('purr and grind point at the planned files', () {
    expect(AudioService.purrSound, 'assets/audio/purr.mp3');
    expect(AudioService.grindSound, 'assets/audio/grind.mp3');
    expect(AudioService.chimeSound, 'assets/audio/academy_chimes.mp3');
    expect(File('assets/audio/academy_chimes.mp3').existsSync(), isTrue);
  });

  test('purr and grind are made in code and stay small', () {
    for (final f in ['assets/audio/purr.mp3', 'assets/audio/grind.mp3']) {
      expect(File(f).existsSync(), isTrue, reason: f);
      expect(File(f).lengthSync(), lessThan(50 * 1024), reason: f);
    }
  });

  test('with the sound off nothing plays and nothing throws', () async {
    AudioService.instance.allowPlayback();
    SharedPreferences.setMockInitialValues({});
    final off = AudioState();
    await off.toggle();
    expect(off.isSoundOn, isFalse);
    expect(await AudioService.instance.playEffect(AudioService.purrSound, off),
        isFalse);
    expect(await AudioService.instance.playEffect(AudioService.grindSound, off),
        isFalse);
  });

  test('with the sound on a missing file plays nothing and throws nothing',
      () async {
    AudioService.instance.allowPlayback();
    final on = AudioState();
    expect(
        await AudioService.instance
            .playEffect('assets/audio/not_there.mp3', on),
        isFalse);
  });
}
