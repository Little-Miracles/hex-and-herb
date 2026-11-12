import 'dart:math';

/// When the next bit of life happens in the hut: a random pause between
/// [minSec] and [maxSec] seconds (both included).
Duration lifePause(Random random, int minSec, int maxSec) {
  final lo = min(minSec, maxSec);
  final hi = max(minSec, maxSec);
  final ms = lo * 1000 + random.nextInt((hi - lo) * 1000 + 1);
  return Duration(milliseconds: ms);
}

enum LifeKind { peek, walk }

/// What happens next: a skeleton walk now and then (about one in four),
/// otherwise a peek. [peeks] is how many places there are to peek from.
class LifeStep {
  const LifeStep(this.kind, this.peekIndex);
  final LifeKind kind;
  final int peekIndex;
}

LifeStep nextLifeStep(Random random, int peeks) {
  if (peeks <= 0 || random.nextInt(4) == 0) {
    return const LifeStep(LifeKind.walk, 0);
  }
  return LifeStep(LifeKind.peek, random.nextInt(peeks));
}

/// How far a skeleton that peeks is out, 0 (hidden) to 1 (out): it slides out
/// in the first [slideMs], stays, and slides back in the last [slideMs].
double peekOut(int elapsedMs, int slideMs, int stayMs) {
  final total = slideMs * 2 + stayMs;
  if (elapsedMs <= 0 || elapsedMs >= total) return 0;
  if (elapsedMs < slideMs) return elapsedMs / slideMs;
  if (elapsedMs > slideMs + stayMs) return (total - elapsedMs) / slideMs;
  return 1;
}
