import 'package:flutter/widgets.dart';
import '../../data/play_clear_config.dart';
import '../../game/goal_line.dart';
import '../../game/language_state.dart';
import '../../services/translation_service.dart';
import '../../theme.dart';

/// The glyph in a goal sentence that is painted as a check box.
const String kTickGlyph = '\u2610';

/// One sentence that says what to do now. The whole sentence is translated
/// as one piece; a [kTickGlyph] in it is painted as a box (filled when the
/// matching entry of [ticks] is true). A missing [stepText] keeps the
/// previous line (see [GoalLineResolver]). It ignores pointers.
class GoalLineBar extends StatefulWidget {
  const GoalLineBar({
    super.key,
    required this.stepText,
    this.ticks = const [],
    this.config = const PlayClearConfig(),
  });

  /// The text of the current step from the data files, or null.
  final String? stepText;
  final List<bool> ticks;
  final PlayClearConfig config;

  @override
  State<GoalLineBar> createState() => _GoalLineBarState();
}

class _GoalLineBarState extends State<GoalLineBar> {
  final GoalLineResolver _resolver = GoalLineResolver();

  @override
  Widget build(BuildContext context) {
    final text = _resolver.resolve(widget.stepText);
    final phone = MediaQuery.of(context).size.aspectRatio < 0.65;
    final width = MediaQuery.of(context).size.width;
    return IgnorePointer(
      child: AnimatedSwitcher(
        duration: Duration(milliseconds: widget.config.goalSwitchMs),
        child: Container(
          key: ValueKey<String>(text),
          constraints: BoxConstraints(maxWidth: width - 16),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: HexColors.nearBlack.withOpacity(0.6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: HexColors.silverDark, width: 1),
          ),
          child: _Translated(
            source: text,
            builder: (shown) => _line(shown, phone),
          ),
        ),
      ),
    );
  }

  Widget _line(String shown, bool phone) {
    final style = HexColors.inkText(
      fontSize: phone ? 17 : 20,
      color: HexColors.silverBright,
    );
    final parts = shown.split(kTickGlyph);
    if (parts.length == 1) {
      return Text(shown, textAlign: TextAlign.center, style: style);
    }
    final spans = <InlineSpan>[];
    for (var i = 0; i < parts.length; i++) {
      if (i > 0) {
        final filled = i - 1 < widget.ticks.length && widget.ticks[i - 1];
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _TickBox(filled: filled, size: style.fontSize ?? 18),
        ));
      }
      spans.add(TextSpan(text: parts[i]));
    }
    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(style: style, children: spans),
    );
  }
}

/// Translates [source] on the fly like the shared Text widget, but hands the
/// final string to [builder] so it can be split afterwards.
class _Translated extends StatelessWidget {
  const _Translated({required this.source, required this.builder});
  final String source;
  final Widget Function(String shown) builder;

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context).language;
    if (lang.code == 'en') return builder(source);
    return ValueListenableBuilder<int>(
      valueListenable: TranslationService.instance.revision,
      builder: (_, __, ___) =>
          builder(TranslationService.instance.t(source, lang.code)),
    );
  }
}

class _TickBox extends StatelessWidget {
  const _TickBox({required this.filled, required this.size});
  final bool filled;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: CustomPaint(
        key: ValueKey<bool>(filled),
        size: Size.square(size),
        painter: _TickPainter(filled),
      ),
    );
  }
}

class _TickPainter extends CustomPainter {
  _TickPainter(this.filled);
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
        Offset.zero & size, Radius.circular(size.width * 0.18));
    canvas.drawRRect(
        box, Paint()..color = HexColors.nearBlack.withOpacity(0.5));
    canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = HexColors.silver);
    if (!filled) return;
    final w = size.width;
    final check = Path()
      ..moveTo(w * 0.2, w * 0.55)
      ..lineTo(w * 0.42, w * 0.76)
      ..lineTo(w * 0.82, w * 0.26);
    canvas.drawPath(
        check,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = HexColors.goldenGlow);
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.filled != filled;
}
