import 'package:flutter/material.dart' hide Text;
import '../../data/yaga_kitchen_config.dart';
import '../../data/yaga_road_config.dart';
import '../../theme.dart';
import '../panel_scale.dart';
import '../tr_text.dart';
import 'herb_cutout.dart';

/// The three herbs of the hunt, in the order the book shows them.
const List<String> kHerbariumHerbs = ['thyme', 'marjoram', 'rosemary'];

// Layout of the page (fractions of the paper width). Three drawings stand in a
// row on a wide page, and one under the other on a narrow one.
const double _rowMinWidth = 300;
const double _rowFrameFrac = 0.30; // each of three: at least 25 %
const double _columnFrameFrac = 0.5; // one per line: at least 40 %
const double _frameAspect = 2.2; // frame height / frame width: a tall bundle
const double _pictureAspect = 1.25; // the same for a real herb picture (18 Nov)

// Width of the heading strip on the left page of the book on a 390 px phone.
const double _captionReference = 101;

/// Which part of the page to show. The open book puts the drawings on the
/// right page and the heading, the bottom line and the button on the left.
enum HerbariumPart { all, herbs, caption }

/// Keys for tests.
Key herbariumFrameKey(String id) => Key('herbarium_frame_$id');
Key herbariumNameKey(String id) => Key('herbarium_name_$id');
Key herbariumHintKey(String id) => Key('herbarium_hint_$id');
const Key kHerbariumBottomKey = Key('herbarium_bottom');
const Key kHerbariumFindKey = Key('herbarium_find_button');

/// The Herbarium page of the book: a drawing of thyme, marjoram and rosemary
/// as they hang in the hut (the same pixels as the bundles), each with its
/// name and hint, and a line telling where to look. With [onFind] a "Find
/// them" button closes the book. All words come from `yaga_kitchen.json`.
///
/// The page reads its data itself, so the book can show it on any screen. If
/// the picture cannot be decoded the drawings become labelled placeholders;
/// the words stay. It scrolls vertically when the text is long.
class HerbariumPage extends StatefulWidget {
  const HerbariumPage({
    super.key,
    this.onFind,
    this.kitchen,
    this.backdropPath,
    this.provider,
    this.part = HerbariumPart.all,
  });

  /// The part of the page this widget shows.
  final HerbariumPart part;

  /// Shows the "Find them" button and runs this when it is tapped.
  final VoidCallback? onFind;

  /// Tests pass these; the app reads the shared data files.
  final YagaKitchenConfig? kitchen;
  final String? backdropPath;
  final ImageProvider? provider;

  @override
  State<HerbariumPage> createState() => _HerbariumPageState();
}

class _HerbariumPageState extends State<HerbariumPage> {
  YagaKitchenConfig? _kitchen;
  String? _backdrop;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _kitchen = widget.kitchen ?? YagaKitchenConfig.lastGood;
    _backdrop = widget.backdropPath ?? YagaRoadConfig.lastGood?.hut.backdrop;
    if (_kitchen == null || _backdrop == null) _load();
  }

  Future<void> _load() async {
    var failed = false;
    YagaKitchenConfig? kc = _kitchen;
    String? backdrop = _backdrop;
    try {
      kc ??= await YagaKitchenConfig.load();
    } catch (_) {
      failed = true;
    }
    try {
      backdrop ??= (await YagaRoadConfig.load()).hut.backdrop;
    } catch (_) {
      // No picture path: the drawings become placeholders.
    }
    if (!mounted) return;
    setState(() {
      _kitchen = kc;
      _backdrop = backdrop;
      _failed = failed;
    });
  }

  String _text(String key) =>
      _kitchen?.text(key) ?? (_failed ? kMissingText : '');

  @override
  Widget build(BuildContext context) {
    final kc = _kitchen;
    if (kc == null && !_failed) return const SizedBox.expand();
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      // The heading (left page) is a narrow strip: its reference is smaller.
      final s = PanelScale(w,
          reference: widget.part == HerbariumPart.caption
              ? _captionReference
              : kBookPageReference);
      final row = w >= _rowMinWidth;
      final frameW = w * (row ? _rowFrameFrac : _columnFrameFrac);
      Widget herb(String id) => _HerbEntry(
            id: id,
            s: s,
            frameW: frameW,
            itemW: row ? w * 0.31 : w,
            name: _text('herbarium_name_$id'),
            hint: _text('herbarium_hint_$id'),
            source: kc?.hunt.zone(id)?.rect,
            backdrop: _backdrop ?? '',
            provider: widget.provider,
            picture: kc?.herbariumPictures[id],
          );
      final bottom = <Widget>[
        Text(
          _text('herbarium_bottom'),
          key: kHerbariumBottomKey,
          textAlign: TextAlign.center,
          style: HexColors.inkText(
              fontSize: s.px(16), fontWeight: FontWeight.w700, height: 1.3),
        ),
        if (widget.onFind != null) ...[
          SizedBox(height: s.px(12)),
          Center(
              child: _FindButton(
                  s: s, label: _text('find_them'), onTap: widget.onFind!)),
        ],
      ];
      if (widget.part == HerbariumPart.caption) {
        return Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _text('herbarium_tab_label'),
                  textAlign: TextAlign.center,
                  style: HexColors.inkText(
                      fontSize: s.px(30), fontWeight: FontWeight.w800),
                ),
                SizedBox(height: s.px(18)),
                ...bottom,
              ],
            ),
          ),
        );
      }
      final herbsOnly = widget.part == HerbariumPart.herbs;
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (row)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final id in kHerbariumHerbs) herb(id)],
              )
            else
              for (final id in kHerbariumHerbs) ...[
                herb(id),
                SizedBox(height: s.px(10)),
              ],
            if (!herbsOnly) ...[
              SizedBox(height: s.px(10)),
              ...bottom,
            ],
            SizedBox(height: s.px(8)),
          ],
        ),
      );
    });
  }
}

class _HerbEntry extends StatelessWidget {
  const _HerbEntry({
    required this.id,
    required this.s,
    required this.frameW,
    required this.itemW,
    required this.name,
    required this.hint,
    required this.source,
    required this.backdrop,
    required this.provider,
    this.picture,
  });
  final String id, name, hint, backdrop;
  final PanelScale s;

  /// The real picture of the herb; the hut bundle then sits small in the
  /// corner, so the player still knows what to look for under the ceiling.
  final String? picture;
  final double frameW, itemW;
  final Rect? source;
  final ImageProvider? provider;

  @override
  Widget build(BuildContext context) {
    final frameH = frameW * (picture != null ? _pictureAspect : _frameAspect);
    final pad = s.px(4);
    return SizedBox(
      width: itemW,
      child: Column(
        children: [
          // A DecoratedBox, not a Container: a Container would add the border
          // width to the padding and squeeze the drawing out of its ratio.
          SizedBox(
            key: herbariumFrameKey(id),
            width: frameW,
            height: frameH,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0x14000000),
                borderRadius: BorderRadius.circular(s.px(8)),
                border: Border.all(color: HexColors.ink.withOpacity(0.35)),
              ),
              child: Padding(
                padding: EdgeInsets.all(pad),
                child: Center(
                  child: picture != null
                      ? _withPicture(frameW - 2 * pad, frameH - 2 * pad)
                      : source == null
                          ? _Missing(
                              s: s,
                              name: name,
                              w: frameW - 2 * pad,
                              h: frameH - 2 * pad)
                          : HerbCutout(
                              imagePath: backdrop,
                              provider: provider,
                              source: source!,
                              name: name,
                              width: frameW - 2 * pad,
                              height: frameH - 2 * pad,
                            ),
                ),
              ),
            ),
          ),
          SizedBox(height: s.px(6)),
          Text(
            name,
            key: herbariumNameKey(id),
            textAlign: TextAlign.center,
            style: HexColors.inkText(
                fontSize: s.px(18), fontWeight: FontWeight.w800),
          ),
          SizedBox(height: s.px(2)),
          Text(
            hint,
            key: herbariumHintKey(id),
            textAlign: TextAlign.center,
            style: HexColors.inkText(fontSize: s.px(15), height: 1.25),
          ),
        ],
      ),
    );
  }
}

/// A drawing that has no rectangle in the data: a labelled box.
class _Missing extends StatelessWidget {
  const _Missing(
      {required this.s,
      required this.name,
      required this.w,
      required this.h});
  final PanelScale s;
  final String name;
  final double w, h;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: w,
        height: h,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: HexColors.deepPurple,
            borderRadius: BorderRadius.circular(s.px(6)),
          ),
          child: Center(
            child: Text(name,
                textAlign: TextAlign.center,
                style: HexColors.inkText(
                    fontSize: s.px(14), color: HexColors.silverBright)),
          ),
        ),
      );
}

class _FindButton extends StatelessWidget {
  const _FindButton(
      {required this.s, required this.label, required this.onTap});
  final PanelScale s;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: kHerbariumFindKey,
      color: HexColors.nearBlack,
      shape: const StadiumBorder(
        side: BorderSide(color: HexColors.silver, width: 1.5),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: s.px(18)),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                maxLines: 1,
                style: HexColors.inkText(
                  fontSize: s.px(16),
                  fontWeight: FontWeight.w700,
                  color: HexColors.silver,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

extension on _HerbEntry {
  /// The real picture fills the frame; the bundle from the hut picture sits
  /// in the lower right corner on a parchment card.
  Widget _withPicture(double w, double h) {
    // The bundle keeps its own shape (never stretched): its height is about
    // half the frame, its width follows the bundle's rectangle.
    final r = source;
    final ratio = r == null ? 0.45 : r.width / r.height;
    final insetH = h * 0.55;
    final insetW = (insetH - s.px(6)) * ratio + s.px(6);
    return SizedBox(
      width: w,
      height: h,
      child: Stack(children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(s.px(6)),
            child: Image.asset(picture!,
                key: Key('herbarium_picture_$id'),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    _Missing(s: s, name: name, w: w, h: h)),
          ),
        ),
        if (source != null)
          Positioned(
            right: s.px(4),
            bottom: s.px(4),
            width: insetW,
            height: insetH,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFEFDDB8),
                borderRadius: BorderRadius.circular(s.px(6)),
                border: Border.all(color: HexColors.ink.withOpacity(0.5)),
                boxShadow: const [
                  BoxShadow(color: Color(0x66000000), blurRadius: 4)
                ],
              ),
              child: Padding(
                padding: EdgeInsets.all(s.px(3)),
                child: HerbCutout(
                  imagePath: backdrop,
                  provider: provider,
                  source: source!,
                  name: name,
                  width: insetW - s.px(6),
                  height: insetH - s.px(6),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
