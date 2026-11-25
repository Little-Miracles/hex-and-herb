import 'package:flutter/material.dart' hide Text;

import '../data/story_data.dart';
import '../theme.dart';
import 'panel_scale.dart';
import 'spell_line_text.dart';
import 'tr_text.dart';

/// The words written on a satchel scroll (14 Nov): the heading and the lines.
/// The lines stay in English; a small grey translation shows under each in
/// other languages.
class ScrollTextView extends StatelessWidget {
  const ScrollTextView({super.key, required this.heading, required this.lines});

  final String heading;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final s = PanelScale.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          heading,
          style: HexColors.inkText(
              fontSize: s.px(22), fontWeight: FontWeight.w800),
        ),
        SizedBox(height: s.px(6)),
        for (final line in lines)
          Padding(
            padding: EdgeInsets.only(bottom: s.px(6)),
            child: SpellLineText(
              english: line,
              textAlign: TextAlign.left,
              hintColor: const Color(0xFF6E6252),
              style: HexColors.inkText(
                  fontSize: s.px(19), fontWeight: FontWeight.w700, height: 1.25),
            ),
          ),
      ],
    );
  }
}

/// The scroll window itself, scaled by its own width (up to 520 px).
class ScrollTextWindow extends StatelessWidget {
  const ScrollTextWindow({super.key, required this.heading, required this.lines});

  final String heading;
  final List<String> lines;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: PanelScaleBuilder(
          reference: 390,
          builder: (context, s) => Material(
            key: const ValueKey('scroll_text_window'),
            color: HexColors.parchment,
            elevation: 10,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(s.px(16)),
              side: const BorderSide(color: Color(0xFF6B4A2B), width: 2),
            ),
            child: Stack(children: [
              SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    s.px(20), s.px(16), s.px(48), s.px(16)),
                child: ScrollTextView(heading: heading, lines: lines),
              ),
              Positioned(
                right: 2,
                top: 2,
                child: IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close, color: HexColors.ink),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ]),
          ),
        ),
      );
}

/// Opens a satchel scroll ([itemId]) to read, over everything; nothing
/// happens for an item that is not a scroll.
Future<void> showScrollText(BuildContext context, String itemId) async {
  await StoryData.instance.load();
  final text = StoryData.instance.scrollText(itemId);
  if (text == null || !context.mounted) return;
  // ignore: use_build_context_synchronously
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Scroll',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, __, ___) => Center(
      child: ScrollTextWindow(heading: text.$1, lines: text.$2),
    ),
  );
}
