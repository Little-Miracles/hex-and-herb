import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../../data/academy_return_config.dart';
import '../../game/academy_cards.dart';
import '../../theme.dart';
import '../tr_text.dart';

/// Width / height of the card pictures (896 x 1200).
const double kCardAspect = 896 / 1200;

/// The cards on the desk: seven cards fly out of the deck into a fan, each
/// turning over once as it lands. A tap brings a card to the middle, where it
/// can be turned back and forth and taken with the stars.
///
/// Sizes are fractions of the screen height (and shrink on a narrow screen so
/// the whole fan always fits). Only the buttons keep a 44 px minimum.
class CardTable extends StatefulWidget {
  const CardTable({
    super.key,
    required this.config,
    required this.taken,
    required this.stars,
    required this.onTake,
    this.onIntroDone,
  });

  final AcademyReturnConfig config;
  final Set<String> taken;

  /// The stars the player has now.
  final int stars;

  /// The player pressed "Take it".
  final void Function(AcademyCardDef card) onTake;

  final VoidCallback? onIntroDone;

  static Key cardKey(String id) => ValueKey('academy_card_$id');
  static const Key takeKey = ValueKey('academy_card_take');

  @override
  State<CardTable> createState() => _CardTableState();
}

class _CardTableState extends State<CardTable> with TickerProviderStateMixin {
  static const int _stagger = 170; // ms between two cards leaving the deck
  static const int _flight = 750; // ms of one card's flight and turn

  late final List<AcademyCardDef> _cards = widget.config.cards;
  late final AnimationController _intro = AnimationController(
      vsync: this,
      duration:
          Duration(milliseconds: _stagger * (_cards.length - 1) + _flight))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onIntroDone?.call();
    })
    ..forward();
  late final AnimationController _pick = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 380));
  late final AnimationController _turn = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420), value: 1);

  String? _picked; // the card in the middle (stays while it flies back)
  bool _faceUp = true;

  bool get _introDone => _intro.isCompleted;

  @override
  void dispose() {
    _intro.dispose();
    _pick.dispose();
    _turn.dispose();
    super.dispose();
  }

  void _tapCard(AcademyCardDef card) {
    if (!_introDone) return;
    if (_picked == card.id && _pick.value > 0.5) {
      // A tap on the card in the middle turns it over.
      setState(() => _faceUp = !_faceUp);
      _faceUp ? _turn.forward() : _turn.reverse();
      return;
    }
    setState(() {
      _picked = card.id;
      _faceUp = true;
    });
    _turn.value = 1;
    _pick.forward(from: 0);
  }

  void _putBack() {
    if (_picked == null) return;
    _pick.reverse();
  }

  /// The card in the middle (or still flying there or back).
  bool _isPicked(AcademyCardDef c) => c.id == _picked && _pick.value > 0;

  // ── Geometry ─────────────────────────────────────────────────────────────

  /// Card height: a fraction of the screen height, kept small enough that
  /// the fan of seven fits the screen width.
  double _cardH(Size size) {
    final byHeight = widget.config.cardHeight * size.height;
    final byWidth = size.width * 0.92 / (kCardAspect * 4.3);
    return math.min(byHeight, byWidth / 1) / 1;
  }

  Offset _fanCentre(int i, Size size, double h) {
    final w = h * kCardAspect;
    final step = w * 0.55;
    final k = (i - (_cards.length - 1) / 2);
    final arc = (k * k) * h * 0.012;
    return Offset(size.width / 2 + k * step, size.height * 0.62 + arc);
  }

  double _fanAngle(int i) => (i - (_cards.length - 1) / 2) * 0.07;

  Rect _bigRect(Size size) {
    final maxH = size.height * 0.56;
    final maxW = size.width * 0.86;
    final h = math.min(maxH, maxW / kCardAspect);
    return Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.46),
        width: h * kCardAspect,
        height: h);
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      final h = _cardH(size);
      final w = h * kCardAspect;
      final deck = Offset(widget.config.deck.dx * size.width,
          widget.config.deck.dy * size.height);
      final big = _bigRect(size);

      return AnimatedBuilder(
        animation: Listenable.merge([_intro, _pick, _turn]),
        builder: (context, _) {
          final children = <Widget>[];
          if (_picked != null && _pick.value > 0) {
            children.add(Positioned.fill(
              child: GestureDetector(
                key: const ValueKey('academy_card_dim'),
                behavior: HitTestBehavior.opaque,
                onTap: _putBack,
                child: ColoredBox(
                    color: Colors.black.withOpacity(0.55 * _pick.value)),
              ),
            ));
          }
          // The picked card is drawn last (on top).
          final order = [
            for (var i = 0; i < _cards.length; i++)
              if (!_isPicked(_cards[i])) i,
            for (var i = 0; i < _cards.length; i++)
              if (_isPicked(_cards[i])) i,
          ];
          // The dim layer must sit under the picked card but above the fan.
          final fan = <Widget>[];
          Widget? top;
          for (final i in order) {
            final card = _cards[i];
            final isPicked = _isPicked(card);
            final startMs = i * _stagger;
            final total = _intro.duration!.inMilliseconds;
            final raw =
                ((_intro.value * total - startMs) / _flight).clamp(0.0, 1.0);
            final fly = Curves.easeOutCubic.transform(raw);
            final flip = Curves.easeInOut.transform(raw);

            final home = _fanCentre(i, size, h);
            var centre = Offset.lerp(deck, home, fly)!;
            var angle = _fanAngle(i) * fly;
            var cardW = w, cardH = h;
            var flipValue = flip; // 0 = back, 1 = face
            if (isPicked) {
              final t = Curves.easeOutCubic.transform(_pick.value);
              centre = Offset.lerp(centre, big.center, t)!;
              angle = angle * (1 - t);
              cardW = w + (big.width - w) * t;
              cardH = h + (big.height - h) * t;
              flipValue = _turn.value;
            }
            final widgetCard = Positioned(
              key: CardTable.cardKey(card.id),
              left: centre.dx - cardW / 2,
              top: centre.dy - cardH / 2,
              width: cardW,
              height: cardH,
              child: Opacity(
                opacity: raw == 0 ? 0 : 1,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _tapCard(card),
                  child: Transform.rotate(
                    angle: angle,
                    child: _FlipCard(
                      value: flipValue,
                      back: _CardBack(
                          image: widget.config.cardBack,
                          title: null,
                          taken: false),
                      face: card.isRecipe
                          ? _CardBack(
                              image: widget.config.cardBack,
                              title: card.title,
                              taken: false)
                          : _CardFace(image: card.image),
                    ),
                  ),
                ),
              ),
            );
            if (isPicked) {
              top = widgetCard;
            } else {
              fan.add(widgetCard);
            }
          }
          // fan, then the dim layer (already first in [children]), then top.
          final stack = <Widget>[
            ...fan,
            ...children,
            if (top != null) top,
          ];
          if (_picked != null && _pick.value > 0.2) {
            stack.add(_takeButton(size, big));
          }
          return Stack(fit: StackFit.expand, children: stack);
        },
      );
    });
  }

  Widget _takeButton(Size size, Rect big) {
    final card = _cards.firstWhere((c) => c.id == _picked);
    final taken = widget.taken.contains(card.id);
    final can = canTakeCard(card, _cards, widget.taken, widget.stars);
    final price = chargeFor(card, widget.stars);
    final label = taken
        ? widget.config.text('taken')
        : widget.config.text('take', n: price);
    final fontSize = (size.height * 0.032).clamp(14.0, 26.0);
    return Positioned(
      left: 0,
      right: 0,
      top: big.bottom + size.height * 0.03,
      child: Opacity(
        opacity: _pick.value,
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              child: ElevatedButton(
                key: CardTable.takeKey,
                onPressed: (!taken && can && _pick.isCompleted)
                    ? () => widget.onTake(card)
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: HexColors.goldenGlow,
                  foregroundColor: HexColors.ink,
                  disabledBackgroundColor: HexColors.silverDark,
                  disabledForegroundColor: HexColors.silverBright,
                  padding: EdgeInsets.symmetric(
                      horizontal: fontSize * 1.6, vertical: fontSize * 0.7),
                ),
                child: Text(label,
                    style: TextStyle(
                        fontSize: fontSize, fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A card turning over: [value] 0 shows the [back], 1 shows the [face]. A 3D
/// turn around the vertical axis with a little perspective.
class _FlipCard extends StatelessWidget {
  const _FlipCard(
      {required this.value, required this.back, required this.face});

  final double value;
  final Widget back;
  final Widget face;

  @override
  Widget build(BuildContext context) {
    final angle = value * math.pi;
    final showFace = value >= 0.5;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0012)
        ..rotateY(showFace ? angle - math.pi : angle),
      child: showFace ? face : back,
    );
  }
}

class _CardFace extends StatelessWidget {
  const _CardFace({required this.image});

  final String image;

  @override
  Widget build(BuildContext context) => _shadowed(Image.asset(image,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) =>
          const ColoredBox(color: Color(0xFF3A2A16))));
}

/// The card back. With a [title] it carries the parchment label of the
/// recipe card, drawn in code.
class _CardBack extends StatelessWidget {
  const _CardBack(
      {required this.image, required this.title, required this.taken});

  final String image;
  final String? title;
  final bool taken;

  @override
  Widget build(BuildContext context) {
    return _shadowed(Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(image,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) =>
                const ColoredBox(color: Color(0xFF2D1B4E))),
        if (title != null)
          LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth;
            return Center(
              child: Container(
                width: w * 0.74,
                padding: EdgeInsets.symmetric(
                    horizontal: w * 0.04, vertical: w * 0.05),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFFBF0D6),
                      HexColors.parchment,
                      Color(0xFFD9C197),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(w * 0.03),
                  border: Border.all(
                      color: HexColors.parchmentDark.withOpacity(0.7),
                      width: math.max(1, w * 0.008)),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.4),
                        blurRadius: w * 0.04,
                        offset: Offset(w * 0.01, w * 0.02)),
                  ],
                ),
                child: Text(
                  title!,
                  textAlign: TextAlign.center,
                  style: HexColors.inkText(
                    fontSize: w * 0.095,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
              ),
            );
          }),
      ],
    ));
  }
}

Widget _shadowed(Widget child) => DecoratedBox(
      decoration: BoxDecoration(boxShadow: [
        BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 10,
            offset: const Offset(2, 4)),
      ]),
      child: child,
    );
