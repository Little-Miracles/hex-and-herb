import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The four layouts of scene-layout.md, chosen by width / height.
enum SceneLayout { phonePortrait, tabletPortrait, landscape, phoneLandscape }

SceneLayout sceneLayoutFor(double ratio) {
  if (ratio < 0.65) return SceneLayout.phonePortrait;
  if (ratio < 1.0) return SceneLayout.tabletPortrait;
  if (ratio < 1.9) return SceneLayout.landscape;
  return SceneLayout.phoneLandscape;
}

/// One thing standing on the backdrop (from `assets/data/scenes/<scene>.json`).
@immutable
class SceneItem {
  const SceneItem({
    required this.id,
    required this.x,
    required this.y,
    required this.size,
    this.draw,
    this.label,
    this.labelEn,
    this.onTap,
    this.pivotX = 0.5,
    this.pivotY = 1.0,
  });

  /// The point of the picture that stands on the anchor (fractions of the
  /// picture; default bottom-centre).
  final double pivotX;
  final double pivotY;

  final String id;

  /// Anchor (bottom-center), fractions of the square backdrop.
  final double x;
  final double y;

  /// Fraction of the displayed backdrop height.
  final double size;

  /// Name of a code-drawn shape ('signpost', 'pumpkin'), if any.
  final String? draw;

  /// DialogueService key of the label, if any.
  final String? label;

  /// English text of the label, shown until the dialogue texts are loaded.
  final String? labelEn;
  final String? onTap;
}

/// "dir/name_{01..30}.webp" -> ["dir/name_01.webp", ..., "dir/name_30.webp"].
/// The number width is the width of the first bound ("01" -> 2 digits).
/// A pattern without a range is returned as the only frame.
List<String> expandFramePattern(String pattern) {
  final m = RegExp(r'\{(\d+)\.\.(\d+)\}').firstMatch(pattern);
  if (m == null) return [pattern];
  final width = m.group(1)!.length;
  final from = int.parse(m.group(1)!);
  final to = int.parse(m.group(2)!);
  return [
    for (var i = from; i <= to; i++)
      pattern.replaceRange(
          m.start, m.end, i.toString().padLeft(width, '0')),
  ];
}

/// A clip (numbered frames) the crossroads can play.
@immutable
class PathDef {
  const PathDef({
    required this.framePattern,
    required this.fps,
    required this.route,
    this.light = const [],
    this.sound,
  });

  /// e.g. "assets/images/crossroads/path_yaga_{01..30}.webp".
  final String framePattern;
  final double fps;

  /// Route opened after the clip ("/yaga", "/wizard").
  final String route;

  /// Points of the light path, fractions of the backdrop (0..1).
  final List<Offset> light;

  /// Optional sound asset played with the clip.
  final String? sound;

  List<String> get frames => expandFramePattern(framePattern);
}

/// A jack-o'-lantern of the ambient life: base-centre anchor and height,
/// fractions of the backdrop.
@immutable
class PumpkinDef {
  const PumpkinDef(this.x, this.y, this.size);
  final double x;
  final double y;
  final double size;
}

/// Size and place of the guest window of one layout (all fractions).
@immutable
class GuestWindowDef {
  const GuestWindowDef({
    required this.height,
    required this.aspect,
    required this.maxWidth,
    required this.guestX,
    required this.guestHeight,
    required this.guestBottom,
    required this.bubbleSide,
    this.cardSide = 'right',
  });

  /// Window height as a fraction of the screen height.
  final double height;

  /// Window width / height.
  final double aspect;

  /// Largest window width as a fraction of the screen width.
  final double maxWidth;

  /// The guest's centre (fraction of the window width) and his height and
  /// bottom gap (fractions of the window height).
  final double guestX;
  final double guestHeight;
  final double guestBottom;

  /// 'right', 'left' or 'above': where his bubble sits.
  final String bubbleSide;

  /// 'right' of the guest or 'below' him: where the guest card sits.
  final String cardSide;

  factory GuestWindowDef.fromJson(Map<String, dynamic> m) => GuestWindowDef(
        height: (m['height'] as num).toDouble(),
        aspect: (m['aspect'] as num).toDouble(),
        maxWidth: (m['maxWidth'] as num).toDouble(),
        guestX: (m['guestX'] as num).toDouble(),
        guestHeight: (m['guestHeight'] as num).toDouble(),
        guestBottom: (m['guestBottom'] as num).toDouble(),
        bubbleSide: m['bubbleSide'] as String,
        cardSide: (m['cardSide'] as String?) ?? 'right',
      );

  /// The window rectangle on a screen of [size].
  Rect rect(Size size) {
    final h = size.height * height;
    final w = (h * aspect).clamp(0.0, size.width * maxWidth).toDouble();
    return Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2), width: w, height: h);
  }
}

/// A prop drawn in code on the stump: base-centre anchor (fractions of the
/// backdrop) and height (fraction of the displayed backdrop side).
@immutable
class StumpProp {
  const StumpProp(this.x, this.y, this.size);
  final double x;
  final double y;
  final double size;
}

class SceneDef {
  const SceneDef(this.backdrop, this.layouts,
      [this.windows = const <SceneLayout, GuestWindowDef>{},
      this.characters = const <String, List<double>>{},
      this.faces = const <String, List<double>>{},
      this.stumpProps = const <SceneLayout, Map<String, StumpProp>>{},
      this.guestFigure = const [0.0, 0.0, 1.0, 1.0],
      this.paths = const <String, PathDef>{},
      this.pumpkins = const <SceneLayout, List<PumpkinDef>>{},
      this.snouts = const <String, Offset>{}]);

  /// Clips by id ('path_yaga', 'path_wizard', 'path_wrong').
  final Map<String, PathDef> paths;

  /// Ambient jack-o'-lanterns of each layout.
  final Map<SceneLayout, List<PumpkinDef>> pumpkins;

  /// Points (fractions of the backdrop) where smoke starts, e.g. 'dragon'.
  final Map<String, Offset> snouts;

  /// The box (x0, y0, x1, y1, fractions of his frame) his visible body fills.
  final List<double> guestFigure;

  /// `stump_props` of each layout: 'candle', 'pumpkin_left', 'pumpkin_right'.
  final Map<SceneLayout, Map<String, StumpProp>> stumpProps;

  final String backdrop;
  final Map<SceneLayout, List<SceneItem>> layouts;
  final Map<SceneLayout, GuestWindowDef> windows;

  /// Rectangles (x0, y0, x1, y1) of the Dragon and the Forest Keeper, as
  /// fractions of the backdrop.
  final Map<String, List<double>> characters;

  /// Face rectangles (x0, y0, x1, y1, fractions of the backdrop) of the
  /// Dragon and the Forest Keeper: the waiting guest must not cover them.
  final Map<String, List<double>> faces;

  /// The item called [id] in [layout], or null.
  SceneItem? item(SceneLayout layout, String id) {
    for (final i in itemsFor(layout)) {
      if (i.id == id) return i;
    }
    return null;
  }

  List<SceneItem> itemsFor(SceneLayout layout) => layouts[layout] ?? const [];

  static final Map<String, Future<SceneDef>> _loaded = {};

  /// Loads and parses a scene file once; later calls get the same result.
  static Future<SceneDef> load(String assetPath) =>
      _loaded.putIfAbsent(assetPath, () => _read(assetPath));

  static Future<SceneDef> _read(String assetPath) async {
    final json = jsonDecode(await rootBundle.loadString(assetPath))
        as Map<String, dynamic>;
    final layouts = <SceneLayout, List<SceneItem>>{};
    final raw = json['layouts'] as Map<String, dynamic>;
    for (final layout in SceneLayout.values) {
      final list = raw[layout.name] as List? ?? const [];
      layouts[layout] = [
        for (final e in list.cast<Map<String, dynamic>>())
          if (e['draw'] != null)
            SceneItem(
              id: e['id'] as String,
              x: (e['anchor']['x'] as num).toDouble(),
              y: (e['anchor']['y'] as num).toDouble(),
              size: (e['size'] as num).toDouble(),
              draw: e['draw'] as String,
              label: e['label'] as String?,
              labelEn: e['label_en'] as String?,
              onTap: e['onTap'] as String?,
              pivotX: ((e['pivot'] as Map?)?['x'] as num?)?.toDouble() ?? 0.5,
              pivotY: ((e['pivot'] as Map?)?['y'] as num?)?.toDouble() ?? 1.0,
            ),
      ];
    }
    final windows = <SceneLayout, GuestWindowDef>{};
    final rawWin = json['guest_window'] as Map<String, dynamic>? ?? const {};
    for (final layout in SceneLayout.values) {
      final m = rawWin[layout.name];
      if (m != null) {
        windows[layout] = GuestWindowDef.fromJson(m as Map<String, dynamic>);
      }
    }
    final characters = <String, List<double>>{
      for (final e
          in (json['characters'] as Map<String, dynamic>? ?? const {}).entries)
        e.key: [for (final v in e.value as List) (v as num).toDouble()],
    };
    final faces = <String, List<double>>{
      for (final e
          in (json['faces'] as Map<String, dynamic>? ?? const {}).entries)
        e.key: [for (final v in e.value as List) (v as num).toDouble()],
    };
    final props = <SceneLayout, Map<String, StumpProp>>{};
    final rawProps = json['stump_props'] as Map<String, dynamic>? ?? const {};
    for (final layout in SceneLayout.values) {
      final m = rawProps[layout.name] as Map<String, dynamic>?;
      if (m == null) continue;
      props[layout] = {
        for (final e in m.entries)
          e.key: StumpProp(
            ((e.value as Map)['x'] as num).toDouble(),
            ((e.value as Map)['y'] as num).toDouble(),
            ((e.value as Map)['size'] as num).toDouble(),
          ),
      };
    }
    final paths = <String, PathDef>{};
    final rawPaths = json['paths'] as Map<String, dynamic>? ?? const {};
    for (final e in rawPaths.entries) {
      final m = e.value as Map<String, dynamic>;
      paths[e.key] = PathDef(
        framePattern: m['frames'] as String,
        fps: (m['fps'] as num).toDouble(),
        route: m['then'] as String,
        light: [
          for (final p in m['light'] as List? ?? const [])
            Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
        ],
        sound: m['sound'] as String?,
      );
    }
    final pumpkins = <SceneLayout, List<PumpkinDef>>{};
    final rawPumpkins = json['pumpkins'] as Map<String, dynamic>? ?? const {};
    for (final layout in SceneLayout.values) {
      pumpkins[layout] = [
        for (final p in rawPumpkins[layout.name] as List? ?? const [])
          PumpkinDef(
            (p['x'] as num).toDouble(),
            (p['y'] as num).toDouble(),
            (p['size'] as num).toDouble(),
          ),
      ];
    }
    final snouts = <String, Offset>{
      for (final e
          in (json['snouts'] as Map<String, dynamic>? ?? const {}).entries)
        e.key: Offset((e.value[0] as num).toDouble(),
            (e.value[1] as num).toDouble()),
    };
    return SceneDef(json['backdrop'] as String, layouts, windows, characters,
        faces, props, [
      for (final v in (json['guest_figure'] as List? ?? const [0, 0, 1, 1]))
        (v as num).toDouble()
    ], paths, pumpkins, snouts);
  }
}
