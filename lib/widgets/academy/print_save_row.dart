import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../../theme.dart';
import '../tr_text.dart';

/// A gold button with an optional icon: at least 44 x 44, its label shrinks
/// to fit (never cut), whatever the language.
class GoldButton extends StatelessWidget {
  const GoldButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.fontSize = 16,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(math.max(8.0, fontSize * 0.6));
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFE08A), HexColors.goldenGlow, Color(0xFFD9A233)],
            ),
            border: Border.all(color: const Color(0xFF8C6A22), width: 1.2),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.35),
                  blurRadius: 5,
                  offset: const Offset(1, 2)),
            ],
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: radius,
            child: Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: fontSize * 0.6, vertical: fontSize * 0.3),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icon != null) ...[
                      Icon(icon, size: fontSize * 1.15, color: HexColors.ink),
                      SizedBox(width: fontSize * 0.3),
                    ],
                    Text(label,
                        maxLines: 1,
                        style: TextStyle(
                            color: HexColors.ink,
                            fontSize: fontSize,
                            fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Print" and "Save", side by side under a keepsake on the desk. The row is
/// [width] wide (a fraction of the screen, chosen by the desk layout); each
/// button keeps at least 44 x 44.
class PrintSaveRow extends StatelessWidget {
  const PrintSaveRow({
    super.key,
    required this.width,
    required this.fontSize,
    required this.printLabel,
    required this.saveLabel,
    required this.onPrint,
    required this.onSave,
    this.printKey,
    this.saveKey,
  });

  final double width;
  final double fontSize;
  final String printLabel;
  final String saveLabel;
  final VoidCallback onPrint;
  final VoidCallback onSave;
  final Key? printKey;
  final Key? saveKey;

  /// The row is never narrower than two touch targets and a gap.
  static double minWidth = 2 * 44 + 4;

  @override
  Widget build(BuildContext context) {
    final gap = math.max(4.0, width * 0.04);
    return SizedBox(
      width: width,
      height: 44,
      child: Row(children: [
        Expanded(
          child: GoldButton(
              key: printKey,
              label: printLabel,
              icon: Icons.print_rounded,
              fontSize: fontSize,
              onPressed: onPrint),
        ),
        SizedBox(width: gap),
        Expanded(
          child: GoldButton(
              key: saveKey,
              label: saveLabel,
              icon: Icons.download_rounded,
              fontSize: fontSize,
              onPressed: onSave),
        ),
      ]),
    );
  }
}
