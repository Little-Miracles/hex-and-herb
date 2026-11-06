import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../data/story_data.dart';
import '../game/language_state.dart';
import '../services/translation_service.dart';
import '../theme.dart';
import 'cover_frames.dart';
import 'top_bar.dart';
import 'typewriter_text.dart';

/// Splits [text] into pages that each fit in [maxLines] lines of [maxWidth].
/// Words are never cut; a single page always has at least one word.
List<String> paginateText(
  String text,
  TextStyle style,
  double maxWidth,
  int maxLines,
) {
  final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return [''];
  bool fits(String s) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
      maxLines: maxLines + 1,
    )..layout(maxWidth: maxWidth);
    final lines = tp.computeLineMetrics().length;
    tp.dispose();
    return lines <= maxLines;
  }

  final pages = <String>[];
  var current = '';
  for (final w in words) {
    final candidate = current.isEmpty ? w : '$current $w';
    if (current.isNotEmpty && !fits(candidate)) {
      pages.add(current);
      current = w;
    } else {
      current = candidate;
    }
  }
  if (current.isNotEmpty) pages.add(current);
  return pages;
}

/// A parchment speech bubble (dialogue.md): types out the text, never closes
/// by itself. Tap while typing shows all text; tap again or the arrow goes on;
/// the cross closes. Long text is split into pages that fit the space.
///
/// On a portrait phone the bubble becomes a strip at the bottom with a small
/// badge of the speaker. Otherwise it sits beside the speaker, at most ~40% of
/// the screen wide, with its tail pointing at [anchor].
class StoryBubble extends StatefulWidget {
  const StoryBubble({
    super.key,
    required this.text,
    required this.anchor,
    required this.onDone,
  });

  /// English source text (translated on the fly when needed).
  final String text;
  final SpeakerAnchor anchor;

  /// Called when the player moves past the last page or closes the bubble.
  final VoidCallback onDone;

  @override
  State<StoryBubble> createState() => _StoryBubbleState();
}

class _StoryBubbleState extends State<StoryBubble> {
  static const int _maxLines = 4;
  static const double _fontSize = 20;
  static const double _lineHeight = 1.25;
  static const double _hPad = 16;
  static const double _bodyH = _maxLines * _fontSize * _lineHeight;
  static const double _bubbleH = _bodyH + 12 + 44; // text + top pad + arrow row

  final TypewriterController _typing = TypewriterController();
  int _page = 0;
  String? _finishedKey;
  bool _closed = false;

  TextStyle get _style => HexColors.inkText(
        fontSize: _fontSize,
        fontWeight: FontWeight.w600,
        height: _lineHeight,
      );

  void _finish() {
    if (_closed) return;
    _closed = true;
    widget.onDone();
  }

  void _onTap(String key, int pageCount) {
    if (_finishedKey != key) {
      _typing.completeNow();
      return;
    }
    if (_page < pageCount - 1) {
      setState(() => _page++);
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context).language;
    return ValueListenableBuilder<int>(
      valueListenable: TranslationService.instance.revision,
      builder: (context, _, __) {
        final shown = TranslationService.instance.t(widget.text, lang.code);
        return LayoutBuilder(builder: (context, c) {
          final size = Size(c.maxWidth, c.maxHeight);
          final stripMode = size.width / size.height < 0.65;
          final layout = stripMode
              ? _stripLayout(size)
              : _sideLayout(size, MediaQuery.of(context).padding.top);
          final textW = layout.rect.width - _hPad * 2 - (stripMode ? 0 : 0);
          final pages = paginateText(shown, _style, textW, _maxLines);
          final page = math.min(_page, pages.length - 1);
          final key = '$page|${pages[page]}';
          final finished = _finishedKey == key;

          return TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 220),
            builder: (context, t, child) => Opacity(opacity: t, child: child),
            child: Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  child: CustomPaint(
                    painter: _BubblePainter(
                      rect: layout.rect,
                      tip: layout.tip,
                      tailSide: layout.tailSide,
                    ),
                  ),
                ),
                if (stripMode)
                  Positioned(
                    left: 12,
                    top: layout.rect.top + (layout.rect.height - 48) / 2,
                    child: _Badge(color: widget.anchor.color),
                  ),
                Positioned.fromRect(
                  rect: layout.rect,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => _onTap(key, pages.length),
                      child: Stack(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                                _hPad, 12, _hPad, 0),
                            child: SizedBox(
                              height: _bodyH,
                              child: ClipRect(
                                child: TypewriterText(
                                  key: ValueKey(key),
                                  text: pages[page],
                                  controller: _typing,
                                  style: _style,
                                  onFinished: () {
                                    if (mounted) {
                                      setState(() => _finishedKey = key);
                                    }
                                  },
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 4,
                            bottom: 0,
                            child: _BubbleButton(
                              icon: Icons.play_arrow_rounded,
                                              visible: finished,
                              onTap: () => _onTap(key, pages.length),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            top: 0,
                            child: _BubbleButton(
                              icon: Icons.close,
                              visible: true,
                              onTap: _finish,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  _BubbleLayout _stripLayout(Size size) {
    final rect = Rect.fromLTWH(
      76,
      size.height - _bubbleH - 16,
      size.width - 76 - 12,
      _bubbleH,
    );
    return _BubbleLayout(rect, null, _TailSide.none);
  }

  _BubbleLayout _sideLayout(Size size, double safeTop) {
    final a = widget.anchor;
    final Offset p = a.onImage
        ? CoverMapper(size).toScreen(a.x, a.y)
        : Offset(a.x * size.width, a.y * size.height);
    final maxW = math.min(size.width * 0.40, 380.0);
    const minW = 220.0;
    const gap = 28.0;
    final topLimit = safeTop + TopBar.barHeight + 8;
    final bottomLimit = size.height - 12;
    double left, top;
    double width;
    _TailSide tail;
    Offset tip;
    switch (a.side) {
      case 'left':
        width = (p.dx - gap - 8).clamp(minW, maxW);
        left = math.max(8.0, p.dx - gap - width);
        top = (p.dy - _bubbleH / 2)
            .clamp(topLimit, math.max(topLimit, bottomLimit - _bubbleH));
        tail = _TailSide.right;
        tip = Offset(p.dx - 6, p.dy);
      case 'right':
        left = math.min(p.dx + gap, size.width - 8 - minW);
        width = (size.width - 8 - left).clamp(minW, maxW);
        top = (p.dy - _bubbleH / 2)
            .clamp(topLimit, math.max(topLimit, bottomLimit - _bubbleH));
        tail = _TailSide.left;
        tip = Offset(p.dx + 6, p.dy);
      default: // above
        width = maxW.clamp(minW, size.width - 16);
        left = (p.dx - width / 2).clamp(8.0, size.width - 8 - width);
        final bottom = math.min(p.dy - gap, bottomLimit);
        top = math.max(topLimit, bottom - _bubbleH);
        tail = _TailSide.bottom;
        tip = Offset(p.dx, math.min(p.dy - 4, size.height - 4));
    }
    return _BubbleLayout(Rect.fromLTWH(left, top, width, _bubbleH), tip, tail);
  }
}

enum _TailSide { none, left, right, bottom }

class _BubbleLayout {
  const _BubbleLayout(this.rect, this.tip, this.tailSide);
  final Rect rect;
  final Offset? tip;
  final _TailSide tailSide;
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter({
    required this.rect,
    required this.tip,
    required this.tailSide,
  });

  final Rect rect;
  final Offset? tip;
  final _TailSide tailSide;

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(rect, const Radius.circular(18));
    final path = Path()..addRRect(body);
    final t = tip;
    if (t != null && tailSide != _TailSide.none) {
      const half = 14.0;
      switch (tailSide) {
        case _TailSide.right:
          final y = t.dy.clamp(rect.top + 24, rect.bottom - 24);
          path.addPolygon([
            Offset(rect.right - 2, y - half),
            t,
            Offset(rect.right - 2, y + half),
          ], true);
        case _TailSide.left:
          final y = t.dy.clamp(rect.top + 24, rect.bottom - 24);
          path.addPolygon([
            Offset(rect.left + 2, y - half),
            t,
            Offset(rect.left + 2, y + half),
          ], true);
        case _TailSide.bottom:
          final x = t.dx.clamp(rect.left + 28, rect.right - 28);
          path.addPolygon([
            Offset(x - half, rect.bottom - 2),
            t,
            Offset(x + half, rect.bottom - 2),
          ], true);
        case _TailSide.none:
          break;
      }
    }
    canvas.drawShadow(path, Colors.black, 6, true);
    canvas.drawPath(path, Paint()..color = HexColors.parchment);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFF6B4A2B),
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.rect != rect || old.tip != tip || old.tailSide != tailSide;
}

/// Small round portrait stand-in of the speaker for the phone strip.
class _Badge extends StatelessWidget {
  const _Badge({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(color: HexColors.parchment, width: 2),
        ),
      );
}

class _BubbleButton extends StatelessWidget {
  const _BubbleButton({
    required this.icon,
    required this.visible,
    required this.onTap,
  });

  final IconData icon;
  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: visible ? 1 : 0,
      child: IgnorePointer(
        ignoring: !visible,
        child: SizedBox(
          width: 44,
          height: 44,
          child: IconButton(
            padding: EdgeInsets.zero,
            icon: Icon(icon, color: HexColors.ink, size: 24),
            onPressed: onTap,
          ),
        ),
      ),
    );
  }
}
