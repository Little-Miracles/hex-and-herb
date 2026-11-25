import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart' hide Text;

import '../../game/finale/telescope_game.dart';
import '../../game/finale/telescope_round.dart';
import '../../game/pause_controller.dart' show PausableTimer;
import '../../theme.dart';
import '../panel_scale.dart';
import '../story_bubble.dart' show bubbleTextStyle;
import '../top_bar.dart';
import '../tr_text.dart';
import 'slot_art.dart';
import 'starlight_vial.dart';
import 'view_task_card.dart';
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
    this.ringTapDeg = 30,
    this.hint = '',
    this.taskTitle = 'Task',
    this.round,
    this.onWrongLine,
  });

  /// The timer and the rules around [game]. Without it the view is the plain
  /// rings (no timer, no arrows).
  final TelescopeRound? round;

  /// The Wizard's line for a wrong turn; the screen shows it.
  final ValueChanged<String>? onWrongLine;

  /// How often the round's time moves on (a [PausableTimer] tick).
  static const int tickMs = 100;

  /// One line over the lens: what to do with the rings (19 Nov). Empty = no
  /// line.
  final String hint;

  /// The title of the task card over the rings.
  final String taskTitle;

  final TelescopeGame game;

  /// The constellation, fractions of the square (from data).
  final List<Offset> stars;
  final String vialLabel;
  final VoidCallback onClose;
  final VoidCallback onSolved;
  final double degPerPx;

  /// How far one tap on a ring turns it towards the top (the tap fallback of
  /// the drag; a tap is the same as a drag by this angle).
  final double ringTapDeg;

  /// The turn one tap gives ring [ring]: towards the top by [stepDeg], or
  /// exactly onto the top when it is closer than that.
  static double tapTurn(double angle, double stepDeg) {
    if (angle == 0) return 0;
    final step = math.min(angle.abs(), stepDeg.abs());
    return angle > 0 ? -step : step;
  }

  /// The square stage and the label below it, for a screen of [box] with
  /// [safeTop] of status bar. The view lays itself out the same way.
  static ({Rect stage, double labelH}) layoutFor(Size box, double safeTop) {
    final top = safeTop + TopBar.barHeight + 4;
    const labelH = 34.0;
    // The task card sits at the bottom, under the vial label (24 Nov).
    const cardH = ViewTaskCard.height + 16;
    final side = math.max(
        120.0,
        [
          box.width * 0.9,
          box.height * 0.78,
          box.height - top - labelH - cardH - 8,
        ].reduce(math.min));
    final left = (box.width - side) / 2;
    final stageTop =
        top + math.max(0.0, (box.height - top - labelH - cardH - side) / 2);
    return (stage: Rect.fromLTWH(left, stageTop, side, side), labelH: labelH);
  }

  /// Where the little vial stands on screen, for the same [box].
  static Rect vialOnScreen(Size box, double safeTop) {
    final st = layoutFor(box, safeTop).stage;
    const v = vialBox;
    return Rect.fromLTWH(st.left + v.left * st.width, st.top + v.top * st.width,
        v.width * st.width, v.height * st.width);
  }

  static const Key stageKey = Key('telescope_stage');
  static const Key closeKey = Key('telescope_close');
  static const Key ringsKey = Key('telescope_rings');
  static const Key vialLabelKey = Key('telescope_vial_label');
  static const Key arrowsKey = Key('telescope_ring_arrows');
  static const Key hintKey = Key('telescope_hint');
  static const Key fingerKey = Key('telescope_finger');
  static const Key timerKey = Key('telescope_timer');

  /// Reveal timings in ms: stars, beam, fill (all over by [revealMs]).
  static const int starsMs = 600, beamEndMs = 1600, fillFromMs = 1100;
  static const int revealMs = 2600;

  /// Where the vial stands in the square (fractions): bottom-right corner.
  static const Rect vialBox = Rect.fromLTWH(0.88, 0.81, 0.09, 0.18);

  @override
  State<TelescopeView> createState() => _TelescopeViewState();
}

class _TelescopeViewState extends State<TelescopeView>
    with TickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: TelescopeView.revealMs));
  // The finger slides along the first ring that is not at the top yet,
  // towards the notch, until the player touches a ring (19 Nov).
  // Four slides, then it rests (an endless loop would never let the scene
  // settle).
  late final AnimationController _finger = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..addStatusListener((st) {
      if (st != AnimationStatus.completed || _touched || !mounted) return;
      if (++_fingerRuns < 4) {
        _finger.forward(from: 0);
      } else {
        setState(() => _touched = true);
      }
    })
    ..forward();
  int _fingerRuns = 0;
  bool _touched = false;
  int? _ring;
  bool _reported = false;
  Timer? _tick;

  void _touch() {
    if (_touched) return;
    _finger.stop();
    setState(() => _touched = true);
  }

  @override
  void initState() {
    super.initState();
    widget.game.addListener(_changed);
    final round = widget.round;
    if (round != null) {
      // A new countdown every time the view opens. The PausableTimer does not
      // fire while the game is paused, so the pause button freezes the ring.
      round.start();
      round.addListener(_changed);
      _tick = PausableTimer.periodic(
          const Duration(milliseconds: TelescopeView.tickMs),
          (_) => round.advance(TelescopeView.tickMs));
    }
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
    _tick?.cancel();
    widget.round?.removeListener(_changed);
    widget.round?.stop();
    widget.game.removeListener(_changed);
    _reveal.dispose();
    _finger.dispose();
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

  /// Turns a ring; with a round, a wrong turn may earn a Wizard line.
  void _turn(int ring, double deg) {
    final round = widget.round;
    if (round == null) {
      widget.game.dragRing(ring, deg);
      return;
    }
    final line = round.drag(ring, deg);
    if (line != null) widget.onWrongLine?.call(line);
  }

  double _phase(int fromMs, int toMs) {
    final ms = _reveal.value * TelescopeView.revealMs;
    return ((ms - fromMs) / (toMs - fromMs)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final safeTop = MediaQuery.of(context).padding.top;
      final top = safeTop + TopBar.barHeight + 4;
      final l = TelescopeView.layoutFor(
          Size(box.maxWidth, box.maxHeight), safeTop);
      final labelH = l.labelH;
      final side = l.stage.width;
      final left = l.stage.left;
      final stageTop = l.stage.top;
      // Label and card margins follow the stage (351 px on a 390 px phone).
      final s = PanelScale(side, reference: 351);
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
                  fontSize: s.px(16), color: HexColors.silverBright),
            ),
          ),
        ),
        if (widget.hint.isNotEmpty && !_revealing)
          Positioned(
            left: s.px(12),
            right: s.px(12),
            bottom: MediaQuery.of(context).padding.bottom + s.px(12),
            child: IgnorePointer(
              child: ViewTaskCard(
                key: TelescopeView.hintKey,
                title: widget.taskTitle,
                body: widget.hint,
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
        _touch();
        final c = Offset(side / 2, side / 2);
        _ring = TelescopeGeometry.ringAt((d.localPosition - c).distance / side);
      },
      onHorizontalDragUpdate: (d) {
        final ring = _ring;
        if (ring == null || _revealing) return;
        _turn(ring, d.delta.dx * widget.degPerPx);
      },
      onHorizontalDragEnd: (_) => _ring = null,
      onHorizontalDragCancel: () => _ring = null,
      // The tap fallback: a tap on a ring turns it one step towards the top.
      onTapUp: (d) {
        if (_revealing) return;
        final c = Offset(side / 2, side / 2);
        final dist = (d.localPosition - c).distance / side;
        if (dist < TelescopeGeometry.innerIn ||
            dist > TelescopeGeometry.outerOut) {
          return;
        }
        _touch();
        final ring = TelescopeGeometry.ringAt(dist);
        final angle = ring == 0 ? widget.game.inner : widget.game.outer;
        _turn(ring, TelescopeView.tapTurn(angle, widget.ringTapDeg));
      },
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
              if (!_revealing && widget.round?.arrowRing != null)
                CustomPaint(
                  key: TelescopeView.arrowsKey,
                  painter: RingHintPainter(
                      inner: widget.game.inner,
                      outer: widget.game.outer,
                      only: widget.round!.arrowRing),
                ),
              if (!_revealing && widget.round != null)
                CustomPaint(
                  key: TelescopeView.timerKey,
                  painter:
                      TelescopeTimerPainter(fraction: widget.round!.fraction),
                ),
              if (!_revealing && !_touched) _fingerHint(side),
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

  /// A finger on the gem of the first ring that is not at the top, sliding
  /// the way the drag turns it to the notch (a drag to the right turns the
  /// ring clockwise).
  Widget _fingerHint(double side) {
    final g = widget.game;
    final int ring;
    if (g.inner.abs() > TelescopeGame.toleranceDeg) {
      ring = 0;
    } else if (g.outer.abs() > TelescopeGame.toleranceDeg) {
      ring = 1;
    } else {
      return const SizedBox.shrink();
    }
    final deg = ring == 0 ? g.inner : g.outer;
    final r = side *
        (ring == 0
            ? (TelescopeGeometry.innerIn + TelescopeGeometry.innerOut) / 2
            : (TelescopeGeometry.outerIn + TelescopeGeometry.outerOut) / 2);
    final a = deg * math.pi / 180;
    final gem = Offset(side / 2, side / 2) + Offset(math.sin(a), -math.cos(a)) * r;
    final dir = deg > 0 ? -1.0 : 1.0;
    const icon = 40.0;
    return AnimatedBuilder(
      animation: _finger,
      builder: (_, __) {
        final t = Curves.easeInOut.transform(_finger.value);
        final dx = dir * side * 0.12 * t;
        final fade = t < 0.85 ? 1.0 : (1 - t) / 0.15;
        return Positioned(
          left: gem.dx + dx - icon * 0.3,
          top: gem.dy - icon * 0.1,
          child: IgnorePointer(
            child: Opacity(
              opacity: fade.clamp(0.0, 1.0),
              child: const Icon(Icons.touch_app,
                  key: TelescopeView.fingerKey,
                  size: icon,
                  color: HexColors.silverBright,
                  shadows: [Shadow(color: Colors.black, blurRadius: 6)]),
            ),
          ),
        );
      },
    );
  }
}
