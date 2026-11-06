import 'dart:math';

/// One plaque in the spell game: a spell line (order 1..5) or a decoy (0).
class SpellItem {
  const SpellItem(this.text, this.order);

  final String text;

  /// 1-based position in the real spell; 0 for a decoy.
  final int order;

  bool get isDecoy => order == 0;
}

enum SpellTap { correct, wrong, ignored }

/// Pure game logic of the crossroads spell (no widgets, no timers).
///
/// The candle starts burning only after [light] (the player taps the candle);
/// before that, ticks do nothing and taps are ignored.
///
/// The player must tap the spell lines in order. A wrong tap steps the
/// progress back by one and costs [penaltyMs] of candle. The crossroads
/// picture follows the progress: [framesPerLine] frames per correct line.
class SpellGame {
  SpellGame({
    required List<String> lines,
    required List<String> decoyPool,
    Random? random,
    this.candleMs = 60000,
    this.penaltyMs = 3000,
    this.framesPerLine = 8,
    this.totalFrames = 40,
    this.decoyCount = 2,
  })  : _lines = List.unmodifiable(lines),
        _pool = List.unmodifiable(decoyPool),
        _random = random ?? Random(),
        assert(lines.isNotEmpty),
        assert(decoyPool.length >= decoyCount) {
    _deal();
  }

  final List<String> _lines;
  final List<String> _pool;
  final Random _random;

  final int candleMs;
  final int penaltyMs;
  final int framesPerLine;
  final int totalFrames;
  final int decoyCount;

  bool _lit = false;
  int _progress = 0;
  int _attempt = 1;
  int _candleLeftMs = 0;
  List<SpellItem> _shown = const [];
  List<String> _decoys = const [];

  /// True once the candle has been lit.
  bool get lit => _lit;

  /// Lights the candle: the timer may run from now on.
  void light() => _lit = true;

  /// Correct lines tapped so far (0..lines.length).
  int get progress => _progress;

  /// 1 for the first try, 2 for the second, and so on.
  int get attempt => _attempt;

  int get candleLeftMs => _candleLeftMs;

  /// Candle height as a fraction (1 = new candle, 0 = burnt out).
  double get candleFraction => _candleLeftMs / candleMs;

  /// The decoys picked for this attempt.
  List<String> get decoys => _decoys;

  /// Lines + decoys in shuffled order.
  List<SpellItem> get shown => _shown;

  bool get won => _progress >= _lines.length;
  bool get burnedOut => _lit && !won && _candleLeftMs <= 0;
  bool get running => _lit && !won && !burnedOut;

  /// 1-based frame of the crossroads_wake animation to show.
  int get frameIndex => (_progress * framesPerLine + 1).clamp(1, totalFrames);

  /// A plaque that is already used (flown up) stays hidden.
  bool isDone(int index) {
    final o = _shown[index].order;
    return o > 0 && o <= _progress;
  }

  SpellTap tap(int index) {
    if (!running || index < 0 || index >= _shown.length || isDone(index)) {
      return SpellTap.ignored;
    }
    if (_shown[index].order == _progress + 1) {
      _progress++;
      return SpellTap.correct;
    }
    _progress = max(0, _progress - 1);
    _candleLeftMs = max(0, _candleLeftMs - penaltyMs);
    return SpellTap.wrong;
  }

  /// Burns the candle. Does nothing once won or burnt out.
  void tick(int ms) {
    if (!running) return;
    _candleLeftMs = max(0, _candleLeftMs - ms);
  }

  /// New attempt: new decoy pair, new shuffle, new candle, progress 0.
  void restart() {
    _attempt++;
    _deal();
  }

  void _deal() {
    _progress = 0;
    _candleLeftMs = candleMs;
    final pool = List<String>.of(_pool)..shuffle(_random);
    _decoys = pool.take(decoyCount).toList();
    final items = <SpellItem>[
      for (var i = 0; i < _lines.length; i++) SpellItem(_lines[i], i + 1),
      for (final d in _decoys) SpellItem(d, 0),
    ]..shuffle(_random);
    _shown = List.unmodifiable(items);
  }
}
