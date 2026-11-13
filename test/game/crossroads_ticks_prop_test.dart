// Property tests for the crossroads ticks and the missing-part plan.
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/crossroads_ticks.dart';
import 'package:hex_and_herb/game/finale/missing_part.dart';

import '../helpers/prop_test.dart';

ArtifactsState _satchel() => ArtifactsState.fromItems([
      for (final id in [
        'book',
        'herbal_base',
        'magician_part',
        'elixir',
        'candle',
      ])
        ArtifactItem(
            id: id, label: id, image: id, collected: false, gather: false),
    ]);

void main() {
  // Feature: play-clear, Property 10: Crossroads ticks match the parts that were collected
  // **Validates: Requirements 22.2, 22.3, 22.4, 22.5, 23.5, 23.6, 23.7, 26.5**
  propTest('ticks follow what was collected, consuming keeps them', (random) {
    final gen = Gen(random);
    final satchel = _satchel();
    var herbs = false;
    var star = false;
    for (var i = 0; i < gen.intInRange(0, 30); i++) {
      final id = gen.pick(
          ['book', 'herbal_base', 'magician_part', 'elixir', 'candle', 'nope']);
      if (gen.boolean()) {
        satchel.collect(id);
        if (id == 'herbal_base') herbs = true;
        if (id == 'magician_part') star = true;
      } else {
        satchel.consume('satchel', id); // only works for items inside
      }
      final ticks = crossroadsTicks(satchel);
      expect(ticks.herbs, herbs);
      expect(ticks.star, star);
      final filled = (ticks.herbs ? 1 : 0) + (ticks.star ? 1 : 0);
      expect(filled, (herbs ? 1 : 0) + (star ? 1 : 0));
    }
  }, iterations: 200);

  test('the four combinations of the two parts', () {
    for (final herbs in [false, true]) {
      for (final star in [false, true]) {
        final satchel = _satchel();
        if (herbs) satchel.collect('herbal_base');
        if (star) satchel.collect('magician_part');
        final ticks = crossroadsTicks(satchel);
        expect(ticks.herbs, herbs);
        expect(ticks.star, star);
      }
    }
  });

  test('collecting in either order gives the same ticks', () {
    final a = _satchel()
      ..collect('herbal_base')
      ..collect('magician_part');
    final b = _satchel()
      ..collect('magician_part')
      ..collect('herbal_base');
    expect(crossroadsTicks(a), crossroadsTicks(b));
  });

  test('missing part and the signs that pulse', () {
    expect(missingPartFor(herbs: true, star: true), MissingPart.none);
    expect(missingPartFor(herbs: true, star: false), MissingPart.herbsOnly);
    expect(missingPartFor(herbs: false, star: true), MissingPart.starOnly);
    expect(missingPartFor(herbs: false, star: false), MissingPart.neither);
    expect(signsToPulse(MissingPart.none), isEmpty);
    expect(signsToPulse(MissingPart.herbsOnly), {'sign_wizard'});
    expect(signsToPulse(MissingPart.starOnly), {'sign_yaga'});
    expect(signsToPulse(MissingPart.neither), {'sign_wizard', 'sign_yaga'});
  });
}
