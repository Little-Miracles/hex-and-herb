/// What a tap did to the carried item.
enum CarryResult { picked, droppedOk, droppedRejected, putBack, ignored }

/// Tap fallback for a drag: tap an item to pick it up, then tap a target to
/// drop it there. A drag and a tap sequence both end in the same
/// `resolve(item, target)` call, so they give the same result. Pure Dart.
class TapCarry<I, T> {
  /// [resolve] does the real drop and returns true when the target accepts the
  /// item. [targetsFor] lists the targets to pulse for a picked item.
  TapCarry(this.resolve, {Iterable<T> Function(I item)? targetsFor})
      : _targetsFor = targetsFor;

  final bool Function(I item, T target) resolve;
  final Iterable<T> Function(I item)? _targetsFor;

  I? _picked;
  Set<T> _validTargets = <T>{};

  /// The item that is picked right now, or null.
  I? get picked => _picked;

  /// The targets that should pulse while an item is picked.
  Set<T> get validTargets => Set.unmodifiable(_validTargets);

  /// Tap on a draggable item.
  CarryResult tapItem(I item) {
    final current = _picked;
    if (current == null) {
      _picked = item;
      _validTargets = {...?_targetsFor?.call(item)};
      return CarryResult.picked;
    }
    if (current == item) {
      _clear();
      return CarryResult.putBack;
    }
    return CarryResult.ignored; // only one item is picked at a time
  }

  /// Tap on a target. Same result as dropping the picked item there; a
  /// rejected drop keeps the item picked.
  CarryResult tapTarget(T target) {
    final item = _picked;
    if (item == null) return CarryResult.ignored;
    if (resolve(item, target)) {
      _clear();
      return CarryResult.droppedOk;
    }
    return CarryResult.droppedRejected;
  }

  /// Tap on anything that is neither the picked item nor a target.
  CarryResult tapElsewhere() => CarryResult.ignored;

  /// A real drag of [item] onto [target]: the same call a tap sequence ends in.
  bool drop(I item, T target) => resolve(item, target);

  void _clear() {
    _picked = null;
    _validTargets = <T>{};
  }
}
