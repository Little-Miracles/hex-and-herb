import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w;

import '../../theme.dart';
import '../panel_scale.dart';
import '../top_bar.dart';
import '../tr_text.dart';

/// The small chip under the top bar that counts a running gathering step,
/// for example `Herbal base 4/6`. Only the label is translated; the count is
/// a plain number. It hides with a short fade when [visible] is false.
class ProgressChip extends StatelessWidget {
  const ProgressChip({
    super.key,
    required this.label,
    required this.found,
    required this.total,
    this.visible = true,
  });

  final String label;
  final int found;
  final int total;
  final bool visible;

  static const Key chipKey = Key('progress_chip');
  static const Key countKey = Key('progress_chip_count');
  static const Duration fade = Duration(milliseconds: 300);

  /// The whole text of the chip, for example `Herbal base 4/6`.
  static String textFor(String label, int found, int total) =>
      '$label $found/$total';

  /// Top edge of a chip that sits directly under the top bar.
  static double topOffset(BuildContext context) =>
      MediaQuery.of(context).padding.top + TopBar.barHeight + 6;

  /// Room the chip takes, for a screen that must keep clear of it.
  static const double height = 30;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      top: topOffset(context),
      child: IgnorePointer(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.9),
            child: AnimatedSwitcher(
              duration: fade,
              child: visible
                  ? _Chip(
                      key: chipKey,
                      label: label,
                      found: found,
                      total: total,
                    )
                  : const SizedBox.shrink(key: Key('progress_chip_hidden')),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.found,
    required this.total,
  });

  final String label;
  final int found;
  final int total;

  @override
  Widget build(BuildContext context) {
    // Written for a 390 px phone; the chip shrinks on a narrower screen and
    // keeps its size on a wide one (the top bar above it does not grow).
    final s = PanelScale(MediaQuery.of(context).size.width,
        reference: 390, maxScale: 1);
    final style = HexColors.inkText(
      fontSize: s.px(18),
      fontWeight: FontWeight.w800,
      color: HexColors.goldenGlow,
    ).copyWith(decoration: TextDecoration.none);
    return Semantics(
      label: ProgressChip.textFor(label, found, total),
      excludeSemantics: true,
      child: Container(
        height: s.px(ProgressChip.height),
        padding: EdgeInsets.symmetric(horizontal: s.px(12)),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.55),
          borderRadius: BorderRadius.circular(s.px(15)),
          border: Border.all(
              color: HexColors.goldenGlow.withOpacity(0.5), width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: Text(label, style: style, maxLines: 1)),
            w.Text(' $found/$total', key: ProgressChip.countKey, style: style),
          ],
        ),
      ),
    );
  }
}
