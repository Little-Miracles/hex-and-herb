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
            borderRadius: BorderRadius.circular(size.width * 0.1),
            border: Border.all(color: HexColors.silverDark),
          ),
          child: Center(
            child: Text(
              widget.name,
              textAlign: TextAlign.center,
              // The label is a fraction of the picture's own width.
              style: HexColors.inkText(
                  fontSize: size.width * 0.22, color: HexColors.silverBright),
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
    // The hut is dark; on the book paper the bundle is lightened so its
    // leaves read, and the dark wall around it fades softly into the paper.
    canvas.saveLayer(dst, Paint());
    canvas.drawImageRect(
      image,
      source,
      dst,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = const ColorFilter.matrix(<double>[
          1.55, 0, 0, 0, 18, //
          0, 1.55, 0, 0, 18, //
          0, 0, 1.45, 0, 12, //
          0, 0, 0, 1, 0,
        ]),
    );
    final fade = Paint()..blendMode = BlendMode.dstIn;
    // An oval gradient stretched to the tall bundle.
    canvas.save();
    canvas.translate(dst.center.dx, dst.center.dy);
    canvas.scale(1, dst.height / dst.width);
    canvas.translate(-dst.center.dx, -dst.center.dy);
    canvas.drawRect(
        Rect.fromCenter(
            center: dst.center,
            width: dst.width * 2,
            height: dst.width * 2),
        fade
          ..shader = const RadialGradient(
            radius: 0.5,
            colors: [
              Color(0xFFFFFFFF),
              Color(0xFFFFFFFF),
              Color(0x00FFFFFF)
            ],
            stops: [0, 0.55, 1],
          ).createShader(Rect.fromCenter(
              center: dst.center, width: dst.width, height: dst.width)));
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(HerbCutoutPainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.source != source;
}
