/// The bats that circle near the top of the Wizard's tower (the picture is
/// `bat_fly_side.webp`). Every number comes from a scene JSON file; both the
/// Yaga road and the Wizard road read the same block.
class BalconyBatsCfg {
  const BalconyBatsCfg({
    required this.image,
    required this.count,
    required this.height,
    required this.flapHz,
    required this.flapMin,
    required this.centerDx,
    required this.centerDy,
    required this.radiusX,
    required this.radiusY,
    required this.radiusStep,
  });

  /// Bat facing left, wings open.
  final String image;
  final int count;

  /// Fraction of the picture height (the shorter side the painter used).
  final double height;

  /// Wing flaps per second, and the smallest wing height (1 = fully open).
  final double flapHz;
  final double flapMin;

  /// Centre of the circling, from the balcony, in picture heights.
  final double centerDx;
  final double centerDy;

  /// Size of the ellipse, and how much bigger each next bat's ellipse is.
  final double radiusX;
  final double radiusY;
  final double radiusStep;

  factory BalconyBatsCfg.fromMap(Map<String, dynamic> m) {
    double d(String k) => (m[k] as num).toDouble();
    return BalconyBatsCfg(
      image: m['image'] as String,
      count: (m['count'] as num).toInt(),
      height: d('height'),
      flapHz: d('flapHz'),
      flapMin: d('flapMin'),
      centerDx: d('centerDx'),
      centerDy: d('centerDy'),
      radiusX: d('radiusX'),
      radiusY: d('radiusY'),
      radiusStep: d('radiusStep'),
    );
  }

  Map<String, dynamic> toJson() => {
        'image': image,
        'count': count,
        'height': height,
        'flapHz': flapHz,
        'flapMin': flapMin,
        'centerDx': centerDx,
        'centerDy': centerDy,
        'radiusX': radiusX,
        'radiusY': radiusY,
        'radiusStep': radiusStep,
      };

  @override
  bool operator ==(Object other) =>
      other is BalconyBatsCfg &&
      other.image == image &&
      other.count == count &&
      other.height == height &&
      other.flapHz == flapHz &&
      other.flapMin == flapMin &&
      other.centerDx == centerDx &&
      other.centerDy == centerDy &&
      other.radiusX == radiusX &&
      other.radiusY == radiusY &&
      other.radiusStep == radiusStep;

  @override
  int get hashCode => Object.hash(image, count, height, flapHz, flapMin,
      centerDx, centerDy, radiusX, radiusY, radiusStep);
}
