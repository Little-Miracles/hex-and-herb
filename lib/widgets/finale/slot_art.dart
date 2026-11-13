import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/slot_config.dart';

/// Shows the picture of a slot from `finale_slots.json` when the file exists,
/// else the code drawing ([fallback]) in the same box. A missing picture is
/// silent: no error text and no placeholder. Taps and drags belong outside
/// this widget, so they work the same with a picture or a drawing.
class SlotArt extends StatefulWidget {
  const SlotArt({
    super.key,
    required this.slot,
    required this.width,
    required this.height,
    required this.fallback,
    this.overlay,
    this.config,
  });

  /// Id in `finale_slots.json`.
  final String slot;
  final double width, height;

  /// The code drawing, laid out in the same box.
  final Widget fallback;

  /// Animated parts drawn in code over the picture (liquid, beam, glow,
  /// needle). Shown over the code drawing too, so the object stays alive.
  final Widget? overlay;

  /// Tests pass a config; the app reads the shared file.
  final SlotConfig? config;

  /// Forgets the cached picture checks (tests).
  @visibleForTesting
  static void clearCache() {
    _bytes.clear();
    _logged.clear();
  }

  static final Map<String, Future<Uint8List?>> _bytes = {};
  static final Set<String> _logged = {};

  /// Loads the file once per bundle and path; null when it is missing.
  static Future<Uint8List?> _load(AssetBundle bundle, String path) {
    return _bytes.putIfAbsent('${identityHashCode(bundle)}|$path', () async {
      try {
        final data = await bundle.load(path);
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } catch (_) {
        if (kDebugMode && _logged.add(path)) {
          debugPrint('SlotArt: picture missing, using code drawing: $path');
        }
        return null;
      }
    });
  }

  @override
  State<SlotArt> createState() => _SlotArtState();
}

class _SlotArtState extends State<SlotArt> {
  Future<Uint8List?>? _picture;
  AssetBundle? _bundle;
  SlotConfig? _config;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bundle = DefaultAssetBundle.of(context);
    if (!identical(bundle, _bundle)) {
      _bundle = bundle;
      _resolve();
    }
  }

  @override
  void didUpdateWidget(SlotArt old) {
    super.didUpdateWidget(old);
    if (old.slot != widget.slot || old.config != widget.config) _resolve();
  }

  void _resolve() {
    final bundle = _bundle;
    if (bundle == null) return;
    _picture = _find(bundle);
  }

  Future<Uint8List?> _find(AssetBundle bundle) async {
    final cfg = widget.config ?? _config ?? await SlotConfig.load();
    _config = cfg;
    final path = cfg.pathOf(widget.slot);
    if (path == null) return null;
    return SlotArt._load(bundle, path);
  }

  @override
  Widget build(BuildContext context) {
    final box = widget.fallback;
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: FutureBuilder<Uint8List?>(
        future: _picture,
        builder: (context, snap) {
          final bytes = snap.data;
          final drawing = SizedBox(
            width: widget.width,
            height: widget.height,
            child: box,
          );
          final base = bytes == null
              ? drawing
              : Image.memory(
                  bytes,
                  width: widget.width,
                  height: widget.height,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => drawing,
                );
          final overlay = widget.overlay;
          if (overlay == null) return base;
          return Stack(
            fit: StackFit.expand,
            children: [base, Positioned.fill(child: overlay)],
          );
        },
      ),
    );
  }
}
