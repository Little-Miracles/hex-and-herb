import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../game/pause_controller.dart';
import '../data/story_data.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/journal_state.dart';
import '../game/storeroom_state.dart';
import '../theme.dart';
import 'panel_scale.dart';
import 'scroll_text.dart';
import 'sparkle_burst.dart';
import 'top_bar.dart';
import 'tr_text.dart';

const String kSatchelImage = 'assets/images/items/satchel.webp';
const String _kGiggle = 'assets/audio/laugh_skeleton_giggle.mp3';

/// Opens "The Academy storeroom" above the book.
Future<void> showStoreroom(BuildContext context) async {
  await StoreroomState.instance.load();
  if (!context.mounted) return;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Storeroom',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 200),
    // Below the top bar, so the score and the book never cover the close
    // control (14 Nov).
    pageBuilder: (context, __, ___) => Padding(
      padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + TopBar.barHeight + 4),
      child: const Center(child: StoreroomWindow()),
    ),
  );
}

/// The green check / red cross of the satchel.
class SatchelBadge extends StatelessWidget {
  const SatchelBadge({super.key, required this.ok, this.size = 26});

  final bool ok;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: ok ? 'Correct' : 'Wrong',
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ok ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
            border: Border.all(color: Colors.white, width: 1.5),
          ),
          child: Icon(ok ? Icons.check : Icons.close,
              size: size * 0.7, color: Colors.white),
        ),
      );
}

/// The packing window: items lie in fixed slots; tapping one makes it jump
/// into the satchel (arc + sparkle). A needed item earns points, a useless
/// one costs points, and its note says why under the satchel. Tapping an
/// item inside takes it back out; the points are not given back.
///
/// One tap is one action: tapping an item moves it, and a second tap on the
/// same item within 400 ms is ignored (see [StoreroomState.tap]). The whole
/// card (picture and label) is the tap target. [nowMs] replaces the clock in
/// tests.
class StoreroomWindow extends StatefulWidget {
  const StoreroomWindow({super.key, this.nowMs});

  final int Function()? nowMs;

  @override
  State<StoreroomWindow> createState() => _StoreroomWindowState();
}

class _StoreroomWindowState extends State<StoreroomWindow>
    with SingleTickerProviderStateMixin {
  // Sizes are written for the panel on a 390 px phone (374 wide) and follow
  // the real panel width (set in build). They do not grow past that: the
  // wide two-column layout was designed with these sizes and would need
  // scrolling on a laptop if they grew.
  PanelScale _s = const PanelScale(374, reference: 374, maxScale: 1);
  double get _slotW => _s.px(96);
  double get _slotH => _s.px(124);
  double get _thumb => _s.px(52);

  final StoreroomState _state = StoreroomState.instance;
  final GlobalKey _areaKey = GlobalKey();
  final GlobalKey _satchelKey = GlobalKey();
  final Map<String, GlobalKey> _slotKeys = {};
  final Map<String, GlobalKey> _thumbKeys = {};

  late final AnimationController _fly;
  String? _flyingId;
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  bool _goingIn = true;

  /// The "ready to go?" question: shown once the satchel is packed (after
  /// the flight), and after "Not yet" again 5 s after the next tap if it is
  /// still packed.
  bool _askShown = false;
  bool _askedOnce = false;
  Timer? _askTimer;

  final Stopwatch _clock = Stopwatch()..start();
  int _now() => widget.nowMs?.call() ?? _clock.elapsedMilliseconds;

  GlobalKey _slotKey(String id) => _slotKeys.putIfAbsent(id, GlobalKey.new);
  GlobalKey _thumbKey(String id) => _thumbKeys.putIfAbsent(id, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    _fly = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _state.addListener(_changed);
  }

  @override
  void dispose() {
    _askTimer?.cancel();
    _state.removeListener(_changed);
    _fly.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Centre of the widget behind [key] in the coordinates of the area stack.
  Offset? _centre(GlobalKey key) {
    final area = _areaKey.currentContext?.findRenderObject() as RenderBox?;
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (area == null || box == null || !box.hasSize) return null;
    return area.globalToLocal(box.localToGlobal(box.size.center(Offset.zero)));
  }

  Future<void> _onItemTap(String id) async {
    final now = _now();
    final goingIn = !_state.isInSatchel(id);
    // Another item is still flying: just move this one, without a flight.
    final from = _flyingId != null
        ? null
        : _centre(goingIn ? _slotKey(id) : _thumbKey(id));
    final satchelCentre = _centre(_satchelKey);
    final result = _state.tap(id, now);
    if (result == StoreroomToggle.ignored ||
        result == StoreroomToggle.unknown) {
      return;
    }
    final item = _state.itemById(id)!;
    final needed = _state.isNeeded(id);
    // Every action pays or costs, every time (14 Nov): a needed item +5 in
    // and -5 out (no farming); a useless one -5 each time it goes in, and
    // taking it out gives nothing back. The score may go below 0.
    var points = 0;
    var text = '';
    if (result == StoreroomToggle.added) {
      points = needed ? _state.pointsNeeded : _state.pointsUseless;
      text = needed
          ? 'Packed: ${item.label}'
          : 'Packed something useless: ${item.label}';
    } else if (needed) {
      points = -_state.pointsNeeded;
      text = 'Took out: ${item.label}';
    }
    if (points != 0) {
      JournalState.instance.record(
          'storeroom_${id}_${DateTime.now().microsecondsSinceEpoch}',
          text: text,
          points: points);
    }
    _scheduleAsk();
    if (goingIn && _state.lastAddedWrong) {
      final audio = AudioStateScope.of(context);
      AudioService.instance.play(_kGiggle, audio).ignore();
    }
    if (from == null || satchelCentre == null) return;
    // The state has changed already (the check follows at once); the item is
    // drawn by the flight until it lands.
    setState(() {
      _flyingId = id;
      _from = from;
      _to = satchelCentre;
      _goingIn = goingIn;
    });
    if (!goingIn) {
      // The item leaving the satchel lands on its place in the pool, which
      // exists (invisible) only from this frame on.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final slot = _centre(_slotKey(id));
      if (slot != null) setState(() => _to = slot);
    }
    try {
      await _fly.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (mounted) setState(() => _flyingId = null);
  }

  void _scheduleAsk() {
    _askTimer?.cancel();
    if (!_state.isCorrect || _state.readyQuestion.isEmpty) {
      if (_askShown) setState(() => _askShown = false);
      return;
    }
    _askTimer = PausableTimer(
      _askedOnce
          ? const Duration(seconds: 5)
          : const Duration(milliseconds: 900),
      () {
        if (mounted && _state.isCorrect) {
          setState(() {
            _askShown = true;
            _askedOnce = true;
          });
        }
      },
    );
  }

  /// The question card over the window: two answers, in the game's style.
  Widget _ask() {
    Widget button(String label, VoidCallback onTap, {required bool main}) =>
        Padding(
          padding: EdgeInsets.symmetric(horizontal: _s.px(6)),
          child: Material(
            color: main ? const Color(0xFF2E5A2A) : const Color(0xFFE9D8B4),
            borderRadius: BorderRadius.circular(_s.px(12)),
            child: InkWell(
              borderRadius: BorderRadius.circular(_s.px(12)),
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(
                    horizontal: _s.px(18), vertical: _s.px(10)),
                child: Text(
                  label,
                  style: HexColors.inkText(
                      fontSize: _s.px(18),
                      fontWeight: FontWeight.w800,
                      color: main ? Colors.white : HexColors.ink),
                ),
              ),
            ),
          ),
        );
    return Positioned.fill(
      child: ColoredBox(
        color: const Color(0x66000000),
        child: Center(
          child: Container(
            key: const ValueKey('storeroom_ready_question'),
            constraints: BoxConstraints(maxWidth: _s.px(420)),
            margin: EdgeInsets.all(_s.px(20)),
            padding: EdgeInsets.fromLTRB(
                _s.px(20), _s.px(18), _s.px(20), _s.px(16)),
            decoration: BoxDecoration(
              color: HexColors.parchment,
              borderRadius: BorderRadius.circular(_s.px(16)),
              border: Border.all(color: const Color(0xFFB8862E), width: 2),
              boxShadow: const [
                BoxShadow(color: Color(0x88F2C14E), blurRadius: 18),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _state.readyQuestion,
                  textAlign: TextAlign.center,
                  style: HexColors.inkText(
                      fontSize: _s.px(20), fontWeight: FontWeight.w800),
                ),
                SizedBox(height: _s.px(14)),
                Wrap(
                  alignment: WrapAlignment.center,
                  runSpacing: _s.px(8),
                  children: [
                    button(_state.readyYes, () {
                      setState(() => _askShown = false);
                      _state.goRequest.value++;
                    }, main: true),
                    button(_state.readyNo, () {
                      setState(() => _askShown = false);
                      _state.declineReady();
                    }, main: false),
                  ],
                ),
                if (_state.readyBookHint.isNotEmpty) ...[
                  SizedBox(height: _s.px(12)),
                  Text(
                    _state.readyBookHint,
                    textAlign: TextAlign.center,
                    style: HexColors.inkText(
                        fontSize: _s.px(15),
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF6B4A2B)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final maxW = math.min(760.0, mq.size.width - 16);
    final maxH =
        mq.size.height - mq.padding.vertical - TopBar.barHeight - 4 - 16;
    _s = PanelScale(maxW, reference: 374, maxScale: 1);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxH),
      child: Material(
        color: HexColors.parchment,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_s.px(16)),
          side: const BorderSide(color: Color(0xFF6B4A2B), width: 2),
        ),
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                  _s.px(16), _s.px(12), _s.px(16), _s.px(16)),
              child: Stack(
                key: _areaKey,
                clipBehavior: Clip.none,
                children: [
                  _content(maxW - 2 * _s.px(16)),
                  if (_flyingId != null) _flight(),
                ],
              ),
            ),
            Positioned(
              right: 2,
              top: 2,
              child: SizedBox(
                width: 44,
                height: 44,
                child: IconButton(
                  tooltip: 'Close',
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.close, color: HexColors.ink),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
            if (_askShown) _ask(),
          ],
        ),
      ),
    );
  }

  Widget _content(double innerW) {
    final wide = innerW >= 600;
    final pool = Wrap(
      spacing: _s.px(6),
      runSpacing: _s.px(6),
      alignment: WrapAlignment.center,
      // Only the things still lying here: the rest close up, no holes
      // (14 Nov). An item flying back keeps its new place, invisible.
      children: [
        for (final item in _state.items)
          if (!_state.isInSatchel(item.id) || _flyingId == item.id) _slot(item),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 44),
          child: Text(
            _state.title,
            style: HexColors.inkText(
                fontSize: _s.px(26), fontWeight: FontWeight.w800),
          ),
        ),
        SizedBox(height: _s.px(4)),
        Text(
          _state.line,
          style: HexColors.inkText(
              fontSize: _s.px(18), fontWeight: FontWeight.w700),
        ),
        SizedBox(height: _s.px(10)),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: pool),
              SizedBox(width: _s.px(12)),
              SizedBox(width: _s.px(220), child: _satchel()),
            ],
          )
        else ...[
          _satchel(),
          SizedBox(height: _s.px(10)),
          pool,
        ],
      ],
    );
  }

  /// One fixed slot per item; empty while the item is in the satchel. The
  /// whole card (picture + label) is the tap target.
  Widget _slot(StoreroomItem item) {
    final here = !_state.isInSatchel(item.id) && _flyingId != item.id;
    return SizedBox(
      key: _slotKey(item.id),
      width: _slotW,
      height: _slotH,
      child: here
          ? Semantics(
              button: true,
              label: item.label,
              excludeSemantics: true,
              onTap: () => _onItemTap(item.id),
              child: _card(
                onTap: () => _onItemTap(item.id),
                child: Column(
                  children: [
                    SizedBox(
                      width: _s.px(72),
                      height: _s.px(72),
                      child: _picture(item),
                    ),
                    SizedBox(height: _s.px(2)),
                    Expanded(child: _label(item, 14, 3)),
                  ],
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _picture(StoreroomItem item) => Image.asset(item.image,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const SizedBox.shrink());

  Widget _label(StoreroomItem item, double size, int lines) => Text(
        item.label,
        textAlign: TextAlign.center,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        style: HexColors.inkText(
            fontSize: _s.px(size), fontWeight: FontWeight.w700, height: 1.1),
      );

  /// A tappable card: a faint panel under the item so it reads as one thing.
  Widget _card({required VoidCallback onTap, required Widget child}) => InkWell(
        borderRadius: BorderRadius.circular(_s.px(10)),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.28),
            borderRadius: BorderRadius.circular(_s.px(10)),
            border: Border.all(color: const Color(0x446B4A2B)),
          ),
          child: Padding(padding: EdgeInsets.all(_s.px(3)), child: child),
        ),
      );

  Widget _satchel() {
    final ok = _state.isCorrect;
    final inside = [
      for (final id in _state.inSatchel)
        if (id != _flyingId) _state.itemById(id)!,
    ];
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            SizedBox(
              key: _satchelKey,
              width: _s.px(150),
              height: _s.px(150),
              child: Image.asset(kSatchelImage,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            ),
            // Only the green check once everything needed is in; no red
            // cross on the satchel itself.
            if (ok)
              Positioned(
                  right: _s.px(8),
                  top: 0,
                  child: SatchelBadge(ok: true, size: _s.px(32))),
          ],
        ),
        SizedBox(height: _s.px(6)),
        Wrap(
          spacing: _s.px(6),
          runSpacing: _s.px(6),
          alignment: WrapAlignment.center,
          children: [
            for (final item in inside)
              Semantics(
                button: true,
                label: item.label,
                excludeSemantics: true,
                onTap: () => _onItemTap(item.id),
                child: SizedBox(
                  width: _s.px(100),
                  child: Stack(
                    // Tight card width, so the mark sits on it.
                    fit: StackFit.passthrough,
                    clipBehavior: Clip.none,
                    children: [
                      _card(
                        onTap: () => _onItemTap(item.id),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              key: _thumbKey(item.id),
                              width: _thumb,
                              height: _thumb,
                              child: _picture(item),
                            ),
                            const SizedBox(height: 2),
                            _label(item, 12, 2),
                          ],
                        ),
                      ),
                      // Kitchen-checklist mark: green check = needed,
                      // red cross = not needed. It is a tap target too:
                      // tapping it takes the item out again.
                      Positioned(
                        right: _s.px(2),
                        top: _s.px(2),
                        child: GestureDetector(
                          key: ValueKey('satchel_mark_${item.id}'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _onItemTap(item.id),
                          child: SatchelBadge(
                              ok: _state.isNeeded(item.id), size: _s.px(22)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (_note() case final note?) ...[
          SizedBox(height: _s.px(8)),
          Text(
            note,
            key: const ValueKey('storeroom_note'),
            textAlign: TextAlign.center,
            style: HexColors.inkText(
                fontSize: _s.px(17),
                fontWeight: FontWeight.w700,
                color: _state.lastAddedWrong
                    ? const Color(0xFF8E1B1B)
                    : const Color(0xFF2E5A2A)),
          ),
        ],
        // A packed scroll can be read right here (14 Nov).
        if (_state.lastAddedId case final id?
            when StoryData.instance.scrollText(id) != null &&
                _state.isInSatchel(id)) ...[
          const SizedBox(height: 4),
          TextButton.icon(
            key: const ValueKey('storeroom_read_scroll'),
            onPressed: () => showScrollText(context, id),
            icon: const Icon(Icons.menu_book, color: Color(0xFF2E5A2A)),
            label: Text(
              _state.readLabel,
              style: HexColors.inkText(
                  fontSize: _s.px(17),
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF2E5A2A)),
            ),
          ),
        ],
      ],
    );
  }

  /// Under the satchel: the last packed item's note; else nothing.
  String? _note() {
    final id = _state.lastAddedId;
    if (id == null) return null;
    final note = _state.itemById(id)?.note ?? '';
    return note.isEmpty ? null : note;
  }

  /// The flying copy (arc) and the sparkle where it lands in the satchel.
  Widget _flight() {
    final item = _state.itemById(_flyingId!)!;
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _fly,
          builder: (_, __) {
            final k = Curves.easeInOut.transform(_fly.value);
            final mid = Offset.lerp(_from, _to, 0.5)! - Offset(0, _s.px(60));
            final p = _quad(_from, mid, _to, k);
            // Shrinks on the way in, grows on the way out.
            final size = _s.px(_goingIn ? 72 - 24 * k : 48 + 24 * k);
            final sparkleT =
                _goingIn ? ((_fly.value - 0.7) / 0.3).clamp(0.0, 1.0) : 0.0;
            return Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: p.dx - size / 2,
                top: p.dy - size / 2,
                width: size,
                height: size,
                child: Image.asset(item.image,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
              if (sparkleT > 0 && sparkleT < 1)
                Positioned(
                  left: _to.dx - _s.px(40),
                  top: _to.dy - _s.px(40),
                  child: SparkleBurst(t: sparkleT, radius: _s.px(40)),
                ),
            ]);
          },
        ),
      ),
    );
  }

  static Offset _quad(Offset a, Offset b, Offset c, double t) {
    final u = 1 - t;
    return a * (u * u) + b * (2 * u * t) + c * (t * t);
  }
}
