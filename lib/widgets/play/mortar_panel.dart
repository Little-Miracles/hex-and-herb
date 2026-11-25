import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../data/play_clear_config.dart';
import '../../data/slot_config.dart';
import '../../game/hut_steps.dart' show HuntConfig;
import '../../game/mortar_game.dart';
import '../../theme.dart';
import '../finale/draw_kit.dart';
import '../finale/slot_art.dart';
import '../panel_scale.dart';
import 'pulse_glow.dart';
import 'translated.dart';

/// The grinding close-up: a big stone mortar and a pestle, a circular arrow,
/// and a progress ring around the mortar. Drawing a circle with a finger or
/// the pointer, in either direction, grinds one step; a tap on the mortar is
/// the same step (the tap fallback). Leaf bits and a little green smoke come
/// out of the bowl, at most [HuntConfig.maxLeafBits] at a time.
///
/// The panel only reports steps through [onGrindStep]; the 0 to 10 progress
/// belongs to the game rules and comes back in [progress].
class MortarPanel extends StatefulWidget {
  const MortarPanel({
    super.key,
    required this.progress,
    required this.onGrindStep,
    required this.pulseClock,
    required this.cfg,
    this.slots,
    this.play = const PlayClearConfig(),
    this.counterText,
    this.tooFastMs = 0,
    this.onTooFast,
    this.halfText,
    this.tooFastText,
  });

  /// Baba Yaga's words at half way and after a too fast circle. They show
  /// under the counter and fade; they take no taps, so grinding goes on.
  final String? halfText, tooFastText;

  /// The word of the circle counter over the mortar (`Circle` shows as
  /// `Circle 3/10`; a `{n}`/`{max}` template also works); null hides it.
  final String? counterText;

  /// A circle drawn faster than this (ms) throws a leaf out of the bowl and
  /// does not count; 0 turns the rule off. Events without real time stamps
  /// (both zero) never count as too fast.
  final int tooFastMs;

  /// Called when a circle was too fast.
  final VoidCallback? onTooFast;

  /// Grind steps done so far (0 to `cfg.grindSteps`).
  final int progress;
  final VoidCallback onGrindStep;

  /// The shared pulse clock of the screen (see `makePulseClock`).
  final Animation<double> pulseClock;
  final HuntConfig cfg;

  /// Tests pass a slot config; the app reads the shared file.
  final SlotConfig? slots;
  final PlayClearConfig play;

  /// The mortar takes this part of the shorter screen side (at least 30%).
  static const double mortarWidthOfShortSide = 0.55;

  /// The mortar box: 5 wide for 4 high.
  static const double mortarAspect = 0.8;

  /// Where the bowl opening is in the mortar box (fraction of its height).
  static const double cavityY = 0.31;

  /// Where the mortar box is, in the coordinates of the panel.
  static Rect mortarRect(Size panel) {
    final w = math.min(panel.width, panel.height) * mortarWidthOfShortSide;
    final h = w * mortarAspect;
    return Rect.fromCenter(
        center: Offset(panel.width / 2, panel.height * 0.54),
        width: w,
        height: h);
  }

  @override
  State<MortarPanel> createState() => _MortarPanelState();
}

class _MortarPanelState extends State<MortarPanel>
    with SingleTickerProviderStateMixin {
  late final MortarGame _game = MortarGame(maxSteps: widget.cfg.grindSteps);
  final math.Random _random = math.Random(7);

  // Leaf bits and smoke.
  final List<MortarBit> _bits = <MortarBit>[];
  final ValueNotifier<int> _nowMs = ValueNotifier<int>(0);
  late final Ticker _ticker;

  // The one pointer that grinds.
  int? _pointer;
  Offset _downAt = Offset.zero;
  Duration _downTime = Duration.zero;
  double _maxMove = 0;
  double? _lastAngle;
  Offset? _pestleTip;
  Duration _circleStart = Duration.zero;
  String? _flash;
  int _flashSerial = 0;

  void _say(String? text) {
    if (text == null) return;
    setState(() {
      _flash = text;
      _flashSerial++;
    });
  }

  bool get _frozen => widget.progress >= widget.cfg.grindSteps || _game.frozen;

  int get _lifeMs => math.min(widget.cfg.leafLifeMs, 2000);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _nowMs.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final now = elapsed.inMilliseconds;
    _bits.removeWhere((b) => now - b.bornMs >= _lifeMs);
    _nowMs.value = now;
    if (_bits.isEmpty) _ticker.stop();
  }

  // -- Geometry -------------------------------------------------------------

  Rect _box(Size s) => MortarPanel.mortarRect(s);
  Offset _spinCenter(Rect box) =>
      Offset(box.center.dx, box.top + box.height * MortarPanel.cavityY);
  double _hitRadius(Rect box) => box.width * 0.5;

  /// Angle of [p] around the bowl opening; null too close to the middle.
  double? _angleOf(Offset p, Rect box) {
    final d = p - _spinCenter(box);
    if (d.distance < box.width * 0.05) return null;
    return math.atan2(d.dy, d.dx);
  }

  Offset _clampTip(Offset p, Rect box) {
    final c = _spinCenter(box);
    final d = p - c;
    final max = box.width * 0.4;
    if (d.distance <= max) return p;
    return c + d / d.distance * max;
  }

  // -- Pointer ----------------------------------------------------------------

  void _down(PointerDownEvent e, Size size) {
    if (_pointer != null || _frozen) return;
    final box = _box(size);
    if ((e.localPosition - box.center).distance > _hitRadius(box)) return;
    _pointer = e.pointer;
    _game.pointerDown();
    _downAt = e.localPosition;
    _downTime = e.timeStamp;
    _maxMove = 0;
    _circleStart = e.timeStamp;
    _lastAngle = _angleOf(e.localPosition, box);
    setState(() => _pestleTip = _clampTip(e.localPosition, box));
  }

  void _move(PointerMoveEvent e, Size size) {
    if (e.pointer != _pointer) return;
    final box = _box(size);
    _maxMove = math.max(_maxMove, (e.localPosition - _downAt).distance);
    final inside = (e.localPosition - box.center).distance <= _hitRadius(box);
    if (inside) {
      final a = _angleOf(e.localPosition, box);
      final last = _lastAngle;
      if (a != null && last != null) {
        var delta = a - last;
        while (delta > math.pi) {
          delta -= 2 * math.pi;
        }
        while (delta < -math.pi) {
          delta += 2 * math.pi;
        }
        if (_game.addAngle(delta * 180 / math.pi)) {
          _circleDone(e.timeStamp, box);
        }
      }
      _lastAngle = a;
    } else {
      // Outside the mortar nothing counts; coming back starts fresh.
      _lastAngle = null;
    }
    setState(() => _pestleTip = _clampTip(e.localPosition, box));
  }

  void _up(PointerEvent e, Size size, {required bool cancelled}) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    final ms = (e.timeStamp - _downTime).inMilliseconds;
    final wasTap = !cancelled &&
        ms < widget.cfg.tapMaxMs &&
        _maxMove < widget.cfg.tapMaxMovePx;
    if (_game.pointerUp(wasTap: wasTap)) _step(_box(size));
    _lastAngle = null;
    setState(() => _pestleTip = null);
  }

  void _circleDone(Duration at, Rect box) {
    final ms = (at - _circleStart).inMilliseconds;
    _circleStart = at;
    if (widget.tooFastMs > 0 && ms > 0 && ms < widget.tooFastMs) {
      _game.refund();
      _escape();
      _say(widget.tooFastText);
      widget.onTooFast?.call();
      return;
    }
    _step(box);
  }

  void _step(Rect box) {
    final next = widget.progress + 1;
    _spawn(last: next >= widget.cfg.grindSteps);
    if (next == widget.cfg.grindSteps ~/ 2) _say(widget.halfText);
    widget.onGrindStep();
  }

  int get _now => _ticker.isActive ? _nowMs.value : 0;

  void _add(List<MortarBit> add) {
    _bits.addAll(add);
    final max = widget.cfg.maxLeafBits;
    while (_bits.length > max) {
      _bits.removeAt(0);
    }
    if (!_ticker.isActive) _ticker.start();
  }

  /// Too fast: one big leaf jumps out of the bowl towards the cat.
  void _escape() {
    _add([
      MortarBit(
        kind: BitKind.escape,
        bornMs: _now,
        dx: 0.15,
        vx: 420 + _random.nextDouble() * 120,
        vy: -380,
        rot: _random.nextDouble() * math.pi,
        size: 1.8,
      ),
    ]);
  }

  /// Leaf bits fly out of the bowl, green dust rises, a few sparks twinkle.
  /// The [last] circle adds a big burst of sparks and two curls of aroma.
  /// The oldest go first when the limit is reached.
  void _spawn({bool last = false}) {
    final now = _now;
    final leaves = last ? 4 : 6, puffs = last ? 3 : 2, sparks = last ? 12 : 3;
    final add = <MortarBit>[];
    for (var i = 0; i < leaves; i++) {
      final a = -math.pi / 2 + (_random.nextDouble() - 0.5) * 1.8;
      final speed = 150 + _random.nextDouble() * 150;
      add.add(MortarBit(
        kind: BitKind.leaf,
        bornMs: now,
        dx: (_random.nextDouble() - 0.5) * 0.3,
        vx: math.cos(a) * speed,
        vy: math.sin(a) * speed,
        rot: _random.nextDouble() * math.pi,
        size: 0.6 + _random.nextDouble() * 0.6,
      ));
    }
    for (var i = 0; i < puffs; i++) {
      add.add(MortarBit(
        kind: BitKind.puff,
        bornMs: now,
        dx: (_random.nextDouble() - 0.5) * 0.4,
        vx: (_random.nextDouble() - 0.5) * 20,
        vy: -40 - _random.nextDouble() * 30,
        rot: 0,
        size: 0.8 + _random.nextDouble() * 0.5 + (last ? 0.6 : 0),
      ));
    }
    for (var i = 0; i < sparks; i++) {
      final a =
          -math.pi / 2 + (_random.nextDouble() - 0.5) * (last ? 3.0 : 1.4);
      final speed = (last ? 120 : 60) + _random.nextDouble() * 90;
      add.add(MortarBit(
        kind: BitKind.spark,
        bornMs: now,
        dx: (_random.nextDouble() - 0.5) * 0.4,
        vx: math.cos(a) * speed,
        vy: math.sin(a) * speed,
        rot: _random.nextDouble() * math.pi,
        size: 0.6 + _random.nextDouble() * 0.7,
      ));
    }
    if (last) {
      for (var i = 0; i < 2; i++) {
        add.add(MortarBit(
          kind: BitKind.curl,
          bornMs: now,
          dx: i == 0 ? -0.12 : 0.12,
          vx: i == 0 ? -12 : 12,
          vy: -70,
          rot: i * math.pi,
          size: 1,
        ));
      }
    }
    _add(add);
  }

  // -- Build ------------------------------------------------------------------

  /// The hands picture stands on the bottom edge and follows the pointer a
  /// little; the pestle runs from the right fist to [tip] in the bowl.
  List<Widget> _handsAndPestle(Size size, Rect box, Offset tip) {
    final hs = math.min(size.height * 0.55, size.width * 1.1);
    final left = (size.width - hs) / 2 + (tip.dx - box.center.dx) * 0.6;
    final top = size.height - hs;
    final fist = Offset(left + _fist.dx * hs, top + _fist.dy * hs);
    final v = fist - tip;
    final len = v.distance * 1.18;
    final pw = box.width * 0.15;
    final angle = math.atan2(v.dx, -v.dy);
    return [
      Positioned(
        key: const Key('mortar_pestle'),
        left: tip.dx - pw / 2,
        top: tip.dy - len,
        width: pw,
        height: len,
        child: IgnorePointer(
          child: Transform.rotate(
            angle: angle,
            alignment: Alignment.bottomCenter,
            // The picture's pestle is drawn tip-down; turned upside down the
            // round end is in the bowl and the handle in the fist.
            child: Transform.rotate(
              angle: math.pi,
              child: SlotArt(
                slot: 'pestle',
                width: pw,
                height: len,
                config: widget.slots,
                fallback: const CustomPaint(painter: PestlePainter()),
              ),
            ),
          ),
        ),
      ),
      Positioned(
        key: const Key('mortar_hands'),
        // The wide picture: the same square hands with the sleeves drawn on
        // down and out, so they leave through the bottom edge instead of
        // ending in mid-air at the sides (19 Nov).
        left: left - hs * _gripSide,
        top: top,
        width: hs * (1 + 2 * _gripSide),
        height: hs,
        child: IgnorePointer(
          child: Image.asset(_handsGrip,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      final box = _box(size);
      final fraction =
          (widget.progress / widget.cfg.grindSteps).clamp(0.0, 1.0).toDouble();
      final spin = _spinCenter(box);
      final ringR = box.width * 0.62;
      // The words follow the mortar's width (214 px on a 390 px phone).
      final s = PanelScale(box.width, reference: 214);
      final tip =
          _pestleTip ?? (spin + Offset(box.width * 0.12, 0));
      return Listener(
        key: const Key('mortar_panel'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _down(e, size),
        onPointerMove: (e) => _move(e, size),
        onPointerUp: (e) => _up(e, size, cancelled: false),
        onPointerCancel: (e) => _up(e, size, cancelled: true),
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 400),
          builder: (context, t, child) => Opacity(opacity: t, child: child),
          child: Stack(fit: StackFit.expand, children: [
            const ColoredBox(color: Color(0x59000000)),
            // Progress ring around the mortar.
            Positioned(
              left: box.center.dx - ringR,
              top: box.center.dy - ringR,
              width: ringR * 2,
              height: ringR * 2,
              child: IgnorePointer(
                child: CustomPaint(
                  key: const Key('mortar_ring'),
                  painter: MortarRingPainter(fraction),
                ),
              ),
            ),
            // Pulse on the mortar while it waits for the player.
            Positioned(
              left: box.left,
              top: box.top,
              child: PulseGlow(
                clock: widget.pulseClock,
                active: _pointer == null && !_frozen,
                size: box.size,
                config: widget.play,
              ),
            ),
            Positioned(
              left: box.left,
              top: box.top,
              child: IgnorePointer(
                child: SlotArt(
                  slot: 'mortar',
                  width: box.width,
                  height: box.height,
                  config: widget.slots,
                  fallback: CustomPaint(
                    key: const Key('mortar_box'),
                    painter: MortarPainter(progress: fraction),
                  ),
                ),
              ),
            ),
            // The herbs in the bowl turn from leaves into a green paste.
            Positioned(
              left: box.left,
              top: box.top,
              width: box.width,
              height: box.height,
              child: IgnorePointer(
                child: CustomPaint(
                  key: const Key('mortar_paste'),
                  painter: MortarPastePainter(fraction),
                ),
              ),
            ),
            // The circular arrow shows the way to draw.
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  key: const Key('mortar_arrow'),
                  painter:
                      MortarArrowPainter(center: spin, radius: box.width * 0.3),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  key: const Key('mortar_fx'),
                  painter: MortarFxPainter(
                    bits: _bits,
                    now: _nowMs,
                    origin: spin,
                    unit: box.width,
                    lifeMs: _lifeMs,
                  ),
                ),
              ),
            ),
            // The circle counter; it jumps a little on every new circle.
            if (widget.counterText != null)
              Positioned(
                left: 0,
                right: 0,
                top: math.max(s.px(4), box.center.dy - ringR - s.px(48)),
                child: IgnorePointer(
                  child: Center(
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey<int>(widget.progress),
                      tween: Tween<double>(begin: 1.45, end: 1),
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.elasticOut,
                      builder: (context, k, child) =>
                          Transform.scale(scale: k, child: child),
                      child: MaybeTranslated(
                        source: widget.counterText!,
                        builder: (shown) {
                          // Only the word is translated (a translator loses
                          // placeholders); the numbers are added here.
                          final n = widget.progress,
                              max = widget.cfg.grindSteps;
                          final t = widget.counterText!.contains('{n}')
                              ? shown
                                  .replaceAll('{n}', '$n')
                                  .replaceAll('{max}', '$max')
                              : '$shown $n/$max';
                          return Text(
                            t,
                            key: const Key('mortar_counter'),
                            style: TextStyle(
                              color: HexColors.goldenGlow,
                              fontSize: s.px(24),
                              fontWeight: FontWeight.w600,
                              shadows: const [
                                Shadow(color: Colors.black, blurRadius: 6),
                                Shadow(
                                    color: Color(0xAA000000), blurRadius: 14),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            // Baba Yaga's short words, fading.
            if (_flash != null)
              Positioned(
                left: s.px(16),
                right: s.px(16),
                top: math.max(s.px(36), box.center.dy - ringR - s.px(14)),
                child: IgnorePointer(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey<int>(_flashSerial),
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 2800),
                    builder: (context, t, child) => Opacity(
                      opacity:
                          t < 0.1 ? t / 0.1 : (t > 0.75 ? (1 - t) / 0.25 : 1),
                      child: child,
                    ),
                    child: MaybeTranslated(
                      source: _flash!,
                      builder: (shown) => Text(
                        shown,
                        key: const Key('mortar_words'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: const Color(0xFFF3D9A4),
                          fontSize: s.px(18),
                          fontStyle: FontStyle.italic,
                          shadows: const [
                            Shadow(color: Colors.black, blurRadius: 6),
                            Shadow(color: Color(0xAA000000), blurRadius: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            // The pestle follows the pointer, a little behind.
            // The apprentice's hands at the bottom hold the pestle; its end
            // grinds where the pointer is (18 Nov).
            ..._handsAndPestle(size, box, tip),
          ]),
        ),
      );
    });
  }
}

/// The apprentice's hands for the mortar (Gemini picture, 18 Nov) and where
/// the right fist grips (fractions of the square picture).
const String _handsGrip = 'assets/images/crossroads/hands_grip_wide.webp';

/// Extra width of the wide hands picture on each side (360 of 1200 px).
const double _gripSide = 0.3;
const Offset _fist = Offset(0.63, 0.50);

// -- Drawing --------------------------------------------------------------------

const Color _stone = Color(0xFF8C877F);
const Color _herbBright = Color(0xFF63B24A);
const Color _herbDark = Color(0xFF2F6B2B);

/// The stone mortar, lit from the top-left: a radial body, a lighter rim
/// ring with a thin bright edge on the lit side, a dark cavity with green
/// herbs, a dark rim on the shadow side and a contact shadow under the foot.
/// [progress] 0..1 turns the herbs from fresh leaves to a darker paste.
class MortarPainter extends CustomPainter {
  const MortarPainter({this.progress = 0});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Rule 5: a soft ellipse and a dark strip where it touches the table.
    contactShadow(
        canvas, Rect.fromLTRB(w * 0.24, h * 0.88, w * 0.76, h * 0.97));

    // The foot.
    final foot = RRect.fromLTRBR(
        w * 0.24, h * 0.88, w * 0.76, h * 0.97, Radius.circular(h * 0.03));
    final footBounds = foot.outerRect;
    canvas.drawRRect(
      foot,
      Paint()
        ..shader = bodyGradient(footBounds, const Color(0xFF6E6A63))
            .createShader(footBounds),
    );

    // The round bowl body (rules 1 and 2: radial, lit top-left).
    final body = Path()
      ..moveTo(w * 0.04, h * 0.30)
      ..cubicTo(w * 0.04, h * 0.64, w * 0.14, h * 0.82, w * 0.27, h * 0.91)
      ..lineTo(w * 0.73, h * 0.91)
      ..cubicTo(w * 0.86, h * 0.82, w * 0.96, h * 0.64, w * 0.96, h * 0.30)
      ..close();
    final bounds = body.getBounds();
    canvas.drawPath(
      body,
      Paint()
        ..shader =
            bodyGradient(bounds, _stone, round: true).createShader(bounds),
    );
    // Rule 4: a thin dark rim on the shadow side.
    rim(canvas, body, _stone);
    // Rule 3: stone is matte, so a weak highlight.
    specular(canvas, bounds, 0.2);

    // The lip: an oval ring, lighter than the body.
    final lip = Rect.fromLTRB(w * 0.04, h * 0.17, w * 0.96, h * 0.45);
    canvas.drawOval(
      lip,
      Paint()
        ..shader = bodyGradient(lip, const Color(0xFFA29D94), round: true)
            .createShader(lip),
    );
    rim(canvas, Path()..addOval(lip), const Color(0xFFA29D94));
    // A thin bright edge on the lit side of the lip.
    canvas.drawArc(
      lip.deflate(1.5),
      math.pi * 0.85,
      math.pi * 0.65,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, w * 0.006)
        ..color = Colors.white.withOpacity(0.3),
    );

    // The cavity: the far wall on the lit side is lighter, the near
    // top-left wall lies in shadow.
    final cavity = Rect.fromLTRB(w * 0.10, h * 0.205, w * 0.90, h * 0.415);
    canvas.drawOval(
      cavity,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF24211E), Color(0xFF4A453F), Color(0xFF625C54)],
          stops: [0.0, 0.6, 1.0],
        ).createShader(cavity),
    );

    // The herbs in the bowl.
    final herb = Color.lerp(_herbBright, _herbDark, progress)!;
    final mound = Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.335), width: w * 0.5, height: h * 0.1);
    canvas.drawOval(
      mound,
      Paint()
        ..shader = bodyGradient(mound, herb, round: true).createShader(mound),
    );
    final leafCount = (7 * (1 - progress * 0.8)).round().clamp(2, 7);
    for (var i = 0; i < leafCount; i++) {
      final f = i / 7;
      canvas.save();
      canvas.translate(w * (0.34 + 0.32 * ((i * 37) % 7) / 6),
          h * (0.31 + 0.04 * math.sin(f * 9)));
      canvas.rotate(-0.8 + f * 2.2);
      final leaf = Rect.fromCenter(
          center: Offset.zero, width: w * 0.09, height: h * 0.035);
      canvas.drawOval(
        leaf,
        Paint()
          ..shader = bodyGradient(leaf, Color.lerp(herb, Colors.white, 0.1)!)
              .createShader(leaf),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(MortarPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// The wooden pestle (head at the bottom). It leans a little; the screen
/// rotates it around its head.
class PestlePainter extends CustomPainter {
  const PestlePainter();
  static const Color _wood = Color(0xFF8A6A47);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // A soft shadow where the head touches the herbs.
    contactShadow(canvas, Rect.fromLTRB(w * 0.1, h * 0.93, w * 0.9, h));
    final handle = RRect.fromLTRBR(
        w * 0.3, 0, w * 0.7, h * 0.78, Radius.circular(w * 0.2));
    final head = RRect.fromLTRBR(
        w * 0.08, h * 0.62, w * 0.92, h, Radius.circular(w * 0.38));
    final path = Path.combine(ui.PathOperation.union, Path()..addRRect(handle),
        Path()..addRRect(head));
    final bounds = path.getBounds();
    canvas.drawPath(
      path,
      Paint()..shader = bodyGradient(bounds, _wood).createShader(bounds),
    );
    rim(canvas, path, _wood);
    // Wood: a weak highlight, kept on the handle (clipped to the shape).
    canvas.save();
    canvas.clipPath(path);
    specular(canvas, Rect.fromLTWH(w * 0.28, 0, w * 0.44, h * 0.8), 0.22);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PestlePainter oldDelegate) => false;
}

/// The cloth pouch the ground herbs go into. [grounded] draws the contact
/// shadow (it stands on something); a flying pouch has none.
class PouchPainter extends CustomPainter {
  const PouchPainter({this.grounded = true});
  final bool grounded;
  static const Color _cloth = Color(0xFFCDB78F);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (grounded) {
      contactShadow(canvas, Rect.fromLTRB(w * 0.2, h * 0.9, w * 0.8, h * 0.97));
    }
    final sack = Path()
      ..moveTo(w * 0.40, h * 0.30)
      ..cubicTo(w * 0.05, h * 0.50, w * 0.06, h * 0.92, w * 0.5, h * 0.95)
      ..cubicTo(w * 0.94, h * 0.92, w * 0.95, h * 0.50, w * 0.60, h * 0.30)
      ..close();
    final bounds = sack.getBounds();
    canvas.drawPath(
      sack,
      Paint()
        ..shader =
            bodyGradient(bounds, _cloth, round: true).createShader(bounds),
    );
    rim(canvas, sack, _cloth);
    specular(canvas, bounds, 0.2);
    // The gathered neck above the string.
    final neck = Path()
      ..moveTo(w * 0.40, h * 0.30)
      ..quadraticBezierTo(w * 0.28, h * 0.08, w * 0.36, h * 0.04)
      ..quadraticBezierTo(w * 0.5, h * 0.12, w * 0.64, h * 0.04)
      ..quadraticBezierTo(w * 0.72, h * 0.08, w * 0.60, h * 0.30)
      ..close();
    final nb = neck.getBounds();
    canvas.drawPath(
      neck,
      Paint()..shader = bodyGradient(nb, _cloth).createShader(nb),
    );
    rim(canvas, neck, _cloth);
    // The string.
    canvas.drawLine(
      Offset(w * 0.38, h * 0.30),
      Offset(w * 0.62, h * 0.30),
      Paint()
        ..color = const Color(0xFF5A3E26)
        ..strokeWidth = math.max(2, w * 0.04)
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(PouchPainter oldDelegate) =>
      oldDelegate.grounded != grounded;
}

/// The cloth pouch as a widget: picture slot `pouch`, else the drawing.
class MortarPouch extends StatelessWidget {
  const MortarPouch({
    super.key,
    required this.size,
    this.grounded = true,
    this.slots,
  });
  final double size;
  final bool grounded;
  final SlotConfig? slots;

  @override
  Widget build(BuildContext context) => SlotArt(
        slot: 'pouch',
        width: size,
        height: size,
        config: slots,
        fallback: CustomPaint(painter: PouchPainter(grounded: grounded)),
      );
}

/// The gold progress ring: a faint track and a gold arc from the top,
/// clockwise, with a soft glow at its head.
class MortarRingPainter extends CustomPainter {
  const MortarRingPainter(this.fraction);

  /// 0..1 of the ring that is filled.
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 6;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = Colors.white.withOpacity(0.14),
    );
    if (fraction <= 0) return;
    final sweep = 2 * math.pi * fraction;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: -math.pi / 2 + math.max(sweep, 0.01),
          colors: const [Color(0xFFE0A93A), HexColors.goldenGlow],
        ).createShader(rect),
    );
    final head = size.center(Offset.zero) +
        Offset(math.cos(-math.pi / 2 + sweep), math.sin(-math.pi / 2 + sweep)) *
            r;
    softGlow(canvas, head, 16, HexColors.goldenGlow);
  }

  @override
  bool shouldRepaint(MortarRingPainter oldDelegate) =>
      oldDelegate.fraction != fraction;
}

/// A circular arrow over the bowl opening, flattened to the bowl's
/// perspective, clockwise, with an arrow head at its end.
class MortarArrowPainter extends CustomPainter {
  const MortarArrowPainter({required this.center, required this.radius});
  final Offset center;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rx = radius, ry = radius * 0.3;
    final rect = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
    const start = math.pi * 0.2, sweep = math.pi * 1.5;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = HexColors.silverBright.withOpacity(0.8);
    // A dark under-stroke keeps it readable on the pale stone.
    canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round
          ..color = Colors.black.withOpacity(0.25));
    canvas.drawArc(rect, start, sweep, false, paint);
    const end = start + sweep;
    final tip = center + Offset(math.cos(end) * rx, math.sin(end) * ry);
    // The way of travel at the end of the arc (clockwise on screen).
    final dir = Offset(-math.sin(end) * rx, math.cos(end) * ry);
    final d = dir / dir.distance;
    final n = Offset(-d.dy, d.dx);
    final head = Path()
      ..moveTo(tip.dx + d.dx * 10, tip.dy + d.dy * 10)
      ..lineTo(tip.dx - d.dx * 4 + n.dx * 8, tip.dy - d.dy * 4 + n.dy * 8)
      ..lineTo(tip.dx - d.dx * 4 - n.dx * 8, tip.dy - d.dy * 4 - n.dy * 8)
      ..close();
    canvas.drawPath(head, Paint()..color = paint.color);
  }

  @override
  bool shouldRepaint(MortarArrowPainter oldDelegate) =>
      oldDelegate.center != center || oldDelegate.radius != radius;
}

/// What a flying bit is.
enum BitKind { leaf, puff, spark, curl, escape }

/// One leaf bit, dust puff, spark, aroma curl or escaping leaf.
class MortarBit {
  MortarBit({
    required this.kind,
    required this.bornMs,
    required this.dx,
    required this.vx,
    required this.vy,
    required this.rot,
    required this.size,
  });
  final BitKind kind;
  bool get leaf => kind == BitKind.leaf || kind == BitKind.escape;
  final int bornMs;

  /// Start offset from the bowl opening, in mortar widths.
  final double dx;

  /// Speed in pixels per second.
  final double vx, vy;
  final double rot, size;
}

/// The paste over the bowl picture: invisible at 0, then a green mound that
/// grows and darkens, with a few leaf bits that get fewer and smaller.
class MortarPastePainter extends CustomPainter {
  const MortarPastePainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final w = size.width, h = size.height;
    final herb = Color.lerp(_herbBright, _herbDark, progress)!;
    final mound = Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.33),
        width: w * (0.3 + 0.32 * progress),
        height: h * (0.06 + 0.06 * progress));
    canvas.saveLayer(
        mound.inflate(w * 0.1),
        Paint()
          ..color = Colors.white
              .withOpacity((0.25 + 0.7 * progress).clamp(0.0, 0.95)));
    canvas.drawOval(
      mound,
      Paint()
        ..shader = bodyGradient(mound, herb, round: true).createShader(mound),
    );
    // Speckles of crushed leaves on the paste.
    final r = math.Random(3);
    final specks = (10 * (1 - progress) + 4).round();
    for (var i = 0; i < specks; i++) {
      final p = Offset(
        mound.left + mound.width * (0.15 + 0.7 * r.nextDouble()),
        mound.top + mound.height * (0.2 + 0.6 * r.nextDouble()),
      );
      final leaf = Rect.fromCenter(
          center: p,
          width: w * 0.05 * (1 - 0.6 * progress),
          height: h * 0.02 * (1 - 0.5 * progress));
      canvas.drawOval(
          leaf, Paint()..color = Color.lerp(_herbBright, herb, 0.4)!);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MortarPastePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Paints the leaf bits and smoke. Items older than [lifeMs] are not drawn
/// (and the panel removes them), so at most the configured number ever show.
class MortarFxPainter extends CustomPainter {
  MortarFxPainter({
    required this.bits,
    required this.now,
    required this.origin,
    required this.unit,
    required this.lifeMs,
  }) : super(repaint: now);

  final List<MortarBit> bits;
  final ValueListenable<int> now;
  final Offset origin;

  /// The mortar width in pixels; sizes scale with it.
  final double unit;
  final int lifeMs;

  /// How many items are on screen right now.
  int get liveCount => bits.where((b) => now.value - b.bornMs < lifeMs).length;

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in bits) {
      final age = now.value - b.bornMs;
      if (age < 0 || age >= lifeMs) continue;
      final t = age / lifeMs;
      final s = age / 1000.0;
      final start = origin + Offset(b.dx * unit, 0);
      if (b.kind == BitKind.spark) {
        // A little star that floats up and twinkles.
        final p = start + Offset(b.vx * s, b.vy * s + 0.5 * 60 * s * s);
        final r = unit * 0.022 * b.size;
        final tw = 0.6 + 0.4 * math.sin(age / 70 + b.rot * 3);
        _star(canvas, p, r * tw,
            const Color(0xFFE8F59A).withOpacity((1 - t) * tw));
        softGlow(canvas, p, r * 2.2,
            const Color(0xFFB8E86A).withOpacity(0.5 * (1 - t)));
        continue;
      }
      if (b.kind == BitKind.curl) {
        // A curl of aroma: a wavy line that rises and fades.
        final base = start + Offset(b.vx * s, b.vy * s);
        final path = Path();
        for (var i = 0; i <= 24; i++) {
          final u = i / 24;
          final x =
              base.dx + math.sin(u * 3 * math.pi + b.rot + s * 3) * unit * 0.05;
          final y = base.dy - u * unit * 0.35;
          i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
        }
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(2, unit * 0.012)
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFFCFEFA8).withOpacity(0.7 * (1 - t)),
        );
        continue;
      }
      if (b.leaf) {
        // Thrown up, then pulled down by gravity.
        final p = start + Offset(b.vx * s, b.vy * s + 0.5 * 420 * s * s);
        final r = unit * 0.03 * b.size;
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(b.rot + s * 4);
        final leaf = Rect.fromCenter(
            center: Offset.zero, width: r * 2.4, height: r * 1.2);
        // The layer paint fades the whole leaf out.
        canvas.saveLayer(
            leaf.inflate(2), Paint()..color = Colors.white.withOpacity(1 - t));
        canvas.drawOval(
          leaf,
          Paint()..shader = bodyGradient(leaf, _herbBright).createShader(leaf),
        );
        canvas.restore();
        canvas.restore();
      } else {
        final p = start + Offset(b.vx * s, b.vy * s);
        final r = unit * (0.05 + 0.07 * t) * b.size;
        softGlow(canvas, p, r, _herbBright.withOpacity(0.55 * (1 - t)));
      }
    }
  }

  static void _star(Canvas canvas, Offset c, double r, Color color) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final rr = i.isEven ? r : r * 0.35;
      final p = c + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(MortarFxPainter oldDelegate) => true;
}

/// The ground herbs pour from the bowl into the cloth pouch. Fills its
/// parent, takes no taps, and calls [onDone] when the last leaf is in.
class PouringHerbs extends StatefulWidget {
  const PouringHerbs({
    super.key,
    required this.from,
    required this.to,
    required this.pouchSize,
    required this.onDone,
    this.duration = const Duration(milliseconds: 700),
    this.slots,
  });

  /// The bowl opening and the centre of the pouch (parent coordinates).
  final Offset from, to;
  final double pouchSize;
  final VoidCallback onDone;
  final Duration duration;
  final SlotConfig? slots;

  @override
  State<PouringHerbs> createState() => _PouringHerbsState();
}

class _PouringHerbsState extends State<PouringHerbs>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration)
        ..forward().whenComplete(() {
          if (mounted) widget.onDone();
        });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.pouchSize;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(children: [
          Positioned(
            left: widget.to.dx - s / 2,
            top: widget.to.dy - s / 2,
            width: s,
            height: s,
            child: Opacity(
              opacity: (_c.value * 4).clamp(0.0, 1.0),
              child: MortarPouch(size: s, slots: widget.slots),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _PourPainter(
                  t: _c.value,
                  from: widget.from,
                  to: widget.to - Offset(0, s * 0.3),
                  unit: s),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PourPainter extends CustomPainter {
  const _PourPainter(
      {required this.t,
      required this.from,
      required this.to,
      required this.unit});
  final double t;
  final Offset from, to;
  final double unit;

  @override
  void paint(Canvas canvas, Size size) {
    const count = 9;
    for (var i = 0; i < count; i++) {
      // Each leaf leaves a little later than the one before.
      final u = ((t - i * 0.05) / 0.55).clamp(0.0, 1.0);
      if (u <= 0 || u >= 1) continue;
      final mid = Offset.lerp(from, to, 0.5)! + Offset(0, -unit * 0.9);
      final k = 1 - u;
      final side = (i - count / 2) * unit * 0.03;
      final p = from * (k * k) +
          mid * (2 * k * u) +
          to * (u * u) +
          Offset(side * math.sin(u * math.pi), 0);
      final r = unit * 0.07;
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(i * 0.9 + u * 5);
      final leaf =
          Rect.fromCenter(center: Offset.zero, width: r * 2.4, height: r * 1.2);
      canvas.drawOval(
        leaf,
        Paint()..shader = bodyGradient(leaf, _herbBright).createShader(leaf),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PourPainter oldDelegate) => oldDelegate.t != t;
}
