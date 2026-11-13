import 'dart:ui' as ui;
import 'package:flutter/material.dart' hide Text;
import '../../theme.dart';
import '../tr_text.dart';

/// The picture of one bundle, cut out of the hut background with the same
/// rectangle the hunt uses for that bundle, so the book drawing and the bundle
/// under the ceiling show the same pixels. It is only scaled uniformly (never
/// stretched) to fit [width] x [height]; with no [height] the height follows
/// the rectangle. While the picture loads it is an empty box of the same
/// size; when it cannot be decoded a placeholder labelled with [name] takes
/// its place.
class HerbCutout extends StatefulWidget {
  const HerbCutout({
    super.key,
    required this.imagePath,
    required this.source,
    required this.name,
    required this.width,
    this.height,
    this.provider,
  });

  /// Asset path of the hut background.
  final String imagePath;

  /// The bundle's rectangle in the background's own pixels.
  final Rect source;

  /// The herb name, for the placeholder.
  final String name;
  final double width;
  final double? height;

  /// Tests pass a provider; the app uses the asset at [imagePath].
  final ImageProvider? provider;

  /// The size the cut-out takes inside [width] x [height].
  static Size fitted(Rect source, double width, double? height) {
    final scale = height == null
        ? width / source.width
        : (width / source.width < height / source.height
            ? width / source.width
            : height / source.height);
    return Size(source.width * scale, source.height * scale);
  }

  @override
  State<HerbCutout> createState() => _HerbCutoutState();
}

class _HerbCutoutState extends State<HerbCutout> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ui.Image? _image;
  bool _failed = false;

  ImageProvider get _provider =>
      widget.provider ?? AssetImage(widget.imagePath);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(HerbCutout old) {
    super.didUpdateWidget(old);
    if (old.imagePath != widget.imagePath || old.provider != widget.provider) {
      _resolve();
    }
  }

  void _resolve() {
    final next = _provider.resolve(createLocalImageConfiguration(context));
    if (next.key == _stream?.key) return;
    _detach();
    _image = null;
    _failed = false;
    _stream = next;
    _listener = ImageStreamListener((info, _) {
      if (mounted) setState(() => _image = info.image);
    }, onError: (_, __) {
      if (mounted) setState(() => _failed = true);
    });
    next.addListener(_listener!);
  }

  void _detach() {
    final l = _listener;
    if (l != null) _stream?.removeListener(l);
    _listener = null;
    _stream = null;
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size =
        HerbCutout.fitted(widget.source, widget.width, widget.height);
    final image = _image;
    if (_failed) {
      return SizedBox.fromSize(
        size: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: HexColors.deepPurple,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: HexColors.silverDark),
          ),
          child: Center(
            child: Text(
              widget.name,
              textAlign: TextAlign.center,
              style: HexColors.inkText(
                  fontSize: 14, color: HexColors.silverBright),
            ),
          ),
        ),
      );
    }
    return CustomPaint(
      size: size,
      painter: image == null
          ? null
          : HerbCutoutPainter(image: image, source: widget.source),
    );
  }
}

/// Draws [source] of [image] into the whole canvas with a soft ink outline.
class HerbCutoutPainter extends CustomPainter {
  const HerbCutoutPainter({required this.image, required this.source});
  final ui.Image image;
  final Rect source;

  @override
  void paint(Canvas canvas, Size size) {
    final dst = Offset.zero & size;
    // The outline: the same pixels as a dark, blurred shape just behind.
    canvas.drawImageRect(
      image,
      source,
      dst.inflate(1.5),
      Paint()
        ..colorFilter =
            const ColorFilter.mode(Color(0xCC1B1208), BlendMode.srcIn)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    canvas.drawImageRect(
      image,
      source,
      dst,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(HerbCutoutPainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.source != source;
}
