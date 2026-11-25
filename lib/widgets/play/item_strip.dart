import 'package:flutter/widgets.dart';
import '../../theme.dart';
import '../panel_scale.dart';
import 'translated.dart';

/// One slot of an [ItemStrip].
class ItemStripSlot {
  const ItemStripSlot({
    required this.id,
    required this.found,
    this.landingKey,
    this.label,
  });

  /// Which thing the slot is for (herb or ingredient id).
  final String id;
  final bool found;

  /// Put on the slot so a fly animation knows where to land.
  final GlobalKey? landingKey;

  /// Screen reader label from the data files, shown to the reader unchanged
  /// (also when it is the author marker).
  final String? label;
}

/// A colour matrix that keeps [s] of the colour: 0 is grey, 1 is full colour.
@visibleForTesting
List<double> saturationMatrix(double s) {
  const r = 0.2126, g = 0.7152, b = 0.0722;
  final i = 1 - s;
  return <double>[
    r * i + s, g * i, b * i, 0, 0, //
    r * i, g * i + s, b * i, 0, 0, //
    r * i, g * i, b * i + s, 0, 0, //
    0, 0, 0, 1, 0,
  ];
}

/// A strip of slots (three) and a counter. A slot is grey until its thing is
/// found, then full colour. The whole strip is one tap target of at least
/// 44 px; tapping it only calls [onTap] and changes nothing else.
///
/// [counterTemplate] comes from the data files and holds `{n}`, which is
/// replaced by the number of found slots ("Herbs {n}/3"). The picture of a slot
/// comes from [slotBuilder], so the hut can show herb cut-outs and the
/// laboratory ingredient pictures.
class ItemStrip extends StatelessWidget {
  const ItemStrip({
    super.key,
    required this.slots,
    required this.counterTemplate,
    required this.slotBuilder,
    this.onTap,
    this.slotSize = 48,
    this.colorMs = 400,
  });

  final List<ItemStripSlot> slots;
  final String counterTemplate;
  final Widget Function(BuildContext context, String id, double size)
      slotBuilder;
  final VoidCallback? onTap;
  final double slotSize;

  /// Time of the grey to colour change (under 500 ms).
  final int colorMs;

  int get foundCount => slots.where((s) => s.found).length;

  @override
  Widget build(BuildContext context) {
    // Everything but the slots follows the slot size (written for 48).
    final u = PanelScale(slotSize, reference: 48, maxScale: 10);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        // On a narrow screen the whole strip shrinks to fit.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Container(
            padding:
                EdgeInsets.symmetric(horizontal: u.px(10), vertical: u.px(4)),
            decoration: BoxDecoration(
              color: HexColors.nearBlack.withOpacity(0.6),
              borderRadius: BorderRadius.circular(u.px(14)),
              border: Border.all(color: HexColors.silverDark, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final s in slots) ...[
                  _SlotView(
                    slot: s,
                    size: slotSize,
                    colorMs: colorMs,
                    child: slotBuilder(context, s.id, slotSize),
                  ),
                  SizedBox(width: u.px(6)),
                ],
                SizedBox(width: u.px(4)),
                TranslatedBuilder(
                  source: counterTemplate,
                  builder: (shown) {
                    // A translation that lost {n} falls back to the source.
                    final t = shown.contains('{n}') ? shown : counterTemplate;
                    return Text(
                      t.replaceAll('{n}', '$foundCount'),
                      style: HexColors.inkText(
                        fontSize: u.px(18),
                        color: HexColors.silverBright,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SlotView extends StatelessWidget {
  const _SlotView({
    required this.slot,
    required this.size,
    required this.colorMs,
    required this.child,
  });
  final ItemStripSlot slot;
  final double size;
  final int colorMs;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: slot.label,
      child: KeyedSubtree(
        key: slot.landingKey,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * 0.2),
            color: const Color(0x22FFFFFF),
            border: Border.all(
              color: slot.found ? HexColors.goldenGlow : HexColors.silverDark,
              width: slot.found ? 1.6 : 1,
            ),
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: slot.found ? 1 : 0),
            duration: Duration(milliseconds: colorMs),
            builder: (context, s, child) => ColorFiltered(
              colorFilter: ColorFilter.matrix(saturationMatrix(s)),
              child: child,
            ),
            child: Padding(
              padding: EdgeInsets.all(size * 0.06),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
