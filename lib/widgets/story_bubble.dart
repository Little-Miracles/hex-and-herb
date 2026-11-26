import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Text;

import '../game/pause_controller.dart';
import '../data/story_data.dart';
import '../game/audio_state.dart';
import '../game/bubble_layout.dart';
import '../game/bubble_text.dart';
import '../game/language_state.dart';
import '../game/voice_service.dart';
import '../services/translation_service.dart';
import '../theme.dart';
import 'bubble_shape.dart';
import 'cover_frames.dart';
import 'panel_scale.dart';
import 'top_bar.dart';
import 'typewriter_text.dart';

/// One line of talk to show: who speaks and what. [onDone] is called when the
/// player moves past the last page, the last page's reading time is over, or
/// the bubble is closed.
class BubbleEntry {
  BubbleEntry({
    required this.id,
    required this.text,
    required this.anchor,
    required this.onDone,
    this.speaker,
    this.lineKey,
    this.autoCloseMs,
    this.showClose = true,
  });

  final int id;

  /// A short remark: the bubble closes by itself after this many
  /// milliseconds instead of the usual reading time. Null = usual.
  final int? autoCloseMs;

  /// False hides the ✕ (a remark that needs no closing).
  final bool showClose;

  /// Key of the line in the story data (`lineSounds` in dialogue.json).
  final String? lineKey;

  /// Speaker id for the voice sound (`voices` in dialogue.json); null = none.
  final String? speaker;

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
  const BubbleStage(
      {super.key, required this.entries, this.avoid, this.pan = 0.5});

  /// The view of a picture wider than the screen (see [CoverMapper.pan]).
  final double pan;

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

  /// The page each bubble shows now.
  final Map<int, int> _pageOf = {};

  /// Pages per (language, width, text); measuring is not free.
  final Map<String, List<String>> _pageCache = {};

  List<String> _pagesFor(
      String text, String lang, double textW, double scale, TextStyle style) {
    final key = '$lang|${textW.round()}|$scale|${style.fontSize}|$text';
    if (_pageCache.length > 200) _pageCache.clear();
    return _pageCache.putIfAbsent(
        key, () => paginateBubble(text, style, textW, scale: scale));
  }

  @override
  Widget build(BuildContext context) {
    final ids = widget.entries.map((e) => e.id).toSet();
    _order.removeWhere((i) => !ids.contains(i));
    _pageOf.removeWhere((i, _) => !ids.contains(i));
    for (final e in widget.entries) {
      if (!_order.contains(e.id)) _order.add(e.id);
    }
    final byId = {for (final e in widget.entries) e.id: e};
    final lang = LanguageScope.of(context).language.code;
    final scale = MediaQuery.textScaleFactorOf(context);

    return ValueListenableBuilder<int>(
      valueListenable: TranslationService.instance.revision,
      builder: (context, _, __) => LayoutBuilder(builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        final phone = size.width / size.height < 0.65;
        final top = MediaQuery.of(context).padding.top + TopBar.barHeight + 8;
        final maxW = phone
            ? math.min(size.width * 0.8, 380.0)
            : math.min(size.width * 0.40, 380.0);
        // Text and padding follow the bubble width (312 px on a 390 px
        // phone). They shrink on a narrower phone but do not grow: the bubble
        // is capped at 380 px, so larger text would only mean more pages.
        final panel =
            PanelScale(maxW, reference: kBubbleReferenceWidth, maxScale: 1);
        final style = bubbleTextStyle(fontSize: panel.px(19));
        final padX = panel.px(kBubblePadL) + kBubblePadR;

        final specs = <BubbleSpec>[];
        final anchors = <int, Offset>{};
        final faces = <int, Rect>{};
        final pages = <int, List<String>>{};
        final pageNow = <int, int>{};
        for (final id in _order) {
          final entry = byId[id]!;
          final a = entry.anchor;
          final p = a.onImage
              ? CoverMapper(size, pan: widget.pan).toScreen(a.x, a.y)
              : Offset(a.x * size.width, a.y * size.height);
          final face = (a.faceW <= 0 || a.faceH <= 0)
              ? Rect.zero
              : Rect.fromCenter(
                  center: p,
                  width: a.faceW * size.height,
                  height: a.faceH * size.height);
          anchors[id] = p;
          faces[id] = face;

          final shown = TranslationService.instance.t(entry.text, lang);
          final list = _pagesFor(shown, lang, maxW - padX, scale, style);
          final page = math.min(_pageOf[id] ?? 0, list.length - 1);
          pages[id] = list;
          pageNow[id] = page;
          double heightFor(double w) => bubbleHeight(
              measureBubbleText(list[page], style, w - padX, scale), panel);

          specs.add(BubbleSpec(
            id: id,
            anchor: p,
            side: switch (a.side) {
              'left' => BubbleSide.left,
              'right' => BubbleSide.right,
              'player' => BubbleSide.player,
              _ => BubbleSide.above,
            },
            size: Size(maxW, heightFor(maxW)),
            keepOut: face,
            heightFor: heightFor,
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
                  panel: panel,
                  entry: byId[id]!,
                  rect: slots[id]!.rect,
                  chip: slots[id]!.chip,
                  anchorPoint: anchors[id]!,
                  face: faces[id]!,
                  pages: pages[id]!,
                  page: pageNow[id]!,
                  onPage: (p) => setState(() => _pageOf[id] = p),
                  onReopen: () => setState(() {
                    _order
                      ..remove(id)
                      ..add(id);
                  }),
                ),
          ],
        );
      }),
    );
  }
}

/// Space around the text inside a bubble: the right column holds the ✕ and ▶.
const double kBubblePadL = 20;
const double kBubblePadR = 44;
const double kBubblePadT = 14;
const double kBubblePadB = 16;

/// Width of a bubble on a 390 px phone; sizes inside follow the real width.
const double kBubbleReferenceWidth = 312;

/// Both buttons (40 px each) must fit in the right column.
const double kBubbleMinHeight = 88;

/// Bubble height for a text of [textHeight]: it grows with the text.
double bubbleHeight(double textHeight, PanelScale panel) => math.max(
    kBubbleMinHeight,
    textHeight + panel.px(kBubblePadT) + panel.px(kBubblePadB));

/// The bubble text: frosted-glass look, light silver, soft shadow.
TextStyle bubbleTextStyle({double fontSize = 19}) => HexColors.inkText(
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      height: 1.25,
      color: const Color(0xFFEDEFF5),
    ).copyWith(shadows: const [Shadow(color: Colors.black54, blurRadius: 3)]);

class _BubbleView extends StatefulWidget {
  const _BubbleView({
    super.key,
    required this.panel,
    required this.entry,
    required this.rect,
    required this.chip,
    required this.anchorPoint,
    required this.face,
    required this.pages,
    required this.page,
    required this.onPage,
    required this.onReopen,
  });

  final PanelScale panel;
  final BubbleEntry entry;
  final Rect rect;
  final bool chip;
  final Offset anchorPoint;
  final Rect face;

  /// All pages of the text in the current language, and the one shown.
  final List<String> pages;
  final int page;
  final ValueChanged<int> onPage;
  final VoidCallback onReopen;

  @override
  State<_BubbleView> createState() => _BubbleViewState();
}

class _BubbleViewState extends State<_BubbleView> {
  final TypewriterController _typing = TypewriterController();
  String? _finishedKey;
  String? _timerKey;
  Timer? _pageTimer;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    // The voice sound plays once, when the bubble starts typing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final who = widget.entry.speaker;
      final audio = mounted ? AudioStateScope.maybeOf(context) : null;
      if (who != null && audio != null && !_closed) {
        VoiceService.instance
            .speak(who, audio, lineKey: widget.entry.lineKey)
            .ignore();
      }
    });
  }

  @override
  void dispose() {
    _pageTimer?.cancel();
    _stopVoice();
    super.dispose();
  }

  void _stopVoice() {
    final who = widget.entry.speaker;
    if (who != null) VoiceService.instance.stop(who);
  }

  // Showing the whole text: the bubble stays, so a looping voice goes on.
  void _skipTyping() {
    final who = widget.entry.speaker;
    if (who != null) VoiceService.instance.skipTyping(who);
  }

  void _finish() {
    if (_closed) return;
    _closed = true;
    _pageTimer?.cancel();
    _stopVoice();
    widget.entry.onDone();
  }

  void _next() {
    if (_closed) return;
    if (widget.page < widget.pages.length - 1) {
      widget.onPage(widget.page + 1);
    } else {
      _finish();
    }
  }

  void _onTap(String key) {
    if (_finishedKey != key) {
      _skipTyping();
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
    final ms = widget.entry.autoCloseMs ?? bubbleDisplayMs(pageText);
    _pageTimer = PausableTimer(Duration(milliseconds: ms), () {
      if (mounted) _next();
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.entry.anchor.color;
    final pageText = widget.pages[widget.page];
    final key = '${widget.page}|$pageText';
    _armTimer(key, pageText);

    return TweenAnimationBuilder<Rect?>(
      // A new size (the next page) appears at once; only a pure move glides,
      // so the text never sticks out of the shape.
      key: ValueKey(
          '${widget.rect.width.round()}x${widget.rect.height.round()}'),
      tween: RectTween(end: widget.rect),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) {
        final rect = animated ?? widget.rect;
        if (widget.chip) return _chip(rect, color);
        return _bubble(rect, color, key, pageText);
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

  Widget _bubble(Rect rect, Color color, String key, String pageText) {
    final tip = _tip(rect);
    final path = bubblePath(rect, tip);
    final finished = _finishedKey == key;
    final player = widget.entry.anchor.isPlayer;
    // The text is laid out for the final size; only the shape glides.
    final target = widget.rect;
    final padT = widget.panel.px(kBubblePadT);
    final bodyH = target.height - padT - widget.panel.px(kBubblePadB);
    return Positioned.fill(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 220),
        builder: (context, t, child) => Opacity(opacity: t, child: child),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Frosted glass: blur what is behind the one-piece bubble shape.
            IgnorePointer(
              child: ClipPath(
                clipper: _PathClipper(path),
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
              child: CustomPaint(painter: _RimPainter(path, color)),
            ),
            Positioned(
              left: rect.left,
              top: rect.top,
              width: target.width,
              height: target.height,
              child: Material(
                type: MaterialType.transparency,
                child: GestureDetector(
                  key: ValueKey('bubble_rect_${widget.entry.id}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _onTap(key),
                  child: Stack(
                    children: [
                      Positioned(
                        left: widget.panel.px(kBubblePadL),
                        top: padT,
                        right: kBubblePadR,
                        height: bodyH,
                        child: SizedBox(
                          key: ValueKey('bubble_body_${widget.entry.id}'),
                          child: TypewriterText(
                            key: ValueKey(key),
                            text: pageText,
                            controller: _typing,
                            style:
                                bubbleTextStyle(fontSize: widget.panel.px(19)),
                            onFinished: () {
                              if (mounted) {
                                setState(() => _finishedKey = key);
                              }
                            },
                          ),
                        ),
                      ),
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: _BubbleButton(
                          icon: Icons.play_arrow_rounded,
                          visible: finished,
                          onTap: _next,
                        ),
                      ),
                      Positioned(
                        right: 2,
                        top: 2,
                        child: _BubbleButton(
                          icon: Icons.close,
                          visible: widget.entry.showClose,
                          onTap: _finish,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Invisible marker on the tail tip (for tests).
            Positioned(
              left: tip.dx,
              top: tip.dy,
              child: SizedBox.shrink(
                  key: ValueKey('bubble_tip_${widget.entry.id}')),
            ),
            if (player)
              Positioned(
                left: rect.left - 6,
                top: rect.top - 10,
                child: _BookEmblem(size: widget.panel.px(30)),
              ),
          ],
        ),
      ),
    );
  }

  /// The tail tip: on the speaker's face, a little inside its edge nearest
  /// the bubble. The player has no body: the tail points down, to the viewer.
  Offset _tip(Rect rect) {
    final a = widget.anchorPoint;
    if (widget.entry.anchor.isPlayer) {
      return Offset(a.dx, math.min(a.dy, rect.bottom + 30));
    }
    final to = rect.center - a;
    if (to.distance < 1) return a;
    final f = widget.face;
    if (f.isEmpty) return a + to / to.distance * 6;
    // Walk from the face centre towards the bubble to the face edge, stop
    // a little before it.
    final tx = to.dx == 0 ? double.infinity : (f.width / 2) / to.dx.abs();
    final ty = to.dy == 0 ? double.infinity : (f.height / 2) / to.dy.abs();
    final t = math.min(1.0, math.min(tx, ty)) * 0.85;
    return a + to * t;
  }
}

class _PathClipper extends CustomClipper<Path> {
  const _PathClipper(this.path);
  final Path path;

  @override
  Path getClip(Size size) => path;

  @override
  bool shouldReclip(_PathClipper old) => old.path != path;
}

/// The thin coloured rim and a soft outer glow, both along the one outline.
class _RimPainter extends CustomPainter {
  const _RimPainter(this.path, this.color);
  final Path path;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round
        ..color = color.withOpacity(0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..color = color.withOpacity(0.95),
    );
  }

  @override
  bool shouldRepaint(_RimPainter old) => old.path != path || old.color != color;
}

/// A small glowing book: "this is me" for the player's bubble.
class _BookEmblem extends StatelessWidget {
  const _BookEmblem({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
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
        child: Icon(Icons.menu_book_rounded,
            size: size * 0.6, color: HexColors.goldenGlow),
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
          width: 40,
          height: 40,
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
