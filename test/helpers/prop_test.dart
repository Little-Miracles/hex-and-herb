// Tiny property-based testing helper for the project's tests.
//
// `propTest` runs the same body many times with a fresh seeded [Random] each
// iteration, so a failing run can always be reproduced. When an iteration
// fails, the error message names the iteration index and the exact seed used
// for that run, so you can rerun just that case.
//
// Deliberately minimal: only `dart:math` and `flutter_test`, no extra
// packages. The body may be synchronous or asynchronous (return a Future);
// both are awaited.

import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

/// This file is a shared helper, but it lives under `test/` with a
/// `_test.dart` suffix, so `flutter test` tries to run it as a suite. An empty
/// [main] lets it load cleanly (it registers no tests of its own); the real
/// tests `import` [propTest] and [Gen] from here.
void main() {}

/// Registers a `test` named [name] that runs [body] [iterations] times.
///
/// Iteration `i` (0-based) gets `Random(seed + i)`, so every run is
/// deterministic and each iteration is independent. If any iteration throws
/// (including a failed `expect`), the failure is rethrown with the iteration
/// index and the seed that reproduces it.
///
/// [body] may return `void` or a `Future`; asynchronous bodies are awaited
/// before the next iteration starts.
void propTest(
  String name,
  FutureOr<void> Function(Random random) body, {
  int iterations = 100,
  int seed = 42,
}) {
  test(name, () async {
    for (var i = 0; i < iterations; i++) {
      final iterationSeed = seed + i;
      try {
        await body(Random(iterationSeed));
      } catch (error, stack) {
        fail(
          'Property "$name" failed on iteration $i '
          '(reproduce with seed $iterationSeed, i.e. Random($iterationSeed)).\n'
          'Underlying failure: $error\n$stack',
        );
      }
    }
  });
}

/// A small kit of random generators built on a seeded [Random], shared by the
/// property tests. Everything here is pure given the same [Random] sequence,
/// so a reported seed reproduces the exact inputs.
class Gen {
  Gen(this.random);

  final Random random;

  /// A printable code unit in a mixed set: ASCII letters, digits, punctuation
  /// and spaces. Avoids control characters and newlines (paragraph breaks are
  /// generated explicitly where needed).
  String _char() {
    const pool =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,!?-';
    return pool[random.nextInt(pool.length)];
  }

  /// A random string of length 0..[maxLen] from the printable pool above.
  String string({int maxLen = 20}) {
    final len = random.nextInt(maxLen + 1);
    final buffer = StringBuffer();
    for (var i = 0; i < len; i++) {
      buffer.write(_char());
    }
    return buffer.toString();
  }

  /// A random non-empty single word (letters only), length 1..[maxLen].
  String word({int maxLen = 8}) {
    const letters = 'abcdefghijklmnopqrstuvwxyz';
    final len = 1 + random.nextInt(maxLen);
    final buffer = StringBuffer();
    for (var i = 0; i < len; i++) {
      buffer.write(letters[random.nextInt(letters.length)]);
    }
    return buffer.toString();
  }

  /// A random sentence of 1..[maxWords] words joined by single spaces.
  String sentence({int maxWords = 6}) {
    final count = 1 + random.nextInt(maxWords);
    return List.generate(count, (_) => word()).join(' ');
  }

  /// An integer in [min, max] inclusive.
  int intInRange(int min, int max) => min + random.nextInt(max - min + 1);

  /// A double in [min, max).
  double doubleInRange(double min, double max) =>
      min + random.nextDouble() * (max - min);

  /// A coin flip.
  bool boolean() => random.nextBool();

  /// Picks one element of [items].
  T pick<T>(List<T> items) => items[random.nextInt(items.length)];
}
