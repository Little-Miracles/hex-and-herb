import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' show Text;

import '../../game/pause_controller.dart';
import '../../data/yaga_kitchen_config.dart' show TaskNoteCfg;
import '../../game/task_note_place.dart';
import '../../theme.dart';
import '../panel_scale.dart';
import '../top_bar.dart';
import 'translated.dart';

/// A small parchment card with the task of the moment. The player drags it
/// anywhere (it always stays fully on the screen, below the top bar) and folds
/// it to a small tab and back. Taps outside the card go through. Its place
/// and folded state live as long as the widget does (one hut visit). The
/// first time it is open, [windowHint] shows once and fades.
///
/// Put it in a [Stack] that fills the screen.
class TaskNote extends StatefulWidget {
  const TaskNote({
    super.key,
    required this.cfg,
    required this.title,
    required this.body,
    required this.windowHint,
    this.strip,
    this.startFolded = false,
    this.alignRight = false,
  });

  final TaskNoteCfg cfg;
  final String title;
  final String body;
  final String windowHint;

  /// Shown under the text while it is not null (the herb strip).
  final Widget? strip;
  final bool startFolded;

  /// The first place is at the right edge.
  final bool alignRight;

  static const Key cardKey = Key('task_note_card');
  static const Key tabKey = Key('task_note_tab');
  static const Key foldKey = Key('task_note_fold');
  static const Key hintKey = Key('task_note_hint');

  @override
  State<TaskNote> createState() => TaskNoteState();
}

class TaskNoteState extends State<TaskNote> {
  final GlobalKey _boxKey = GlobalKey();

  /// The card or tab (the herbs fly to it).
  GlobalKey get boxKey => _boxKey;
  late bool _folded = widget.startFolded;
  Offset? _pos; // null = the first place
  bool _hintShown = false;
  bool _hintOn = false;
  Timer? _hintTimer;
  Timer? _hintGone;

  bool get folded => _folded;

  /// Sizes inside the card follow its real width (a narrow screen shrinks
  /// the card below [TaskNoteCfg.width]); set in build.
  PanelScale _s = const PanelScale(280, reference: 280);

  @override
  void initState() {
    super.initState();
    if (!_folded) _showHint();
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _hintGone?.cancel();
    super.dispose();
  }

  void _showHint() {
    if (_hintShown) return;
    _hintShown = true;
    _hintOn = true;
    _hintTimer = PausableTimer(Duration(milliseconds: widget.cfg.hintMs), () {
      if (!mounted) return;
      setState(() => _hintOn = false);
      // The line leaves the card after its fade.
      _hintGone = PausableTimer(const Duration(milliseconds: 600), () {
        if (mounted) setState(() {});
      });
    });
  }

  void _toggle() {
    setState(() {
      _folded = !_folded;
      if (!_folded) _showHint();
    });
  }

  void _drag(DragUpdateDetails d, Size screen, double top, double bottom) {
    final box = _boxKey.currentContext?.findRenderObject();
    final me = context.findRenderObject();
    if (box is! RenderBox || me is! RenderBox || !box.hasSize) return;
    final now = _pos ?? me.globalToLocal(box.localToGlobal(Offset.zero));
    setState(() => _pos = TaskNotePlace.clamp(now + d.delta, box.size, screen,
        top: top, bottom: bottom, margin: widget.cfg.margin));
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.cfg;
    final mq = MediaQuery.of(context);
    return LayoutBuilder(builder: (context, c) {
      final screen = Size(c.maxWidth, c.maxHeight);
      final top = mq.padding.top + TopBar.barHeight;
      final bottom = mq.padding.bottom;
      final phone = cfg.startBottom || screen.width / screen.height < 0.65;
      final cardW = (screen.width - 2 * cfg.margin).clamp(0.0, cfg.width);
      _s = PanelScale(cardW, reference: cfg.width);
      return CustomSingleChildLayout(
        delegate: _NoteLayout(
          cfg: cfg,
          pos: _pos,
          phone: phone,
          top: top,
          bottom: bottom,
          alignRight: widget.alignRight,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (d) => _drag(d, screen, top, bottom),
          child: KeyedSubtree(
            key: _boxKey,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: _folded ? _tab() : _card(),
            ),
          ),
        ),
      );
    });
  }

  static const _paper = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [HexColors.parchment, Color(0xFFD9BF8C)],
    ),
    boxShadow: [
      BoxShadow(color: Color(0x88000000), blurRadius: 8, offset: Offset(2, 3)),
    ],
  );

  Widget _tab() {
    final s = widget.cfg.foldedSize;
    return GestureDetector(
      key: TaskNote.tabKey,
      behavior: HitTestBehavior.opaque,
      onTap: _toggle,
      child: Container(
        width: s,
        height: s,
        decoration: _paper.copyWith(
          borderRadius: BorderRadius.circular(s * 0.2),
          border: Border.all(color: HexColors.parchmentDark, width: 1.2),
        ),
        child: Icon(Icons.assignment_outlined,
            color: HexColors.ink, size: s * 0.54),
      ),
    );
  }

  Widget _card() {
    final cfg = widget.cfg;
    final s = _s;
    final ink = HexColors.inkText(fontSize: s.px(17), height: 1.15);
    return Container(
      key: TaskNote.cardKey,
      width: cfg.width,
      padding: EdgeInsets.fromLTRB(s.px(12), s.px(4), s.px(4), s.px(10)),
      decoration: _paper.copyWith(
        borderRadius: BorderRadius.circular(s.px(8)),
        border: Border.all(color: HexColors.parchmentDark, width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: MaybeTranslated(
                source: widget.title,
                builder: (t) => Text(t,
                    style: HexColors.inkText(
                        fontSize: s.px(20), fontWeight: FontWeight.w800)),
              ),
            ),
            GestureDetector(
              key: TaskNote.foldKey,
              behavior: HitTestBehavior.opaque,
              onTap: _toggle,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(Icons.minimize,
                    color: HexColors.ink, size: s.px(22)),
              ),
            ),
          ]),
          Padding(
            padding: EdgeInsets.only(right: s.px(8)),
            child: MaybeTranslated(
                source: widget.body, builder: (t) => Text(t, style: ink)),
          ),
          if (widget.strip != null) ...[
            SizedBox(height: s.px(8)),
            FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: widget.strip!),
          ],
          if (_hintShown && (_hintOn || _hintGone?.isActive == true))
            Padding(
              padding: EdgeInsets.only(top: s.px(6), right: s.px(8)),
              child: AnimatedOpacity(
                key: TaskNote.hintKey,
                opacity: _hintOn ? 1 : 0,
                duration: const Duration(milliseconds: 500),
                child: MaybeTranslated(
                  source: widget.windowHint,
                  builder: (t) => Text(t,
                      style: HexColors.inkText(
                          fontSize: s.px(14),
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF6B5330))),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NoteLayout extends SingleChildLayoutDelegate {
  _NoteLayout({
    required this.cfg,
    required this.pos,
    required this.phone,
    required this.top,
    required this.bottom,
    required this.alignRight,
  });

  final TaskNoteCfg cfg;
  final Offset? pos;
  final bool phone;
  final double top, bottom;
  final bool alignRight;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => BoxConstraints(
        maxWidth: (c.maxWidth - 2 * cfg.margin).clamp(0.0, double.infinity),
        maxHeight: (c.maxHeight - top - bottom).clamp(0.0, double.infinity),
      );

  @override
  Offset getPositionForChild(Size size, Size child) {
    final p = pos;
    if (p != null) {
      return TaskNotePlace.clamp(p, child, size,
          top: top, bottom: bottom, margin: cfg.margin);
    }
    return TaskNotePlace.initial(child, size,
        phone: phone,
        top: top,
        bottom: bottom,
        margin: cfg.margin,
        gap: cfg.gap,
        phoneBottomGap: cfg.phoneBottomGap,
        alignRight: alignRight);
  }

  @override
  bool shouldRelayout(_NoteLayout old) =>
      old.pos != pos ||
      old.phone != phone ||
      old.top != top ||
      old.bottom != bottom ||
      old.alignRight != alignRight ||
      old.cfg != cfg;
}
