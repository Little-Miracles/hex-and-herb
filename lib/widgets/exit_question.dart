import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Text;

import '../theme.dart';
import 'story_bubble.dart' show bubbleTextStyle;
import 'tr_text.dart';

/// A small question in the apprentice's style (frosted glass, gold rim, the
/// tail points down towards the viewer): "Back to the crossroads?" with two
/// buttons. A tap outside counts as "Stay". The texts are passed in (they
/// come from the data files); this widget fills its parent.
class ExitQuestion extends StatelessWidget {
  const ExitQuestion({
    super.key,
    required this.question,
    required this.confirm,
    required this.cancel,
    required this.onConfirm,
    required this.onCancel,
  });

  final String question;
  final String confirm;
  final String cancel;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  static const Key questionKey = Key('exit_question');
  static const Key yesKey = Key('exit_yes');
  static const Key stayKey = Key('exit_stay');

  static const Color _rim = Color(0xFFE6B84A);

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      GestureDetector(
        key: const Key('exit_barrier'),
        behavior: HitTestBehavior.opaque,
        onTap: onCancel,
        child: const ColoredBox(color: Color(0x66000000)),
      ),
      SafeArea(
        child: Align(
          alignment: const Alignment(0, 0.45),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0x99182234),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _rim, width: 1.5),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(
                            question,
                            key: questionKey,
                            textAlign: TextAlign.center,
                            style: bubbleTextStyle(),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // Rubber (2 Dec): a long label (a translation)
                              // shrinks instead of running off the plate.
                              Flexible(
                                  child: _button(yesKey, confirm, onConfirm,
                                      filled: true)),
                              const SizedBox(width: 12),
                              Flexible(
                                  child: _button(stayKey, cancel, onCancel)),
                            ],
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
                CustomPaint(
                    size: const Size(22, 12), painter: _TailPainter()),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _button(Key key, String label, VoidCallback onTap,
      {bool filled = false}) {
    return Material(
      color: filled ? const Color(0x55E6B84A) : Colors.transparent,
      shape: StadiumBorder(
          side: BorderSide(color: _rim.withOpacity(filled ? 1 : 0.6))),
      child: InkWell(
        key: key,
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 88, minHeight: 44),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    maxLines: 1,
                    style: bubbleTextStyle()
                        .copyWith(color: HexColors.silverBright)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0x99182234));
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = ExitQuestion._rim);
  }

  @override
  bool shouldRepaint(_TailPainter old) => false;
}

/// The small door button of a screen that has no door in its picture (the
/// laboratory). Sits in the top bar; 44 x 44.
class ExitDoorButton extends StatelessWidget {
  const ExitDoorButton({super.key, required this.onTap});

  final VoidCallback onTap;

  static const Key buttonKey = Key('exit_door_button');

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        key: buttonKey,
        padding: EdgeInsets.zero,
        tooltip: 'Exit',
        icon: const Icon(Icons.meeting_room_outlined,
            color: HexColors.silver, size: 26),
        onPressed: onTap,
      ),
    );
  }
}
