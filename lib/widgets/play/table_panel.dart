import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/finale_config.dart';
import '../../data/play_clear_config.dart';
import '../../data/slot_config.dart';
import '../../theme.dart';
import '../ingredient_image.dart';
import 'honey_twin_art.dart';
import 'pulse_glow.dart';
import 'table_vessels.dart';

/// The close-up of the Wizard's table: the items in one row, all the same
/// displayed size, each at least [minItemPx] on a side. One tap on an item
/// takes it ([onItemTap]); the screen decides what that means. An item that
/// is needed and not yet found glows; a decoy never does. A found item leaves
/// an empty place behind.
///
/// The panel only draws and reports taps. The rect handed to [onItemTap] is
/// the item's box in global coordinates, so the screen can fly it to its slot.
class TablePanel extends StatelessWidget {
  const TablePanel({
    super.key,
    required this.items,
    required this.found,
    required this.pulseClock,
    required this.onItemTap,
    this.slots,
    this.play = const PlayClearConfig(),
    this.minItemPx = 44,
    this.maxItemPx = 132,
  });

  /// The items in the order they stand in the row.
  final List<LabItemDef> items;

  /// Ids of the needed items that were taken already.
  final Set<String> found;

  /// The shared pulse clock of the screen (see `makePulseClock`).
  final Animation<double> pulseClock;
  final void Function(LabItemDef item, Rect globalRect) onItemTap;

  /// Tests pass a slot config; the app reads the shared file.
  final SlotConfig? slots;
  final PlayClearConfig play;
  final double minItemPx, maxItemPx;

  static Key itemKey(String id) => ValueKey('table_item_$id');
  static Key pulseKey(String id) => ValueKey('table_pulse_$id');
  static const Key panelKey = Key('table_panel');

  static const double _margin = 8;
  static const double _pad = 10;
  static const double _gap = 6;

  /// The side of one item for a panel [available] pixels wide.
  static double itemSide(double available, int count,
      {double min = 44, double max = 132}) {
    final inner = available - 2 * _margin - 2 * _pad - (count - 1) * _gap;
    return math.max(min, math.min(max, inner / math.max(1, count)));
  }

  /// The panel box for a screen [area], the same place the build puts it.
  static Rect panelRect(Size area, int count,
      {double min = 44, double max = 132}) {
    final side = itemSide(area.width, count, min: min, max: max);
    final w = count * side + (count - 1) * _gap + 2 * _pad;
    final h = side + 2 * _pad;
    return Rect.fromLTWH(
        (area.width - w) / 2, (area.height - h) * (1 + _alignY) / 2, w, h);
  }

  /// The box of item [index] for a screen [area].
  static Rect itemRect(Size area, int count, int index,
      {double min = 44, double max = 132}) {
    final side = itemSide(area.width, count, min: min, max: max);
    final p = panelRect(area, count, min: min, max: max);
    return Rect.fromLTWH(
        p.left + _pad + index * (side + _gap), p.top + _pad, side, side);
  }

  static const double _alignY = 0.12;

  /// The picture of one item in a square of [side]; the same drawing is used
  /// in the row, in the strip and while an item flies.
  static Widget itemArt(LabItemDef item, double side, {SlotConfig? slots}) {
    if (item.image.isNotEmpty) {
      return Image.asset(item.image,
          fit: BoxFit.contain,
          alignment: Alignment.bottomCenter,
          errorBuilder: (_, __, ___) =>
              IngredientImage(item.id, size: side, glow: true));
    }
    switch (item.draw) {
      case 'flaxseed_oil_bottle':
        return FlaxseedOilBottleArt(side: side, slots: slots);
      case 'maple_syrup_jar':
        return MapleSyrupJarArt(side: side, slots: slots);
      case 'honey_twin':
        return HoneyTwinArt(side: side, slots: slots);
      default:
        return IngredientImage(item.id, size: side, glow: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final side = itemSide(box.maxWidth, items.length,
          min: minItemPx, max: maxItemPx);
      return Align(
        alignment: const Alignment(0, _alignY),
        child: Container(
          key: panelKey,
          padding: const EdgeInsets.all(_pad),
          decoration: BoxDecoration(
            color: HexColors.nearBlack.withOpacity(0.62),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: HexColors.silverDark, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: _gap),
                _cell(items[i], side),
              ],
            ],
          ),
        ),
      );
    });
  }

  Widget _cell(LabItemDef item, double side) {
    final taken = found.contains(item.id);
    final glowing = item.correct && !taken;
    return Builder(builder: (context) {
      return Semantics(
        button: !taken,
        label: item.name,
        child: GestureDetector(
          key: itemKey(item.id),
          behavior: HitTestBehavior.opaque,
          onTap: taken
              ? null
              : () {
                  final box = context.findRenderObject();
                  if (box is! RenderBox || !box.attached) return;
                  final topLeft = box.localToGlobal(Offset.zero);
                  onItemTap(item, topLeft & box.size);
                },
          child: SizedBox(
            width: side,
            height: side,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (glowing)
                  PulseGlow(
                    key: pulseKey(item.id),
                    clock: pulseClock,
                    active: true,
                    size: Size(side, side),
                    color: kMagicianGlow,
                    config: play,
                  ),
                if (taken)
                  _EmptyPlace(side: side)
                else
                  itemArt(item, side, slots: slots),
              ],
            ),
          ),
        ),
      );
    });
  }
}

/// A faint ring where a taken item stood.
class _EmptyPlace extends StatelessWidget {
  const _EmptyPlace({required this.side});
  final double side;

  @override
  Widget build(BuildContext context) => Container(
        width: side * 0.7,
        height: side * 0.7,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
              color: HexColors.silverDark.withOpacity(0.45), width: 1.5),
        ),
      );
}
