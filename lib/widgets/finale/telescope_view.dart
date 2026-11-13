import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart' hide Text;

import '../../game/finale/telescope_game.dart';
import '../../theme.dart';
import '../story_bubble.dart' show bubbleTextStyle;
import '../top_bar.dart';
import '../tr_text.dart';
import 'slot_art.dart';
import 'starlight_vial.dart';
import 'telescope_painters.dart';

/// The telescope close-up over the laboratory: a brass rim, the night sky
/// with the faint Water Bearer and two rings. A horizontal drag turns the
/// ring touched at the start of the drag (the inner ring nearer the centre).
/// When both marks are at the top the stars light up, a silver-blue beam
/// fills the `Starlight vial` (under 3 s), then [onSolved] is called once.
/// The ring angles live in [game], so closing and reopening keeps them.
class TelescopeView extends StatefulWidget {
  const TelescopeView({
    super.key,
    required this.game,
    required this.stars,
    required this.vialLabel,
    required this.onClose,
    required this.onSolved,
    this.degPerPx = 0.5,
  });

  final TelescopeGame game;

  /// The constellation, fractions of the square (from data).
  final List<Offset> stars;
  final String vialLabel;
  final VoidCallback onClose;
  final VoidCallback onSolved;
  final double degPerPx;

  static const Key stageKey = Key('telescope_stage');
  static const Key closeKey = Key('telescope_close');
  static const Key ringsKey = Key('telescope_rings');
  static const Key vialLabelKey = Key('telescope_vial_label');

  /// Reveal timings in ms: stars, beam, fill (all over by [revealMs]).
  static const int starsMs = 600, beamEndMs = 1600, fillFromMs = 1100;
  static const int revealMs = 2600;

  /// Where the vial stands in the square (fractions): bottom-right corner.
  static const Rect vialBox = Rect.fromLTWH(0.88, 0.81, 0.09, 0.18);

  @override
  State<TelescopeView> createState() => _TelescopeViewState();
}

class _TelescopeViewState extends State<TelescopeView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: TelescopeView.revealMs));
  int? _ring;
  bool _reported = false;

  @override
  void initState() {
    super.initState();
    widget.game.addListener(_changed);
    _reveal.addStatusListener((s) {
      if (s == AnimationStatus.completed && !_reported) {
        _reported = true;
        widget.onSolved();
      }
    });
    if (widget.game.solved) _reveal.forward();
  }

  @override
  void dispose() {
    widget.game.removeListener(_changed);
    _reveal.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (widget.game.solved && !_reveal.isAnimating && _reveal.value == 0) {
      _reveal.forward();
    }
    setState(() {});
  }

  bool get _revealing => _reveal.value > 0;

  double _phase(int fromMs, int toMs) {
    final ms = _reveal.value * TelescopeView.revealMs;
    return ((ms - fromMs) / (toMs - fromMs)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final top = MediaQuery.of(context).padding.top + TopBar.barHeight + 4;
      const labelH = 34.0;
      final side = math.max(
          120.0,
          [
            box.maxWidth * 0.9,
            box.maxHeight * 0.78,
            box.maxHeight - top - labelH - 8,
          ].reduce(math.min));
      final left = (box.maxWidth - side) / 2;
      final stageTop = top + math.max(0.0, (box.maxHeight - top - labelH - side) / 2);
      return Stack(fit: StackFit.expand, children: [
        // The dim barrier takes every touch, so the lab does not pan.
        const ModalBarrier(color: Color(0xB3000000), dismissible: false),
        Positioned(
          left: left,
          top: stageTop,
          width: side,
          height: side,
          child: _stage(side),
        ),
        Positioned(
          left: left,
          top: stageTop + side + 2,
          width: side,
          height: labelH,
          child: Align(
            alignment: Alignment.topRight,
            child: Text(
              widget.vialLabel,
              key: TelescopeView.vialLabelKey,
              style: bubbleTextStyle().copyWith(
                  fontSize: 16, color: HexColors.silverBright),
            ),
          ),
        ),
        Positioned(
          right: 8,
          top: top,
          child: IgnorePointer(
            ignoring: _revealing,
            child: AnimatedOpacity(
              opacity: _revealing ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Material(
                  color: Colors.black54,
                  shape: const CircleBorder(),
                  child: IconButton(
                    key: TelescopeView.closeKey,
                    tooltip: 'Close',
                    icon: const Icon(Icons.close, color: HexColors.silverBright),
                    onPressed: widget.onClose,
                  ),
                ),
              ),
            ),
          ),
        ),
      ]);
    });
  }

  Widget _stage(double side) {
    const v = TelescopeView.vialBox;
    return GestureDetector(
      key: TelescopeView.stageKey,
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: (d) {
        if (_revealing) return;
        final c = Offset(side / 2, side / 2);
        _ring = TelescopeGeometry.ringAt((d.localPosition - c).distance / side);
      },
      onHorizontalDragUpdate: (d) {
        final ring = _ring;
        if (ring == null || _revealing) return;
        widget.game.dragRing(ring, d.delta.dx * widget.degPerPx);
      },
      onHorizontalDragEnd: (_) => _ring = null,
      onHorizontalDragCancel: () => _ring = null,
      child: AnimatedBuilder(
        animation: _reveal,
        builder: (_, __) {
          final stars = _phase(0, TelescopeView.starsMs);
          final beam = _phase(TelescopeView.starsMs, TelescopeView.beamEndMs);
          final fill = _phase(TelescopeView.fillFromMs, TelescopeView.revealMs);
          return SlotArt(
            slot: 'telescope_view',
            width: side,
            height: side,
            fallback: const CustomPaint(painter: TelescopeBodyPainter()),
            overlay: Stack(fit: StackFit.expand, children: [
              CustomPaint(
                painter: ConstellationPainter(stars: widget.stars, light: stars),
              ),
              CustomPaint(
                key: TelescopeView.ringsKey,
                painter: TelescopeRingsPainter(
                    inner: widget.game.inner, outer: widget.game.outer),
              ),
              CustomPaint(
                painter: StarBeamPainter(
                    to: Offset(v.center.dx, v.top + v.height * 0.2), t: beam),
              ),
              Positioned(
                left: v.left * side,
                top: v.top * side,
                width: v.width * side,
                height: v.height * side,
                child: StarlightVial(
                    width: v.width * side, height: v.height * side, fill: fill),
              ),
            ]),
          );
        },
      ),
    );
  }
}
