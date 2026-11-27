import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../data/dialogue_service.dart';
import '../game/pause_controller.dart';
import '../theme.dart';
import 'academy/recipe_card_view.dart' show GoldFrame;
import 'bevel_button.dart';
import 'tr_text.dart';

/// The exit of the top bar (27 Nov): a small arched wooden door with a
/// glowing keyhole. A tap pauses the game and asks whether to keep the
/// progress (see [ExitVeil], shown by the pause host).
class GameExitButton extends StatelessWidget {
  const GameExitButton({super.key});

  static const Key buttonKey = ValueKey('exit_door');

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: DialogueService.instance
          .get('exit.tooltip', fallback: 'Leave the game'),
      child: SizedBox(
        width: 44,
        height: 44,
        child: GestureDetector(
          key: buttonKey,
          behavior: HitTestBehavior.opaque,
          onTap: PauseController.instance.askExit,
          child: const Center(
            child: SizedBox(
              width: 26,
              height: 32,
              child: CustomPaint(painter: _DoorPainter()),
            ),
          ),
        ),
      ),
    );
  }
}

/// An arched door: warm wood lit from the top left, three planks, two iron
/// bands, a gold rim and a keyhole that glows.
class _DoorPainter extends CustomPainter {
  const _DoorPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final r = w / 2;
    final door = Path()
      ..moveTo(0, h)
      ..lineTo(0, r)
      ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
      ..lineTo(w, h)
      ..close();
    canvas.drawShadow(door, Colors.black, 3, true);
    canvas.drawPath(
      door,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFB07A45), Color(0xFF7A4B26), Color(0xFF4E2E16)],
        ).createShader(Offset.zero & s),
    );
    canvas.save();
    canvas.clipPath(door);
    final line = Paint()
      ..color = const Color(0xFF3A2010)
      ..strokeWidth = math.max(1, w * 0.05);
    for (final x in [w / 3, 2 * w / 3]) {
      canvas.drawLine(Offset(x, 0), Offset(x, h), line);
    }
    final band = Paint()
      ..color = const Color(0xFF2B2B30)
      ..strokeWidth = math.max(1.5, h * 0.07);
    for (final y in [h * 0.42, h * 0.8]) {
      canvas.drawLine(Offset(0, y), Offset(w, y), band);
    }
    canvas.restore();
    canvas.drawPath(
      door,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, w * 0.08)
        ..color = const Color(0xFFE2B85A),
    );
    // The glowing keyhole.
    final k = Offset(w * 0.68, h * 0.6);
    canvas.drawCircle(
      k,
      w * 0.28,
      Paint()
        ..shader = RadialGradient(colors: [
          HexColors.goldenGlow.withOpacity(0.85),
          HexColors.goldenGlow.withOpacity(0),
        ]).createShader(Rect.fromCircle(center: k, radius: w * 0.28)),
    );
    final hole = Paint()..color = const Color(0xFFFFF1B8);
    canvas.drawCircle(k, w * 0.075, hole);
    canvas.drawPath(
      Path()
        ..moveTo(k.dx - w * 0.05, k.dy + w * 0.03)
        ..lineTo(k.dx + w * 0.05, k.dy + w * 0.03)
        ..lineTo(k.dx + w * 0.08, k.dy + w * 0.2)
        ..lineTo(k.dx - w * 0.08, k.dy + w * 0.2)
        ..close(),
      hole,
    );
  }

  @override
  bool shouldRepaint(_DoorPainter old) => false;
}

/// The question at the door, shown by the pause host while the game is
/// paused (so nothing moves behind it): keep the progress or not, or stay.
/// It has no animations of its own — the game clock is stopped.
class ExitVeil extends StatelessWidget {
  const ExitVeil({
    super.key,
    required this.onSave,
    required this.onDiscard,
    required this.onStay,
  });

  final VoidCallback onSave;
  final VoidCallback onDiscard;
  final VoidCallback onStay;

  static const Key veilKey = ValueKey('exit_veil');
  static const Key saveKey = ValueKey('exit_save');
  static const Key discardKey = ValueKey('exit_discard');
  static const Key stayKey = ValueKey('exit_stay');

  @override
  Widget build(BuildContext context) {
    final d = DialogueService.instance;
    return Material(
      key: veilKey,
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onStay,
        child: ColoredBox(
          color: const Color(0x99000000),
          child: LayoutBuilder(builder: (context, c) {
            final w = math.min(c.maxWidth * 0.9, 460.0);
            final f = math.max(14.0, math.min(w * 0.045, 19.0));
            return Center(
              child: GestureDetector(
                onTap: () {}, // a tap on the parchment does not close it
                child: SizedBox(
                  width: w,
                  child: Stack(children: [
                    const Positioned.fill(child: GoldFrame(radius: 18, line: 4)),
                    Padding(
                      padding: EdgeInsets.fromLTRB(f * 1.5, f * 1.4, f * 1.5, f),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: w - f * 3,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                  d.get('exit.title',
                                      fallback: 'Leaving already, apprentice?'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: const Color(0xFF2F5D2A),
                                      fontSize: f * 1.35,
                                      fontWeight: FontWeight.w900,
                                      fontStyle: FontStyle.italic)),
                              SizedBox(height: f * 0.6),
                              Text(
                                  d.get('exit.text',
                                      fallback:
                                          'Shall I keep your progress? Next time you can continue right where you stopped.'),
                                  textAlign: TextAlign.center,
                                  style: HexColors.inkText(
                                      fontSize: f,
                                      fontWeight: FontWeight.w600,
                                      height: 1.3)),
                              SizedBox(height: f * 1.1),
                              BevelButton(
                                key: saveKey,
                                compact: true,
                                label: d.get('exit.save',
                                    fallback: 'Save and leave'),
                                onPressed: onSave,
                              ),
                              SizedBox(height: f * 0.6),
                              BevelButton(
                                key: discardKey,
                                compact: true,
                                label: d.get('exit.discard',
                                    fallback: 'Leave without saving'),
                                onPressed: onDiscard,
                              ),
                              SizedBox(height: f * 0.4),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                    minHeight: 44, minWidth: 88),
                                child: TextButton(
                                  key: stayKey,
                                  onPressed: onStay,
                                  child: Text(
                                      d.get('exit.stay', fallback: 'Stay'),
                                      style: TextStyle(
                                          color: const Color(0xFF5E4020),
                                          fontSize: f,
                                          fontWeight: FontWeight.w800,
                                          decoration:
                                              TextDecoration.underline)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
