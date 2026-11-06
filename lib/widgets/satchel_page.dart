import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../data/story_data.dart';
import '../game/satchel_state.dart';
import '../theme.dart';
import 'sparkle_burst.dart';
import 'spell_line_text.dart';
import 'tr_text.dart';

/// The Satchel page of the book: the satchel picture and a grid of item cards
/// (picture + label) for everything the player carries. Tapping "The Crossroads
/// Spell" opens its five lines on the page.
///
/// While the Academy asks the player to gather things ([SatchelState.gatherMode])
/// the gather line is shown and the missing items lie next to the satchel,
/// gently glowing; tapping one makes it fly into the satchel in a short arc
/// with a small sparkle, and it gets a check mark.
class SatchelPage extends StatefulWidget {
  const SatchelPage({super.key});

  @override
  State<SatchelPage> createState() => _SatchelPageState();
}

class _SatchelPageState extends State<SatchelPage>
    with TickerProviderStateMixin {
  static const String _spellId = 'crossroads_spell';

  late final AnimationController _fly; // flight 0..0.58, sparkle after
  late final AnimationController _glow;
  String? _flyingId;
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  bool _collected = false;
  String? _openId;

  @override
  void initState() {
    super.initState();
    _fly = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..addListener(_onFlyTick);
    _glow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    SatchelState.instance.addListener(_changed);
  }

  @override
  void dispose() {
    SatchelState.instance.removeListener(_changed);
    _fly.dispose();
    _glow.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _onFlyTick() {
    if (_fly.value >= 0.58 && !_collected && _flyingId != null) {
      _collected = true;
      SatchelState.instance.collect(_flyingId!);
    }
  }

  Future<void> _startFly(SatchelItem item, Offset from, Offset to) async {
    if (_flyingId != null) return;
    setState(() {
      _flyingId = item.id;
      _from = from;
      _to = to;
      _collected = false;
    });
    await _fly.forward(from: 0);
    if (!mounted) return;
    setState(() => _flyingId = null);
  }

  @override
  Widget build(BuildContext context) {
    final satchel = SatchelState.instance;
    if (!satchel.loaded) return const SizedBox.shrink();

    if (_openId == _spellId) return _spellText();

    return ClipRect(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (satchel.gatherMode)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  satchel.gatherLine,
                  style: HexColors.inkText(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
            _stage(satchel),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final item in satchel.carried) _card(item, satchel),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Stage: the satchel and the things lying next to it ──────────────────

  Widget _stage(SatchelState satchel) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final s = math.min(150.0, w * 0.42);
      const itemSize = 72.0;
      final satchelRect = Rect.fromLTWH(4, 0, s, s);
      // Each gatherable item keeps its own slot, so none jumps when another
      // one is collected.
      final slots = satchel.items.where((i) => i.gather).toList();
      Rect looseRect(int n) => Rect.fromLTWH(
            math.max(s + 16, w - (itemSize + 10) * (n + 1) + 4 + n * 0),
            10.0 + n * 34,
            itemSize,
            itemSize,
          );
      final flying = _flyingId == null
          ? null
          : satchel.items.firstWhere((i) => i.id == _flyingId);

      return SizedBox(
        height: s + 6,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: satchelRect,
              child: Image.asset(
                satchel.satchelImage,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            if (satchel.gatherMode)
              for (var n = 0; n < slots.length; n++)
                if (!slots[n].collected && slots[n].id != _flyingId)
                  Positioned.fromRect(
                    rect: looseRect(n),
                    child: _LooseItem(
                      item: slots[n],
                      glow: _glow,
                      onTap: () => _startFly(
                        slots[n],
                        looseRect(n).center,
                        satchelRect.center,
                      ),
                    ),
                  ),
            if (flying != null)
              AnimatedBuilder(
                animation: _fly,
                builder: (_, __) {
                  final k = Curves.easeInOut.transform(
                      (_fly.value / 0.58).clamp(0.0, 1.0));
                  // Short arc: a quadratic curve lifted above the straight line.
                  final mid = Offset.lerp(_from, _to, 0.5)! - const Offset(0, 50);
                  final p = _quad(_from, mid, _to, k);
                  final size = itemSize * (1 - 0.45 * k);
                  final sparkleT = ((_fly.value - 0.58) / 0.42).clamp(0.0, 1.0);
                  return Stack(clipBehavior: Clip.none, children: [
                    if (_fly.value < 0.58)
                      Positioned(
                        left: p.dx - size / 2,
                        top: p.dy - size / 2,
                        width: size,
                        height: size,
                        child: Image.asset(flying.image, fit: BoxFit.contain),
                      ),
                    if (sparkleT > 0)
                      Positioned(
                        left: satchelRect.center.dx - 40,
                        top: satchelRect.center.dy - 40,
                        child: SparkleBurst(t: sparkleT, radius: 40),
                      ),
                  ]);
                },
              ),
          ],
        ),
      );
    });
  }

  static Offset _quad(Offset a, Offset b, Offset c, double t) {
    final u = 1 - t;
    return a * (u * u) + b * (2 * u * t) + c * (t * t);
  }

  // ── Item cards ──────────────────────────────────────────────────────────

  Widget _card(SatchelItem item, SatchelState satchel) {
    final tappable = item.id == _spellId;
    return SizedBox(
      width: 104,
      child: Material(
        color: HexColors.parchmentDark.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: tappable ? () => setState(() => _openId = item.id) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      SizedBox(
                        width: 64,
                        height: 64,
                        child: Image.asset(
                          item.image,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                      if (satchel.gatherMode)
                        const Positioned(
                          right: -6,
                          top: -6,
                          child: _CheckMark(),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.label,
                    textAlign: TextAlign.center,
                    style: HexColors.inkText(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── The spell text ──────────────────────────────────────────────────────

  Widget _spellText() {
    final story = StoryData.instance;
    return ClipRect(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              SizedBox(
                width: 44,
                height: 44,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.arrow_back, color: HexColors.ink),
                  onPressed: () => setState(() => _openId = null),
                ),
              ),
              Expanded(
                child: Text(
                  story.spellHeading,
                  style: HexColors.inkText(fontSize: 22, fontWeight: FontWeight.w800),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            // The spell stays in English; a small grey translation shows under
            // each line in other languages.
            for (final line in story.spellLines)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SpellLineText(
                  english: line,
                  textAlign: TextAlign.left,
                  hintColor: const Color(0xFF6E6252),
                  style: HexColors.inkText(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A thing lying next to the satchel, gently glowing; at least 72 px.
class _LooseItem extends StatelessWidget {
  const _LooseItem({required this.item, required this.glow, required this.onTap});

  final SatchelItem item;
  final Animation<double> glow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedBuilder(
          animation: glow,
          builder: (_, child) => DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: HexColors.goldenGlow.withOpacity(0.25 + 0.4 * glow.value),
                  blurRadius: 14 + 12 * glow.value,
                  spreadRadius: 2 + 3 * glow.value,
                ),
              ],
            ),
            child: child,
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Image.asset(
              item.image,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckMark extends StatelessWidget {
  const _CheckMark();

  @override
  Widget build(BuildContext context) => Container(
        width: 22,
        height: 22,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFF2E7D32),
        ),
        child: const Icon(Icons.check, size: 16, color: Colors.white),
      );
}
