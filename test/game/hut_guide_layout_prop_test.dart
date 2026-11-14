// Property test: Baba Yaga never stands on the exit door when the other
// edge is free of it (15 Nov).
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/yaga_kitchen_config.dart';
import 'package:hex_and_herb/game/hut_guide_layout.dart';
import 'package:hex_and_herb/game/hut_hit.dart';
import '../helpers/prop_test.dart';

void main() {
  propTest('the side that does not cover the door is chosen', (random) {
    final gen = Gen(random);
    const pose = GuidePoseCfg(
        'p', Size(200, 400), Offset(0.5, 0.2), Offset(0.3, 0.2));
    final cfg = GuideCfg(5, gen.doubleInRange(0.3, 0.6), 900, 150, 850, pose,
        pose);
    final map = PictureMap(const Size(1000, 1000), Alignment.center,
        const Size(1000, 1000));
    final coveredSide = gen.boolean() ? 'left' : 'right';
    final sprite = GuideLayout.compute(map, cfg, pose, coveredSide).sprite;
    // A door inside the sprite of the covered side.
    final door = Rect.fromCenter(
        center: sprite.center, width: sprite.width / 2, height: 40);
    final other = coveredSide == 'left' ? 'right' : 'left';
    expect(GuideLayout.compute(map, cfg, pose, other).sprite.overlaps(door),
        isFalse);
    expect(chooseGuideSide(map, cfg, const [], door: door), other);
  });
}
