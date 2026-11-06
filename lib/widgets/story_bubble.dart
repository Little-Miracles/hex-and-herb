import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Text;

import '../data/story_data.dart';
import '../game/bubble_layout.dart';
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

/// One line of talk to show: who speaks and what. [onDone] is called when the
/// player moves past the last page, the last page's reading time is over, or
/// the bubble is closed.
class BubbleEntry {
  BubbleEntry({
    required this.id,
    required this.text,
    required this.anchor,
    required this.onDone,
  });

  final int id;

  /// English source text (translated on the fly when needed).
  final String text;
  final SpeakerAnchor anchor;
  final VoidCallback onDone;
}

/// All speech bubbles of a scene (dialogue.md): frosted glass, next to the
/// speaker with a tail pointing at them, never covering a speaker's face or
/// each other. When a new bubble appears the older ones glide aside; one that
/// finds no room shrinks to a "…" chip that reopens on tap.
class BubbleStage extends StatefulWidget {
  const BubbleStage({super.key, required this.entries, this.avoid});

  /// Oldest first.
  final List<BubbleEntry> entries;

  /// Parts of the scene the player taps (plaques, candle) for a screen size;
  /// bubbles keep off them when there is any other room.
  final List<Rect> Function(Size screen)? avoid;

  @override
  State<BubbleStage> createState() => _BubbleStageState();
}

class _BubbleStageState extends State<BubbleStage> {
  /// Ids, oldest first. Tapping a chip moves its id to the end (newest).
  final List<int> _order = [];

  @override
  Widget build(BuildContext context) {
    final ids = widget.entries.map((e) => e.id).toSet();
    _order.removeWhere((i) => !ids.contains(i));
    for (final e in widget.entries) {
      if (!_order.contains(e.id)) _order.add(e.id);
    }
    final byId = {for (final e in widget.entries) e.id: e};

    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      final phone = size.width / size.height < 0.65;
      final top = MediaQuery.of(context).padding.top + TopBar.barHeight + 8;
      final maxW = phone
          ? math.min(size.width * 0.8, 380.0)
          : math.min(size.width * 0.40, 380.0);

      final specs = <BubbleSpec>[];
      final anchors = <int, Offset>{};
      final faces = <int, Rect>{};
      for (final id in _order) {
        final a = byId[id]!.anchor;
        final p = a.onImage
            ? CoverMapper(size).toScreen(a.x, a.y)
            : Offset(a.x * size.width, a.y * size.height);
        final face = (a.faceW <= 0 || a.faceH <= 0)
            ? Rect.zero
            : Rect.fromCenter(
                center: p,
                width: a.faceW * size.height,
                height: a.faceH * size.height);
        anchors[id] = p;
        faces[id] = face;
        specs.add(BubbleSpec(
          id: id,
          anchor: p,
          side: switch (a.side) {
            'left' => BubbleSide.left,
            'right' => BubbleSide.right,
            'player' => BubbleSide.player,
            _ => BubbleSide.above,
          },
          size: Size(maxW, _BubbleView.height),
          keepOut: face,
        ));
      }
      final slots = layoutBubbles(size, top, specs,
          avoid: widget.avoid?.call(size) ?? const []);

      return Stack(
        fit: StackFit.expand,
        children: [
          for (final id in _order)
            if (slots[id] != null)
              _BubbleView(
                key: ValueKey(id),
                entry: byId[id]!,
                rect: slots[id]!.rect,
                chip: slots[id]!.chip,
                anchorPoint: anchors[id]!,
                face: faces[id]!,
                onReopen: () => setState(() {
                  _order
                    ..remove(id)
                    ..add(id);
                }),
              ),
        ],
      );
    });
  }
}

enum _TailSide { none, left, right, top, bottom }

class _BubbleView extends StatefulWidget {
  const _BubbleView({
    super.key,
    required this.entry,
    required this.rect,
    required this.chip,
    required this.anchorPoint,
    required this.face,
    required this.onReopen,
  });

  static const int maxLines = 3;
  static const double fontSize = 19;
  static const double lineHeight = 1.25;
  static const double hPad = 16;
  static const double bodyH = maxLines * fontSize * lineHeight;
  static const double height = bodyH + 12 + 44;

  final BubbleEntry entry;
  final Rect rect;
  final bool chip;
  final Offset anchorPoint;
  final Rect face;
  final VoidCallback onReopen;

  @override
  State<_BubbleView> createState() => _BubbleViewState();
}

class _BubbleViewState extends State<_BubbleView> {
  final TypewriterController _typing = TypewriterController();
  int _page = 0;
  String? _finishedKey;
  String? _timerKey;
  Timer? _pageTimer;
  bool _closed = false;
  // Pages shown at the last build, for the timer callback.
  int _pageCount = 1;

  TextStyle get _style => HexColors.inkText(
        fontSize: _BubbleView.fontSize,
        fontWeight: FontWeight.w600,
        height: _BubbleView.lineHeight,
        color: const Color(0xFFEDEFF5),
      ).copyWith(shadows: const [Shadow(color: Colors.black54, blurRadius: 3)]);

  @override
  void dispose() {
    _pageTimer?.cancel();
    super.dispose();
  }

  void _finish() {
    if (_closed) return;
    _closed = true;
    _pageTimer?.cancel();
    widget.entry.onDone();
  }

  void _next() {
    if (_closed) return;
    if (_page < _pageCount - 1) {
      setState(() => _page++);
    } else {
      _finish();
    }
  }

  void _onTap(String key) {
    if (_finishedKey != key) {
      _typing.completeNow();
      return;
    }
    _next();
  }

  /// Each page stays at least 5 s, longer for longer text; then goes on.
  void _armTimer(String key, String pageText) {
    if (_timerKey == key) return;
    _timerKey = key;
    _pageTimer?.cancel();
    _pageTimer = Timer(Duration(milliseconds: bubbleDisplayMs(pageText)), () {
      if (mounted) _next();
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context).language;
    final color = widget.entry.anchor.color;
    return ValueListenableBuilder<int>(
      valueListenable: TranslationService.instance.revision,
      builder: (context, _, __) {
        final shown =
            TranslationService.instance.t(widget.entry.text, lang.code);
        final textW = math.max(120.0, widget.rect.width - _BubbleView.hPad * 2 - 28);
        final pages =
            paginateText(shown, _style, textW, _BubbleView.maxLines);
        _pageCount = pages.length;
        final page = math.min(_page, pages.length - 1);
        final key = '$page|${pages[page]}';
        _armTimer(key, pages[page]);

        return TweenAnimationBuilder<Rect?>(
          tween: RectTween(end: widget.rect),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          builder: (context, animated, _) {
            final rect = animated ?? widget.rect;
            if (widget.chip) return _chip(rect, color);
            return _bubble(rect, color, key, pages, page);
          },
        );
      },
    );
  }

  Widget _chip(Rect rect, Color color) => Positioned.fromRect(
        rect: rect,
        child: Semantics(
          button: true,
          label: 'Show speech',
          child: GestureDetector(
            onTap: widget.onReopen,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Colors.black54,
                border: Border.all(color: color, width: 1.5),
              ),
              child: const Center(
                child: Icon(Icons.more_horiz, color: Color(0xFFEDEFF5)),
              ),
            ),
          ),
        ),
      );

  Widget _bubble(
      Rect rect, Color color, String key, List<String> pages, int page) {
    final tail = _tailSide(rect);
    final tip = _tip(rect, tail);
    final finished = _finishedKey == key;
    final player = widget.entry.anchor.isPlayer;
    return Positioned.fill(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 220),
        builder: (context, t, child) => Opacity(opacity: t, child: child),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Frosted glass: blur what is behind the bubble shape.
            IgnorePointer(
              child: ClipPath(
                clipper: _BubbleClipper(rect, tip, tail),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withOpacity(0.20),
                          Colors.black.withOpacity(0.34),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IgnorePointer(
              child: CustomPaint(
                painter: _RimPainter(rect, tip, tail, color),
              ),
            ),
            Positioned.fromRect(
              rect: rect,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _onTap(key),
                  child: Stack(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                            _BubbleView.hPad + (player ? 8 : 0),
                            12,
                            _BubbleView.hPad + 28,
                            0),
                        child: SizedBox(
                          height: _BubbleView.bodyH,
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
                          onTap: _next,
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
            if (player)
              Positioned(
                left: rect.left - 6,
                top: rect.top - 10,
                child: const _BookEmblem(),
              ),
          ],
        ),
      ),
    );
  }

  /// Which side of the bubble the tail leaves from, toward the speaker.
  _TailSide _tailSide(Rect rect) {
    final a = widget.anchorPoint;
    if (widget.entry.anchor.isPlayer) return _TailSide.bottom;
    final face = widget.face.isEmpty ? Rect.fromLTWH(a.dx, a.dy, 0, 0) : widget.face;
    if (face.left >= rect.right) return _TailSide.right;
    if (face.right <= rect.left) return _TailSide.left;
    if (face.top >= rect.bottom) return _TailSide.bottom;
    if (face.bottom <= rect.top) return _TailSide.top;
    return _TailSide.none;
  }

  Offset _tip(Rect rect, _TailSide side) {
    final a = widget.anchorPoint;
    final f = widget.face;
    final hasFace = !f.isEmpty;
    switch (side) {
      case _TailSide.right:
        return Offset(hasFace ? f.left + 4 : a.dx - 6, a.dy);
      case _TailSide.left:
        return Offset(hasFace ? f.right - 4 : a.dx + 6, a.dy);
      case _TailSide.bottom:
        if (widget.entry.anchor.isPlayer) {
          // The player has no body: the tail points down toward the viewer.
          return Offset(a.dx, math.min(a.dy, rect.bottom + 30));
        }
        return Offset(a.dx, hasFace ? f.top + 4 : a.dy - 4);
      case _TailSide.top:
        return Offset(a.dx, hasFace ? f.bottom - 4 : a.dy + 4);
      case _TailSide.none:
        return a;
    }
  }
}

/// Rounded body plus a tail to [tip], as one path.
Path _bubblePath(Rect rect, Offset tip, _TailSide side) {
  final path = Path()
    ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(18)));
  const half = 14.0;
  switch (side) {
    case _TailSide.right:
      final y = tip.dy.clamp(rect.top + 24, rect.bottom - 24).toDouble();
      path.addPolygon([
        Offset(rect.right - 2, y - half),
        tip,
        Offset(rect.right - 2, y + half),
      ], true);
    case _TailSide.left:
      final y = tip.dy.clamp(rect.top + 24, rect.bottom - 24).toDouble();
      path.addPolygon([
        Offset(rect.left + 2, y - half),
        tip,
        Offset(rect.left + 2, y + half),
      ], true);
    case _TailSide.bottom:
      final x = tip.dx.clamp(rect.left + 28, rect.right - 28).toDouble();
      path.addPolygon([
        Offset(x - half, rect.bottom - 2),
        tip,
        Offset(x + half, rect.bottom - 2),
      ], true);
    case _TailSide.top:
      final x = tip.dx.clamp(rect.left + 28, rect.right - 28).toDouble();
      path.addPolygon([
        Offset(x - half, rect.top + 2),
        tip,
        Offset(x + half, rect.top + 2),
      ], true);
    case _TailSide.none:
      break;
  }
  return path;
}

class _BubbleClipper extends CustomClipper<Path> {
  const _BubbleClipper(this.rect, this.tip, this.side);
  final Rect rect;
  final Offset tip;
  final _TailSide side;

  @override
  Path getClip(Size size) => _bubblePath(rect, tip, side);

  @override
  bool shouldReclip(_BubbleClipper old) =>
      old.rect != rect || old.tip != tip || old.side != side;
}

/// The thin coloured rim and a soft outer glow.
class _RimPainter extends CustomPainter {
  const _RimPainter(this.rect, this.tip, this.side, this.color);
  final Rect rect;
  final Offset tip;
  final _TailSide side;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _bubblePath(rect, tip, side);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = color.withOpacity(0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = color.withOpacity(0.95),
    );
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.rect != rect ||
      old.tip != tip ||
      old.side != side ||
      old.color != color;
}

/// A small glowing book: "this is me" for the player's bubble.
class _BookEmblem extends StatelessWidget {
  const _BookEmblem();

  @override
  Widget build(BuildContext context) => Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF2A2140),
          border: Border.all(color: HexColors.goldenGlow, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: HexColors.goldenGlow.withOpacity(0.7),
              blurRadius: 12,
              spreadRadius: 1,
            ),
          ],
        ),
        child: const Icon(Icons.menu_book_rounded,
            size: 18, color: HexColors.goldenGlow),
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
            icon: Icon(icon, color: const Color(0xFFEDEFF5), size: 24),
            onPressed: onTap,
          ),
        ),
      ),
    );
  }
}
