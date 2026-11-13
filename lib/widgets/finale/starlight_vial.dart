import 'package:flutter/material.dart';

import 'slot_art.dart';
import 'telescope_painters.dart';

/// The crystal vial in the `vial` picture slot. The glass is a picture when
/// one exists, else drawn in code; the starlight [fill] (0..1) is always
/// drawn in code over it.
class StarlightVial extends StatelessWidget {
  const StarlightVial({
    super.key,
    required this.width,
    required this.height,
    required this.fill,
  });

  final double width, height;
  final double fill;

  static const Key fillKey = Key('starlight_vial_fill');

  @override
  Widget build(BuildContext context) {
    return SlotArt(
      slot: 'vial',
      width: width,
      height: height,
      fallback: const CustomPaint(painter: VialPainter()),
      overlay: CustomPaint(
        key: fillKey,
        painter: VialFillPainter(fill: fill),
      ),
    );
  }
}
