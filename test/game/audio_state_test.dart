// Spec game-start, task 7.3: AudioState toggle and persistence.
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/prop_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Feature: game-start, Property 3: Sound toggle idempotence
  // **Validates: Requirement 8.3**
  propTest('Property 3: toggling twice leaves the sound setting unchanged',
      (random) async {
    final initial = random.nextBool();
    SharedPreferences.setMockInitialValues({'sound_on': initial});
    final state = AudioState();
    await state.init();
    expect(state.isSoundOn, initial);

    await state.toggle();
    expect(state.isSoundOn, !initial);
    await state.toggle();
    expect(state.isSoundOn, initial);
  });

  // Feature: game-start, Property 4: Audio persistence round-trip
  // **Validates: Requirement 8.4**
  propTest('Property 4: the sound setting survives a restart', (random) async {
    final target = random.nextBool();
    SharedPreferences.setMockInitialValues({});
    final first = AudioState();
    await first.init();
    if (first.isSoundOn != target) await first.toggle();
    expect(first.isSoundOn, target);

    // "Restart": a fresh object reads the same stored preferences.
    final second = AudioState();
    await second.init();
    expect(second.isSoundOn, target);
  });

  test('sound is on by default when nothing was saved', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AudioState();
    expect(state.isSoundOn, isTrue);
    await state.init();
    expect(state.isSoundOn, isTrue);
  });

  test('toggle() notifies listeners', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AudioState();
    var calls = 0;
    state.addListener(() => calls++);
    await state.toggle();
    expect(calls, 1);
  });
}
