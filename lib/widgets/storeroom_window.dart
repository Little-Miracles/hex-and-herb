import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/storeroom_state.dart';
import '../theme.dart';
import 'sparkle_burst.dart';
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
    pageBuilder: (_, __, ___) => const Center(child: StoreroomWindow()),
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
/// into the satchel (arc + sparkle); tapping it inside takes it back out.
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
  static const double _slotW = 96;
  static const double _slotH = 124;
  static const double _thumb = 52;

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
    final from = _flyingId != null ? null : _centre(goingIn ? _slotKey(id) : _thumbKey(id));
    final satchelCentre = _centre(_satchelKey);
    // Where an item leaving the satchel lands: its own slot.
    final slot = _centre(_slotKey(id));
    final result = _state.tap(id, now);
    if (result == StoreroomToggle.ignored || result == StoreroomToggle.unknown) {
      return;
    }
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
      _to = goingIn ? satchelCentre : (slot ?? satchelCentre);
      _goingIn = goingIn;
    });
    try {
      await _fly.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (mounted) setState(() => _flyingId = null);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final maxW = math.min(760.0, mq.size.width - 16);
    final maxH = mq.size.height - mq.padding.vertical - 24;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxH),
      child: Material(
        color: HexColors.parchment,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF6B4A2B), width: 2),
        ),
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Stack(
                key: _areaKey,
                clipBehavior: Clip.none,
                children: [
                  _content(maxW - 32),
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
          ],
        ),
      ),
    );
  }

  Widget _content(double innerW) {
    final wide = innerW >= 600;
    final pool = Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [for (final item in _state.items) _slot(item)],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 44),
          child: Text(
            _state.title,
            style: HexColors.inkText(fontSize: 26, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _state.line,
          style: HexColors.inkText(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: pool),
              const SizedBox(width: 12),
              SizedBox(width: 220, child: _satchel()),
            ],
          )
        else ...[
          _satchel(),
          const SizedBox(height: 10),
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
                      width: 72,
                      height: 72,
                      child: _picture(item),
                    ),
                    const SizedBox(height: 2),
                    Expanded(child: _label(item, 14, 3)),
                  ],
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _picture(StoreroomItem item) => Image.asset(item.image,
      fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink());

  Widget _label(StoreroomItem item, double size, int lines) => Text(
        item.label,
        textAlign: TextAlign.center,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        style: HexColors.inkText(
            fontSize: size, fontWeight: FontWeight.w700, height: 1.1),
      );

  /// A tappable card: a faint panel under the item so it reads as one thing.
  Widget _card({required VoidCallback onTap, required Widget child}) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.28),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0x446B4A2B)),
          ),
          child: Padding(padding: const EdgeInsets.all(3), child: child),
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
              width: 150,
              height: 150,
              child: Image.asset(kSatchelImage,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            ),
            Positioned(right: 8, top: 0, child: SatchelBadge(ok: ok, size: 32)),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (final item in inside)
              Semantics(
                button: true,
                label: item.label,
                excludeSemantics: true,
                onTap: () => _onItemTap(item.id),
                child: SizedBox(
                  width: 100,
                  child: Stack(
                    // Tight 100 px for the card, so the mark sits on it.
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
                        right: 2,
                        top: 2,
                        child: GestureDetector(
                          key: ValueKey('satchel_mark_${item.id}'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _onItemTap(item.id),
                          child: SatchelBadge(
                              ok: _state.isNeeded(item.id), size: 22),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (!ok) ...[
          const SizedBox(height: 8),
          Text(
            _state.hint,
            textAlign: TextAlign.center,
            style: HexColors.inkText(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF8E1B1B)),
          ),
        ],
      ],
    );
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
            final mid = Offset.lerp(_from, _to, 0.5)! - const Offset(0, 60);
            final p = _quad(_from, mid, _to, k);
            // Shrinks on the way in, grows on the way out.
            final size = _goingIn ? 72 - 24 * k : 48 + 24 * k;
            final sparkleT = _goingIn ? ((_fly.value - 0.7) / 0.3).clamp(0.0, 1.0) : 0.0;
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
                  left: _to.dx - 40,
                  top: _to.dy - 40,
                  child: SparkleBurst(t: sparkleT, radius: 40),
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
