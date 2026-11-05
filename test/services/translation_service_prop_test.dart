// Property-based tests for TranslationService (task from "show more Kiro
// features"). They reuse the same fake-http-client approach as
// translation_service_test.dart: a subclass of http.BaseClient overrides
// send(), so no real network request is ever made and no extra package is
// needed.
//
// Random inputs come from the seeded Random handed to each iteration by
// propTest, so any failure is reproducible from the reported seed.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:hex_and_herb/services/translation_service.dart';

import '../helpers/prop_test.dart';

/// Fails the test if it is ever asked to send a request. Proves "no request"
/// claims (English identity).
class _NeverCalledClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    fail('No HTTP request should have been made.');
  }
}

/// Returns `["<q>"]` — echoes each requested paragraph back unchanged. Lets us
/// check structural properties (paragraph count/order) without caring about
/// the specific translation.
class _EchoClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final q = request.url.queryParameters['q'] ?? '';
    return _json([q], request);
  }
}

/// A fake translator that changes "every other word": words at odd indices are
/// replaced with a marker, words at even indices are kept. Used to prove the
/// brand token survives translation untouched even when neighbours change.
class _AlternatingWordClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final q = request.url.queryParameters['q'] ?? '';
    final words = q.split(' ');
    for (var i = 0; i < words.length; i++) {
      if (i.isOdd) words[i] = 'X${words[i]}X';
    }
    return _json([words.join(' ')], request);
  }
}

/// Returns a fixed raw body with status 200. For response-parsing properties.
class _FixedBodyClient extends http.BaseClient {
  _FixedBodyClient(this.body);
  final String body;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final bytes = utf8.encode(body);
    return http.StreamedResponse(
      Stream<List<int>>.value(bytes),
      200,
      request: request,
    );
  }
}

/// Simulates the three failure shapes: a thrown error, a timeout, or a non-200
/// status. Chosen per instance so a property can sweep all of them.
class _FailingClient extends http.BaseClient {
  _FailingClient(this.mode);

  /// 0 = throw, 1 = timeout, 2 = bad status.
  final int mode;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    switch (mode) {
      case 0:
        throw const _NetworkDown();
      case 1:
        throw TimeoutException('simulated timeout');
      default:
        final bytes = utf8.encode('["should be ignored"]');
        return http.StreamedResponse(
          Stream<List<int>>.value(bytes),
          500,
          request: request,
        );
    }
  }
}

class _NetworkDown implements Exception {
  const _NetworkDown();
}

http.StreamedResponse _json(Object body, http.BaseRequest request) {
  final bytes = utf8.encode(jsonEncode(body));
  return http.StreamedResponse(
    Stream<List<int>>.value(bytes),
    200,
    request: request,
  );
}

/// Splits on the same break pattern the service uses, to count paragraphs.
final RegExp _breakPattern = RegExp(r'[ \t]*\n[ \t\n]*');

void main() {
  final service = TranslationService.instance;

  setUp(() => service.resetForTesting());
  tearDown(() => service.resetForTesting());

  // Property: for any string, language "en" returns it unchanged and makes no
  // HTTP request. — Validates: requirement 6 (English is identity).
  propTest('English is identity and never calls the network', (random) async {
    final gen = Gen(random);
    service.clientFactory = () => _NeverCalledClient();

    final source = gen.string(maxLen: 40);

    expect(service.t(source, 'en'), source);
    expect(await service.translate(source, 'en'), source);
    // No translation stored → revision untouched.
    expect(service.revision.value, 0);
  });

  // Property: a string containing "Hex & Herb" at any position still contains
  // "Hex & Herb" verbatim after translation, even when neighbours change.
  // — Validates: requirement 6 (brand is never translated).
  propTest('brand "Hex & Herb" survives verbatim at any position',
      (random) async {
    final gen = Gen(random);
    service.clientFactory = () => _AlternatingWordClient();

    // Build a sentence of plain words, then splice the brand at a random slot.
    final wordCount = gen.intInRange(0, 5);
    final words = List.generate(wordCount, (_) => gen.word());
    final insertAt = gen.intInRange(0, words.length);
    words.insert(insertAt, 'Hex & Herb');
    final source = words.join(' ');

    final result = await service.translate(source, 'xx');

    // The brand is present exactly once more than any accidental partial, and
    // crucially appears verbatim.
    expect(result.contains('Hex & Herb'), isTrue,
        reason: 'source was: "$source" → result: "$result"');
  });

  // Property: for 1..8 paragraphs joined with "\n\n", the result has the same
  // number of paragraphs in the same order. — Validates: requirement 6
  // (paragraph breaks preserved).
  propTest('paragraph count and order are preserved', (random) async {
    final gen = Gen(random);
    service.clientFactory = () => _EchoClient();

    final count = gen.intInRange(1, 8);
    final paras = List.generate(count, (_) => gen.sentence());
    final source = paras.join('\n\n');

    final result = await service.translate(source, 'xx');

    final outParas = result.split(_breakPattern);
    expect(outParas.length, count);
    // Echo client returns each paragraph unchanged, so order is checkable.
    for (var i = 0; i < count; i++) {
      expect(outParas[i], paras[i]);
    }
  });

  // Property: an all-caps label comes back equal to its own upper-case form.
  // — Validates: requirement 6 (all-caps round trip).
  propTest('all-caps label stays all-caps', (random) async {
    final gen = Gen(random);
    service.clientFactory = () => _EchoClient();

    // A label of 1..4 uppercase words. Upper-casing is idempotent, so the
    // echoed result must equal its own upper-case form.
    final label =
        List.generate(gen.intInRange(1, 4), (_) => gen.word()).join(' ').toUpperCase();

    final result = await service.translate(label, 'xx');

    expect(result, result.toUpperCase());
  });

  // Property: for any string x, bodies ["x"] and [["x","en"]] both parse to x;
  // malformed bodies fall back to English and cache nothing.
  // — Validates: requirement 6 (response parsing).
  propTest('both response shapes parse; malformed falls back to English',
      (random) async {
    final gen = Gen(random);
    // Use a single word so there is exactly one paragraph / one request and
    // the parsed value is returned as-is (no casing surprises).
    final x = gen.word();

    // Shape 1: ["x"]
    service.resetForTesting();
    service.clientFactory = () => _FixedBodyClient(jsonEncode([x]));
    expect(await service.translate('source', 'xx'), x);

    // Shape 2: [["x","en"]]
    service.resetForTesting();
    service.clientFactory = () => _FixedBodyClient(jsonEncode([
          [x, 'en']
        ]));
    expect(await service.translate('source', 'xx'), x);

    // Malformed: a JSON object that matches neither shape.
    service.resetForTesting();
    const src = 'some source';
    service.clientFactory = () => _FixedBodyClient('{"unexpected": true}');
    expect(await service.translate(src, 'xx'), src);
    expect(service.revision.value, 0, reason: 'nothing should be cached');
    // A follow-up with a working client must actually fetch (proves no stale
    // cache entry was created by the malformed response).
    service.clientFactory = () => _FixedBodyClient(jsonEncode(['later']));
    expect(await service.translate(src, 'xx'), 'later');
  });

  // Property: for any input and any simulated failure (error, timeout, bad
  // status), translate() completes with a string and never throws.
  // — Validates: requirement 6 (never throws).
  propTest('translate never throws on any failure mode', (random) async {
    final gen = Gen(random);
    final mode = gen.intInRange(0, 2); // 0 throw, 1 timeout, 2 bad status
    service.clientFactory = () => _FailingClient(mode);

    final source = gen.string(maxLen: 40);
    final result = await service.translate(source, 'xx');

    // Always a string; on failure it is the English source, nothing cached.
    expect(result, isA<String>());
    expect(result, source);
    expect(service.revision.value, 0);
  });
}
