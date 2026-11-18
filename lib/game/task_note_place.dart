import 'dart:math' as math;
import 'dart:ui';

/// Where the task note may stand. Pure maths: the note is always fully on the
/// screen, and never under the top bar ([top] is the bar's lower edge).
class TaskNotePlace {
  const TaskNotePlace._();

  /// [topLeft] moved to the nearest place where a [note] of that size lies
  /// fully inside [screen] (below [top], above [bottom] pixels from the end).
  static Offset clamp(Offset topLeft, Size note, Size screen,
      {double top = 0, double bottom = 0, double margin = 0}) {
    final maxX = math.max(0.0, screen.width - note.width - margin);
    final maxY = math.max(top, screen.height - note.height - bottom);
    return Offset(
      topLeft.dx.clamp(math.min(margin, maxX), maxX).toDouble(),
      topLeft.dy.clamp(top, maxY).toDouble(),
    );
  }

  /// The first place: on a phone near the bottom (the ceiling stays free),
  /// otherwise at the top under the bar. [alignRight] puts it at the right
  /// edge (away from Baba Yaga when she stands at the left).
  static Offset initial(Size note, Size screen,
      {required bool phone,
      required double top,
      required double bottom,
      required double margin,
      required double gap,
      required double phoneBottomGap,
      bool alignRight = false}) {
    final y = phone
        ? screen.height - note.height - bottom - phoneBottomGap
        : top + gap;
    final x = alignRight ? screen.width - note.width - margin : margin;
    return clamp(Offset(x, y), note, screen,
        top: top, bottom: bottom, margin: margin);
  }
}
