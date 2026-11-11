import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/road_sfx.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/prop_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Feature: yaga-road, Property 17: Sound gating
  // Validates: Requirements 2.11, 11.3, 11.4
  propTest('Property 17: sound gating', (random) async {
    final gen = Gen(random);
    SharedPreferences.setMockInitialValues({});
    final audio = AudioState();
    await audio.init();

    final played = <String>[];
    var stops = 0;
    final sfx = RoadSfx(
      audio: audio,
      seconds: const {},
      play: (path, _) async => played.add(path),
      stop: () async => stops++,
      stopVoice: () {},
    );

    final expectedPlays = <String>[];
    var expectedStops = 0;
    final steps = gen.intInRange(1, 30);
    for (var i = 0; i < steps; i++) {
      if (gen.boolean()) {
        final name = gen.word();
        final wasOn = audio.isSoundOn;
        await sfx.play(name);
        if (wasOn) expectedPlays.add('assets/audio/$name.mp3');
      } else {
        final wasOn = audio.isSoundOn;
        await audio.toggle();
        if (wasOn) expectedStops++;
      }
      expect(played, expectedPlays);
      expect(stops, expectedStops);
    }
    sfx.dispose();
  });
}
