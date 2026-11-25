import 'package:flutter/material.dart' hide Text;

import '../data/story_data.dart';
import '../game/artifacts_state.dart';
import '../game/storeroom_state.dart';
import '../theme.dart';
import 'panel_scale.dart';
import 'storeroom_window.dart';
import 'spell_line_text.dart';
import 'tr_text.dart';

/// The Artifacts page of the book: small cards for the containers the player
/// carries (picture + label) and for big single artifacts. Tapping a container
/// opens its contents; an item with an action (the Crossroads Spell) opens its
/// text.
///
/// While the Academy asks the player to gather things ([ArtifactsState.gatherMode])
/// the gather line is shown and the satchel card carries an invitation to pack
/// it, then a green check once everything needed is in; tapping it opens the Academy storeroom, where the player
/// packs the satchel.
class ArtifactsPage extends StatefulWidget {
  const ArtifactsPage({super.key});

  @override
  State<ArtifactsPage> createState() => _ArtifactsPageState();
}

class _ArtifactsPageState extends State<ArtifactsPage> {
  static const String _spellAction = 'spell_text';
  static const String _scroll2Action = 'scroll_2_text';

  String? _containerId; // an open container, or null for the card list
  /// The scroll being read on the page ('crossroads_spell', 'scroll_2'),
  /// or null.
  String? _openScroll;

  /// The page's scale (set in build); the sizes below are written for the
  /// right page of the book on a 390 px phone.
  PanelScale _s = const PanelScale(kBookPageReference,
      reference: kBookPageReference);

  @override
  void initState() {
    super.initState();
    ArtifactsState.instance.addListener(_changed);
    StoreroomState.instance.addListener(_changed);
    StoreroomState.instance.load();
  }

  @override
  void dispose() {
    ArtifactsState.instance.removeListener(_changed);
    StoreroomState.instance.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => PanelScaleBuilder(
        reference: kBookPageReference,
        builder: (context, s) {
          _s = s;
          return _page();
        },
      );

  Widget _page() {
    final satchel = ArtifactsState.instance;
    if (!satchel.loaded) return const SizedBox.shrink();

    if (_openScroll != null) return _spellText(_openScroll!);
    final open =
        _containerId == null ? null : satchel.containerById(_containerId!);
    if (open != null) return _containerView(open, satchel);

    final storeroom = StoreroomState.instance;
    return ClipRect(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (satchel.gatherMode)
              Padding(
                padding: EdgeInsets.only(bottom: _s.px(8)),
                child: Text(
                  satchel.gatherLine,
                  style: HexColors.inkText(
                    fontSize: _s.px(18),
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
            Wrap(
              spacing: _s.px(10),
              runSpacing: _s.px(10),
              children: [
                for (final c in satchel.containers)
                  _card(
                    label: c.label,
                    image: c.image,
                    imageSize: _s.px(80),
                    width: _s.px(124),
                    // No red cross: only the green check once it is packed.
                    badge: satchel.gatherMode &&
                            storeroom.loaded &&
                            storeroom.isCorrect
                        ? SatchelBadge(ok: true, size: _s.px(26))
                        : null,
                    note: satchel.gatherMode &&
                            storeroom.loaded &&
                            !storeroom.isCorrect
                        ? storeroom.hint
                        : null,
                    onTap: satchel.gatherMode
                        ? () => showStoreroom(context)
                        : () => setState(() => _containerId = c.id),
                  ),
                for (final b in satchel.bigArtifacts)
                  if (b.collected)
                    _card(
                      label: b.label,
                      image: b.image,
                      imageSize: _s.px(120),
                      width: _s.px(164),
                      onTap: b.action == _spellAction
                          ? () =>
                              setState(() => _openScroll = 'crossroads_spell')
                          : null,
                    ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Inside a container ──────────────────────────────────────────────────

  Widget _containerView(ArtifactContainer container, ArtifactsState satchel) {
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
                  onPressed: () => setState(() => _containerId = null),
                ),
              ),
              Expanded(
                child: Text(
                  container.label,
                  style: HexColors.inkText(
                      fontSize: _s.px(22), fontWeight: FontWeight.w800),
                ),
              ),
            ]),
            SizedBox(height: _s.px(6)),
            Wrap(
              spacing: _s.px(10),
              runSpacing: _s.px(10),
              children: [
                for (final item in container.carried)
                  _card(
                    label: item.label,
                    image: item.image,
                    imageSize: _s.px(64),
                    width: _s.px(104),
                    check: satchel.gatherMode,
                    onTap: item.action == _spellAction ||
                            item.action == _scroll2Action
                        ? () => setState(() => _openScroll = item.id)
                        : null,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Cards ───────────────────────────────────────────────────────────────

  Widget _card({
    required String label,
    required String image,
    required double imageSize,
    required double width,
    VoidCallback? onTap,
    bool check = false,
    Widget? badge,
    String? note,
  }) {
    return SizedBox(
      width: width,
      child: Material(
        color: HexColors.parchmentDark.withOpacity(0.08),
        borderRadius: BorderRadius.circular(_s.px(10)),
        child: InkWell(
          borderRadius: BorderRadius.circular(_s.px(10)),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: EdgeInsets.all(_s.px(6)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      SizedBox(
                        width: imageSize,
                        height: imageSize,
                        child: Image.asset(
                          image,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                      if (check)
                        Positioned(
                          right: -_s.px(6),
                          top: -_s.px(6),
                          child: _CheckMark(size: _s.px(22)),
                        ),
                      if (badge != null)
                        Positioned(
                            right: -_s.px(8), top: -_s.px(8), child: badge),
                    ],
                  ),
                  SizedBox(height: _s.px(4)),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: HexColors.inkText(
                        fontSize: _s.px(15), fontWeight: FontWeight.w700),
                  ),
                  if (note != null) ...[
                    SizedBox(height: _s.px(4)),
                    Text(
                      note,
                      textAlign: TextAlign.center,
                      style: HexColors.inkText(
                          fontSize: _s.px(14),
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF6B4A2B)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── The spell text ──────────────────────────────────────────────────────

  Widget _spellText(String itemId) {
    final story = StoryData.instance;
    final text =
        story.scrollText(itemId) ?? (story.spellHeading, story.spellLines);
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
                  onPressed: () => setState(() => _openScroll = null),
                ),
              ),
              Expanded(
                child: Text(
                  text.$1,
                  style: HexColors.inkText(
                      fontSize: _s.px(22), fontWeight: FontWeight.w800),
                ),
              ),
            ]),
            SizedBox(height: _s.px(6)),
            // The spell stays in English; a small grey translation shows under
            // each line in other languages.
            for (final line in text.$2)
              Padding(
                padding: EdgeInsets.only(bottom: _s.px(6)),
                child: SpellLineText(
                  english: line,
                  textAlign: TextAlign.left,
                  hintColor: const Color(0xFF6E6252),
                  style: HexColors.inkText(
                    fontSize: _s.px(19),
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

class _CheckMark extends StatelessWidget {
  const _CheckMark({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFF2E7D32),
        ),
        child: Icon(Icons.check, size: size * 0.72, color: Colors.white),
      );
}
