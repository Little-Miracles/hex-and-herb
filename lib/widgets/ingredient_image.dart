import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'kitchen_vessels.dart';
import 'placeholder_asset.dart';

/// File names that differ from the ingredient id.
const Map<String, String> kIngredientFiles = {
  'aloe_gel': 'aloe_gel_cubes',
  'aloe_leaf': 'aloe_leaf_whole',
  'borscht': 'borscht_bowl',
};

/// The violet-blue outline of the Magician's cartoon-style ingredients.
const Color kMagicianGlow = Color(0xFF7B6CFF);

/// A picture from `assets/images/ingredients/`. Marjoram and flaxseed oil
/// have no picture, so they are drawn in code. With [glow] the picture gets a violet-blue glowing
/// outline (the Magician's world); it is off by default and the hut does not
/// use it.
class IngredientImage extends StatelessWidget {
  const IngredientImage(
    this.id, {
    super.key,
    this.size = 64,
    this.glow = false,
    this.glowColor = kMagicianGlow,
  });

  final String id;

  /// Width and height of the square the picture fits in.
  final double size;
  final bool glow;
  final Color glowColor;

  /// False for the two ingredients that are drawn in code (no picture file).
  static bool hasFile(String id) => id != 'marjoram' && id != 'flaxseed_oil';

  static String assetOf(String id) =>
      'assets/images/ingredients/${kIngredientFiles[id] ?? id}.webp';

  @override
  Widget build(BuildContext context) {
    if (id == 'marjoram') return MarjoramBundle(size: size);
    // No picture of flaxseed oil either: the bottle fits the same square.
    if (id == 'flaxseed_oil') {
      return SizedBox(
        width: size,
        height: size,
        child: FittedBox(
          fit: BoxFit.contain,
          child: FlaxseedOilBottle(width: size),
        ),
      );
    }
    Widget picture() => Image.asset(
          assetOf(id),
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => PlaceholderWidget(
              label: id,
              color: const Color(0xFF6B4A2B),
              width: size,
              height: size),
        );
    if (!glow) return picture();
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        // The same picture painted flat in the glow colour, blurred and a
        // little larger, is the outline.
        Transform.scale(
          scale: 1.08,
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(glowColor, BlendMode.srcIn),
              child: picture(),
            ),
          ),
        ),
        picture(),
      ]),
    );
  }
}
