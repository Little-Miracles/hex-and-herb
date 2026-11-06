import 'package:flutter/material.dart' hide Text;

import '../data/dialogue_service.dart';
import '../data/scene_data.dart';
import '../main.dart';
import '../widgets/book_button.dart';
import '../widgets/cover_frames.dart';
import '../widgets/crossroads_props.dart';
import '../widgets/top_bar.dart';

/// The interactive crossroads path-selection screen.
///
/// The backdrop is the last frame of the card players (Dragon and Forest
/// Keeper at the stump), covering the whole screen. Positions come from
/// `assets/data/scenes/crossroads.json`. Three path affordances:
/// - Left   → Wizard's Workshop  ([Routes.wizard])
/// - Right  → Baba Yaga's Hut   ([Routes.yaga])
/// - Centre → the far glowing pumpkin, the wrong path: back to the title
///            (stack cleared so Back doesn't bring the player here).
///
/// When [zoomOut] is true (coming from the intro) the camera starts close on
/// the tablecloth and pulls back to the whole crossroads.
class CrossroadsScreen extends StatefulWidget {
  const CrossroadsScreen({super.key, this.zoomOut = false});

  final bool zoomOut;

  @override
  State<CrossroadsScreen> createState() => _CrossroadsScreenState();
}

class _CrossroadsScreenState extends State<CrossroadsScreen>
    with TickerProviderStateMixin {
  static const String _cloth = 'assets/images/crossroads/tablecloth_37.webp';

  late final AnimationController _zoom;
  late final AnimationController _pulse;
  SceneDef? _scene;

  @override
  void initState() {
    super.initState();
    _zoom = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
      value: widget.zoomOut ? 0.0 : 1.0,
    );
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    SceneDef.load('assets/data/scenes/crossroads.json').then((def) {
      if (!mounted) return;
      setState(() => _scene = def);
      _start(def);
    });
  }

  Future<void> _start(SceneDef def) async {
    await precacheImage(AssetImage(def.backdrop), context).catchError((_) {});
    if (!mounted) return;
    if (widget.zoomOut) _zoom.forward();
  }

  @override
  void dispose() {
    _zoom.dispose();
    _pulse.dispose();
    super.dispose();
  }

  void _openPath(String? id) {
    switch (id) {
      case 'path_wizard':
        Navigator.pushNamed(context, Routes.wizard);
      case 'path_yaga':
        Navigator.pushNamed(context, Routes.yaga);
      case 'path_wrong':
        Navigator.pushNamedAndRemoveUntil(context, Routes.title, (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scene;
    return Scaffold(
      backgroundColor: Colors.black,
      body: scene == null
          ? const SizedBox.expand()
          : LayoutBuilder(builder: (context, c) {
              final size = Size(c.maxWidth, c.maxHeight);
              final mapper = CoverMapper(size);
              final layout = sceneLayoutFor(size.width / size.height);
              return Stack(
                fit: StackFit.expand,
                children: [
                  _camera(scene),
                  AnimatedBuilder(
                    animation: _zoom,
                    builder: (_, child) => Opacity(
                      opacity: ((_zoom.value - 0.75) / 0.25).clamp(0.0, 1.0),
                      child: IgnorePointer(
                        ignoring: _zoom.value < 1.0,
                        child: child,
                      ),
                    ),
                    child: Stack(
                      children: [
                        for (final item in scene.itemsFor(layout))
                          _prop(item, mapper),
                      ],
                    ),
                  ),
                  // Shared top bar: globe + sound (left), book (right).
                  const TopBar(bookButton: BookButton()),
                ],
              );
            }),
    );
  }

  /// Backdrop + (while arriving) the tablecloth close-up it pulls back from.
  Widget _camera(SceneDef scene) {
    return AnimatedBuilder(
      animation: _zoom,
      builder: (_, __) {
        final t = Curves.easeInOut.transform(_zoom.value);
        final scale = 1.0 + 0.9 * (1 - t);
        final clothOpacity = (1 - t / 0.6).clamp(0.0, 1.0);
        return Stack(fit: StackFit.expand, children: [
          Transform.scale(
            scale: scale,
            alignment: const Alignment(0.0, 0.15),
            child: CoverImage(path: scene.backdrop),
          ),
          if (clothOpacity > 0)
            Opacity(
              opacity: clothOpacity,
              child: Transform.scale(
                scale: 1.0 - 0.25 * t,
                child: const CoverImage(path: _cloth),
              ),
            ),
        ]);
      },
    );
  }

  Widget _prop(SceneItem item, CoverMapper mapper) {
    final p = mapper.toScreen(item.x, item.y);
    final h = item.size * mapper.side;
    switch (item.draw) {
      case 'signpost':
        final w = (h < 70 ? 70.0 : h) * 1.6;
        final hh = h < 70 ? 70.0 : h;
        return Positioned(
          left: p.dx - w / 2,
          top: p.dy - hh,
          child: Signpost(
            label: DialogueService.instance.get(item.label ?? ''),
            pointsLeft: item.id == 'sign_wizard',
            height: h,
            onTap: () => _openPath(item.onTap),
          ),
        );
      case 'pumpkin':
        final s = h < 44 ? 44.0 : h;
        return Positioned(
          left: p.dx - s / 2,
          top: p.dy - s * 0.8,
          child: GlowingPumpkin(
            glow: _pulse,
            size: h,
            onTap: () => _openPath(item.onTap),
          ),
        );
    }
    return const SizedBox.shrink();
  }
}
