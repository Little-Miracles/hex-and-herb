import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../../data/academy_return_config.dart';
import '../../game/academy_cards.dart';
import '../../theme.dart';
import '../top_bar.dart';
import '../tr_text.dart';
import 'print_save_row.dart';

/// Width / height of the card pictures (896 x 1200).
const double kCardAspect = 896 / 1200;

/// Where the things of the desk stand on a screen of a given size: the recipe
/// sheet, the fan of cards and the "My cards" stack. Every number is a
/// fraction of the screen, so a phone shows them smaller, never cut.
class DeskLayout {
  const DeskLayout({
    required this.sheet,
    required this.fanCentre,
    required this.cardH,
    required this.stack,
  });

  /// The small recipe card (one card's size), mirror of the stack.
  final Rect sheet;

  /// The middle of the fan and the height of one card in it.
  final Offset fanCentre;
  final double cardH;

  /// The slot of the "My cards" stack (one card's size).
  final Rect stack;

  double get cardW => cardH * kCardAspect;

  /// [top] is the bottom of the top bar. The strip under it holds "Play
  /// again".
  static DeskLayout of(Size size, double top, double cardHeightFraction) {
    final w = size.width, h = size.height;
    final contentTop = top + 52;
    if (w >= h) {
      final cardH =
          math.min(cardHeightFraction * h, 0.5 * w / (kCardAspect * 3.75));
      final stackW = math.min(0.12 * w, 0.24 * h * kCardAspect);
      return DeskLayout(
        sheet: Rect.fromCenter(
            center: Offset(0.10 * w, 0.42 * h),
            width: stackW,
            height: stackW / kCardAspect),
        fanCentre: Offset(0.565 * w, 0.56 * h),
        cardH: cardH,
        stack: Rect.fromCenter(
            center: Offset(0.90 * w, 0.42 * h),
            width: stackW,
            height: stackW / kCardAspect),
      );
    }
    final cardH =
        math.min(cardHeightFraction * h, 0.92 * w / (kCardAspect * 3.75));
    final stackW = math.min(0.22 * w, 0.2 * h * kCardAspect);
    final stackH = stackW / kCardAspect;
    return DeskLayout(
      sheet: Rect.fromCenter(
          center: Offset(0.15 * w, contentTop + stackH / 2 + 0.01 * h),
          width: stackW,
          height: stackH),
      fanCentre: Offset(0.5 * w, 0.64 * h),
      cardH: cardH,
      stack: Rect.fromCenter(
          center: Offset(0.85 * w, contentTop + stackH / 2 + 0.01 * h),
          width: stackW,
          height: stackH),
    );
  }
}

/// A taken card on its way to the stack.
class _Flight {
  _Flight(this.controller, this.from, this.fromSize, this.fromAngle);

  final AnimationController controller;
  final Offset from;
  final Size fromSize;
  final double fromAngle;
}

/// The desk of the Academy: the recipe sheet (a free gift, set by the
/// screen), the fan of cards each with its price, and the "My cards" stack.
/// A tap on a card brings it to the middle, where it can be turned and taken
/// with the stars; a taken card slides to the stack and the others close the
/// gap. A tap on the stack shows the taken cards large.
///
/// Sizes are fractions of the screen (see [DeskLayout]); only buttons keep a
/// 44 px minimum.
class CardTable extends StatefulWidget {
  const CardTable({
    super.key,
    required this.config,
    required this.taken,
    required this.stars,
    required this.onTake,
    required this.onPrint,
    this.onSave,
    this.onSheetPrint,
    this.onSheetSave,
    this.deal = true,
    this.sheet,
    this.header,
    this.shopClosed = false,
    this.owned = const {},
  });

  final AcademyReturnConfig config;
  final Set<String> taken;

  /// The stars the player has now.
  final int stars;

  /// The player pressed "Take it".
  final void Function(AcademyCardDef card) onTake;

  /// "Print my cards" in the viewer of the stack.
  final VoidCallback onPrint;

  /// "Save" under "My cards" (shown once a card is taken).
  final VoidCallback? onSave;

  /// "Print" and "Save" under the small recipe card.
  final VoidCallback? onSheetPrint;
  final VoidCallback? onSheetSave;

  /// False until the cards should fly out of the deck.
  final bool deal;

  /// The recipe sheet; it stands at [DeskLayout.sheet].
  final Widget? sheet;

  /// A row under the top bar ("Play again"); it stays under the dim layer.
  final Widget? header;

  /// A replay of the demo (1 Dec): every card stays in the fan, the [owned]
  /// ones are marked, the others are dimmed, and nothing can be taken.
  final bool shopClosed;
  final Set<String> owned;

  static Key cardKey(String id) => ValueKey('academy_card_$id');
  static Key tagKey(String id) => ValueKey('academy_card_tag_$id');
  static Key stackedKey(String id) => ValueKey('academy_stacked_$id');
  static const Key takeKey = ValueKey('academy_card_take');
  static const Key stackKey = ValueKey('academy_my_cards');
  static const Key viewerKey = ValueKey('academy_viewer_card');
  static const Key viewerCloseKey = ValueKey('academy_viewer_close');
  static const Key printKey = ValueKey('academy_print');
  static const Key stackPrintKey = ValueKey('academy_stack_print');
  static const Key stackSaveKey = ValueKey('academy_stack_save');
  static const Key sheetPrintKey = ValueKey('academy_sheet_print');
  static const Key sheetSaveKey = ValueKey('academy_sheet_save');
  static const Key crossroadsLineKey = ValueKey('academy_crossroads_line');

  @override
  State<CardTable> createState() => _CardTableState();
}

class _CardTableState extends State<CardTable> with TickerProviderStateMixin {
  static const int _stagger = 170; // ms between two cards leaving the deck
  static const int _flight = 750; // ms of one card's flight and turn
  static const int _slideMs = 600; // a taken card to the stack
  static const int _closeMs = 400; // the others close the gap

  late final List<AcademyCardDef> _cards = widget.config.cards;
  late List<String> _fan = [
    for (final c in _cards)
      if (widget.shopClosed || !widget.taken.contains(c.id)) c.id
  ];
  late List<String> _oldFan = List.of(_fan);
  late final List<String> _stackOrder = [
    for (final c in _cards)
      if (widget.taken.contains(c.id)) c.id
  ];
  final Map<String, _Flight> _flights = {};

  late final AnimationController _intro = AnimationController(
      vsync: this,
      duration:
          Duration(milliseconds: _stagger * (_cards.length - 1) + _flight));
  late final AnimationController _pick = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 380));
  late final AnimationController _turn = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  late final AnimationController _close = AnimationController(
      vsync: this, duration: const Duration(milliseconds: _closeMs), value: 1);

  String? _picked; // the card in the middle (stays while it flies back)
  bool _faceUp = true;

  bool _viewing = false;
  int _viewIndex = 0;
  bool _viewFace = true;

  Size _size = const Size(1280, 800);
  double _top = 0;

  AcademyCardDef _def(String id) => _cards.firstWhere((c) => c.id == id);

  bool get _introDone => _intro.isCompleted;

  /// A replay dims the cards that are not owned.
  bool _dimmed(String id) => widget.shopClosed && !widget.owned.contains(id);

  @override
  void initState() {
    super.initState();
    if (widget.deal) _intro.forward();
  }

  @override
  void didUpdateWidget(CardTable old) {
    super.didUpdateWidget(old);
    if (widget.deal && !old.deal) _intro.forward();
    for (final id in [
      for (final c in _cards)
        if (widget.taken.contains(c.id) && !_stackOrder.contains(c.id)) c.id
    ]) {
      _startFlight(id);
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _pick.dispose();
    _turn.dispose();
    _close.dispose();
    for (final f in _flights.values) {
      f.controller.dispose();
    }
    super.dispose();
  }

  // ── Taking ───────────────────────────────────────────────────────────────

  void _startFlight(String id) {
    final layout = DeskLayout.of(_size, _top, widget.config.cardHeight);
    late final Offset from;
    late final Size fromSize;
    late final double angle;
    if (_picked == id && _pick.value > 0) {
      final big = _bigRect(_size);
      final t = Curves.easeOutCubic.transform(_pick.value);
      final home = _fanCentre(_k(id), layout);
      from = Offset.lerp(home, big.center, t)!;
      fromSize = Size.lerp(Size(layout.cardW, layout.cardH), big.size, t)!;
      angle = 0;
    } else {
      from = _fanCentre(_k(id), layout);
      fromSize = Size(layout.cardW, layout.cardH);
      angle = _fanAngle(_k(id));
    }
    if (_picked == id) {
      _picked = null;
      _pick.value = 0;
    }
    _oldFan = List.of(_fan);
    _fan = List.of(_fan)..remove(id);
    _stackOrder.add(id);
    final c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: _slideMs));
    c.addStatusListener((s) {
      if (s != AnimationStatus.completed || !mounted) return;
      setState(() => _flights.remove(id));
      c.dispose();
    });
    _flights[id] = _Flight(c, from, fromSize, angle);
    c.forward();
    _close.forward(from: 0);
  }

  // ── Picking ──────────────────────────────────────────────────────────────

  void _tapCard(AcademyCardDef card) {
    if (!_introDone || _viewing) return;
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
  bool _isPicked(String id) => id == _picked && _pick.value > 0;

  // ── Geometry ─────────────────────────────────────────────────────────────

  /// The place of a card in the fan, as a distance from the middle in cards;
  /// it glides while the others close the gap.
  double _k(String id) {
    final now = _fan.indexOf(id);
    final newIdx = now < 0 ? _oldFan.indexOf(id) : now;
    final oldIdx = _oldFan.contains(id) ? _oldFan.indexOf(id) : newIdx;
    final kNew = newIdx - (_fan.length - 1) / 2;
    final kOld = oldIdx - (_oldFan.length - 1) / 2;
    final t = Curves.easeInOut.transform(_close.value);
    return kOld + (kNew - kOld) * t;
  }

  Offset _fanCentre(double k, DeskLayout l) {
    final step = l.cardW * 0.55;
    return Offset(
        l.fanCentre.dx + k * step, l.fanCentre.dy + k * k * l.cardH * 0.012);
  }

  double _fanAngle(double k) => k * 0.07;

  Rect _bigRect(Size size) {
    final maxH = size.height * 0.5;
    final maxW = size.width * 0.86;
    final h = math.min(maxH, maxW / kCardAspect);
    return Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.40),
        width: h * kCardAspect,
        height: h);
  }

  /// A taken card's place in the stack: each one a little higher.
  Offset _stackCentre(DeskLayout l, int index) {
    final lift = l.stack.width * 0.035 * math.min(index, 6);
    return l.stack.center.translate(lift, -lift);
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top + TopBar.barHeight + 4;
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      _size = size;
      _top = top;
      final layout = DeskLayout.of(size, top, widget.config.cardHeight);
      final deck = Offset(widget.config.deck.dx * size.width,
          widget.config.deck.dy * size.height);

      return AnimatedBuilder(
        animation: Listenable.merge([
          _intro,
          _pick,
          _turn,
          _close,
          for (final f in _flights.values) f.controller,
        ]),
        builder: (context, _) {
          final h = layout.cardH, w = layout.cardW;
          final stars = widget.stars;
          final total = _intro.duration!.inMilliseconds;
          final layers = <Widget>[];

          if (widget.sheet != null) {
            layers.add(
                Positioned.fromRect(rect: layout.sheet, child: widget.sheet!));
            if (widget.onSheetPrint != null && widget.onSheetSave != null) {
              layers.add(_actionRow(layout.sheet, size,
                  printKey: CardTable.sheetPrintKey,
                  saveKey: CardTable.sheetSaveKey,
                  onPrint: widget.onSheetPrint!,
                  onSave: widget.onSheetSave!));
            }
          }
          if (widget.header != null) {
            layers.add(
                Positioned(top: top, left: 0, right: 0, child: widget.header!));
          }
          if (!widget.shopClosed) layers.addAll(_stackLayers(layout));

          // The fan, then the price tags, then the cards in flight.
          Widget? pickedCard;
          final tags = <Widget>[];
          for (final id in _fan) {
            final card = _def(id);
            final i = _cards.indexWhere((c) => c.id == id);
            final isPicked = _isPicked(id);
            final startMs = i * _stagger;
            final raw =
                ((_intro.value * total - startMs) / _flight).clamp(0.0, 1.0);
            final fly = Curves.easeOutCubic.transform(raw);
            final flip = Curves.easeInOut.transform(raw);
            final k = _k(id);
            final home = _fanCentre(k, layout);
            var centre = Offset.lerp(deck, home, fly)!;
            var angle = _fanAngle(k) * fly;
            var cardW = w, cardH = h;
            var flipValue = flip; // 0 = back, 1 = face
            if (isPicked) {
              final big = _bigRect(size);
              final t = Curves.easeOutCubic.transform(_pick.value);
              centre = Offset.lerp(centre, big.center, t)!;
              angle = angle * (1 - t);
              cardW = w + (big.width - w) * t;
              cardH = h + (big.height - h) * t;
              flipValue = _turn.value;
            }
            final cardWidget = Positioned(
              key: CardTable.cardKey(id),
              left: centre.dx - cardW / 2,
              top: centre.dy - cardH / 2,
              width: cardW,
              height: cardH,
              child: Opacity(
                opacity: raw == 0 ? 0 : (_dimmed(id) ? 0.4 : 1),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _tapCard(card),
                  child: Transform.rotate(
                    angle: angle,
                    child: _cardView(card, flipValue),
                  ),
                ),
              ),
            );
            if (isPicked) {
              pickedCard = cardWidget;
            } else {
              layers.add(cardWidget);
              if (raw >= 1) {
                // The tag hangs under the card's bottom edge.
                final bottom = centre.translate(
                    -math.sin(angle) * h / 2, math.cos(angle) * h / 2);
                if (widget.shopClosed) {
                  if (widget.owned.contains(id)) {
                    tags.add(_tag(card, bottom, w, true,
                        text: widget.config.text('owned')));
                  }
                } else {
                  tags.add(_tag(card, bottom, w, stars >= card.price));
                }
              }
            }
          }
          layers.addAll(tags);

          for (final entry in _flights.entries) {
            layers.add(_flightCard(entry.key, entry.value, layout));
          }

          if (_picked != null && _pick.value > 0) {
            layers.add(Positioned.fill(
              child: GestureDetector(
                key: const ValueKey('academy_card_dim'),
                behavior: HitTestBehavior.opaque,
                onTap: _putBack,
                child: ColoredBox(
                    color: Colors.black.withOpacity(0.55 * _pick.value)),
              ),
            ));
          }
          if (pickedCard != null) layers.add(pickedCard);
          if (_picked != null && _pick.value > 0.2 && _fan.contains(_picked)) {
            layers.add(_pickedActions(size, _def(_picked!)));
          }
          if (_viewing) layers.addAll(_viewer(size, top));
          return Stack(fit: StackFit.expand, children: layers);
        },
      );
    });
  }

  Widget _cardView(AcademyCardDef card, double flipValue) => _FlipCard(
        value: flipValue,
        back: _CardBack(image: widget.config.cardBack),
        face: _CardFace(image: card.image),
      );

  /// The small tag with the price under a card; dimmed when the stars do not
  /// reach it.
  Widget _tag(AcademyCardDef card, Offset bottom, double cardW, bool can,
      {String? text}) {
    final tagW = cardW * 0.52;
    final tagH = cardW * 0.2;
    return Positioned(
      key: CardTable.tagKey(card.id),
      left: bottom.dx - tagW / 2,
      top: bottom.dy + cardW * 0.04,
      width: tagW,
      height: tagH,
      child: IgnorePointer(
        child: Opacity(
          opacity: can ? 1 : 0.4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF3A2D1A), Color(0xFF16100A)],
              ),
              borderRadius: BorderRadius.circular(tagH * 0.4),
              border: Border.all(
                  color: HexColors.goldenGlow.withOpacity(0.7),
                  width: math.max(0.5, tagH * 0.04)),
            ),
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: tagW * 0.06),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text ?? widget.config.text('price_tag', n: card.price),
                    maxLines: 1,
                    style: TextStyle(
                        color: HexColors.goldenGlow,
                        fontSize: tagH * 0.62,
                        fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── The stack ────────────────────────────────────────────────────────────

  /// "Print" and "Save" under a keepsake's label. The width and the type are
  /// fractions of the slot; the row is kept inside the screen.
  Widget _actionRow(Rect slot, Size size,
      {required Key printKey,
      required Key saveKey,
      required VoidCallback onPrint,
      required VoidCallback onSave}) {
    final font = math.max(11.0, math.min(slot.width * 0.17, 16.0));
    final w = math.min(
        size.width - 8, math.max(PrintSaveRow.minWidth + 32, slot.width * 1.7));
    final left = (slot.center.dx - w / 2).clamp(4.0, size.width - w - 4);
    // Under the label, which may wrap to two lines in another language.
    final top = slot.bottom + slot.height * 0.04 + slot.width * 0.5;
    return Positioned(
      left: left,
      top: top,
      child: PrintSaveRow(
        width: w,
        fontSize: font,
        printLabel: widget.config.text('print_short'),
        saveLabel: widget.config.text('save'),
        printKey: printKey,
        saveKey: saveKey,
        onPrint: onPrint,
        onSave: onSave,
      ),
    );
  }

  List<Widget> _stackLayers(DeskLayout l) {
    final out = <Widget>[];
    final r = l.stack;
    final landed = [
      for (final id in _stackOrder)
        if (!_flights.containsKey(id)) id
    ];
    // The slot is always there, so the player sees where the cards go.
    out.add(Positioned.fromRect(
      rect: r,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(r.width * 0.08),
            border: Border.all(
                color: HexColors.silverBright.withOpacity(0.35),
                width: math.max(1, r.width * 0.015)),
            color: Colors.black.withOpacity(0.25),
          ),
        ),
      ),
    ));
    for (final id in landed) {
      final c = _stackCentre(l, _stackOrder.indexOf(id));
      out.add(Positioned.fromRect(
        key: CardTable.stackedKey(id),
        rect: Rect.fromCenter(center: c, width: r.width, height: r.height),
        child: IgnorePointer(child: _CardFace(image: _def(id).image)),
      ));
    }
    out.add(Positioned(
      left: r.left - r.width * 0.3,
      width: r.width * 1.6,
      top: r.bottom + r.height * 0.04,
      child: IgnorePointer(
        child: Text(widget.config.text('my_cards'),
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(
                color: HexColors.silverBright,
                fontSize: r.width * 0.19,
                fontWeight: FontWeight.w700,
                shadows: const [Shadow(color: Colors.black, blurRadius: 6)])),
      ),
    ));
    if (landed.isNotEmpty && widget.onSave != null) {
      out.add(_actionRow(r, _size,
          printKey: CardTable.stackPrintKey,
          saveKey: CardTable.stackSaveKey,
          onPrint: widget.onPrint,
          onSave: widget.onSave!));
    }
    out.add(Positioned.fromRect(
      key: CardTable.stackKey,
      rect: r.inflate(r.width * 0.12),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: landed.isEmpty
            ? null
            : () => setState(() {
                  _viewing = true;
                  _viewIndex = landed.length - 1;
                  _viewFace = true;
                }),
      ),
    ));
    return out;
  }

  Widget _flightCard(String id, _Flight f, DeskLayout l) {
    final t = Curves.easeInOutCubic.transform(f.controller.value);
    final to = _stackCentre(l, _stackOrder.indexOf(id));
    // A soft arc: the card rises a little on its way.
    final ctrl = Offset.lerp(f.from, to, 0.5)!.translate(0, -l.cardH * 0.35);
    final p = Offset(
      math.pow(1 - t, 2) * f.from.dx +
          2 * (1 - t) * t * ctrl.dx +
          t * t * to.dx,
      math.pow(1 - t, 2) * f.from.dy +
          2 * (1 - t) * t * ctrl.dy +
          t * t * to.dy,
    );
    final size = Size.lerp(f.fromSize, l.stack.size, t)!;
    return Positioned(
      key: CardTable.cardKey(id),
      left: p.dx - size.width / 2,
      top: p.dy - size.height / 2,
      width: size.width,
      height: size.height,
      child: IgnorePointer(
        child: Transform.rotate(
            angle: f.fromAngle * (1 - t),
            child: _CardFace(image: _def(id).image)),
      ),
    );
  }

  // ── Take button (and the Crossroads line) ────────────────────────────────

  /// The text under a large card, its width and size from the screen.
  Widget _line(Size size, String text, {Key? key}) {
    final panelW = math.min(size.width * 0.86, size.height * 0.8);
    return SizedBox(
      width: panelW,
      child: Text(text,
          key: key,
          textAlign: TextAlign.center,
          style: TextStyle(
              color: HexColors.silverBright,
              fontSize: panelW * 0.04,
              height: 1.3,
              shadows: const [Shadow(color: Colors.black, blurRadius: 6)])),
    );
  }

  /// The room under a large card down to the screen's edge; what is put
  /// there shrinks to fit, so the line and the button are never cut.
  Widget _underCard(Size size, Rect big, {required Widget child}) {
    final top = big.bottom + size.height * 0.015;
    return Positioned(
      left: 0,
      right: 0,
      top: top,
      height: math.max(0.0, size.height - top - size.height * 0.02),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topCenter,
        child: child,
      ),
    );
  }

  Widget _pickedActions(Size size, AcademyCardDef card) {
    final big = _bigRect(size);
    final can = canTakeCard(card, widget.taken, widget.stars,
        shopClosed: widget.shopClosed);
    final fontSize = math.min(size.width * 0.05, size.height * 0.032) * 1.0;
    final font = math.max(fontSize, 14.0);
    return _underCard(
      size,
      big,
      child: Opacity(
        opacity: _pick.value,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (card.id == 'crossroads')
              Padding(
                padding: EdgeInsets.only(bottom: size.height * 0.012),
                child: _line(size, widget.config.text('crossroads_line'),
                    key: CardTable.crossroadsLineKey),
              ),
            if (widget.shopClosed)
              if (widget.owned.contains(card.id))
                Text(widget.config.text('owned'),
                    style: TextStyle(
                        color: HexColors.goldenGlow,
                        fontSize: font,
                        fontWeight: FontWeight.w800,
                        shadows: const [
                          Shadow(color: Colors.black, blurRadius: 6)
                        ]))
              else
                const SizedBox.shrink()
            else
              Material(
                color: Colors.transparent,
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 44),
                  child: ElevatedButton(
                    key: CardTable.takeKey,
                    onPressed: (can && _pick.isCompleted)
                        ? () => widget.onTake(card)
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: HexColors.goldenGlow,
                      foregroundColor: HexColors.ink,
                      disabledBackgroundColor: HexColors.silverDark,
                      disabledForegroundColor: HexColors.silverBright,
                      padding: EdgeInsets.symmetric(
                          horizontal: font * 1.6, vertical: font * 0.7),
                    ),
                    child: Text(widget.config.text('take', n: card.price),
                        style: TextStyle(
                            fontSize: font, fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── The viewer of the taken cards ────────────────────────────────────────

  List<Widget> _viewer(Size size, double top) {
    final landed = [
      for (final id in _stackOrder)
        if (!_flights.containsKey(id)) id
    ];
    if (landed.isEmpty) return const [];
    final index = _viewIndex.clamp(0, landed.length - 1);
    final card = _def(landed[index]);
    final big = _bigRect(size);
    final font =
        math.max(math.min(size.width * 0.05, size.height * 0.032), 14.0);
    void close() => setState(() => _viewing = false);
    Widget arrow(int dir, IconData icon) => Positioned(
          left: dir < 0 ? size.width * 0.02 : null,
          right: dir > 0 ? size.width * 0.02 : null,
          top: big.center.dy - 24,
          width: 48,
          height: 48,
          child: IconButton(
            onPressed: () => setState(() {
              _viewIndex = (index + dir + landed.length) % landed.length;
              _viewFace = true;
            }),
            icon: Icon(icon, size: 36, color: HexColors.goldenGlow),
          ),
        );
    return [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: close,
          child: ColoredBox(color: Colors.black.withOpacity(0.7)),
        ),
      ),
      Positioned.fromRect(
        key: CardTable.viewerKey,
        rect: big,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _viewFace = !_viewFace),
          child: _viewFace
              ? _CardFace(image: card.image)
              : _CardBack(image: widget.config.cardBack),
        ),
      ),
      if (landed.length > 1) ...[
        arrow(-1, Icons.chevron_left_rounded),
        arrow(1, Icons.chevron_right_rounded),
      ],
      _underCard(
        size,
        big,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (card.id == 'crossroads' && _viewFace)
              Padding(
                padding: EdgeInsets.only(bottom: size.height * 0.012),
                child: _line(size, widget.config.text('crossroads_line')),
              ),
            Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                child: ElevatedButton(
                  key: CardTable.printKey,
                  onPressed: widget.onPrint,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: HexColors.goldenGlow,
                    foregroundColor: HexColors.ink,
                    padding: EdgeInsets.symmetric(
                        horizontal: font * 1.6, vertical: font * 0.7),
                  ),
                  child: Text(widget.config.text('print'),
                      style: TextStyle(
                          fontSize: font, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ],
        ),
      ),
      Positioned(
        top: top,
        right: 4,
        width: 48,
        height: 48,
        child: IconButton(
          key: CardTable.viewerCloseKey,
          onPressed: close,
          icon: const Icon(Icons.close_rounded,
              size: 30, color: HexColors.silverBright),
        ),
      ),
    ];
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

class _CardBack extends StatelessWidget {
  const _CardBack({required this.image});

  final String image;

  @override
  Widget build(BuildContext context) => _shadowed(Image.asset(image,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) =>
          const ColoredBox(color: Color(0xFF2D1B4E))));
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
