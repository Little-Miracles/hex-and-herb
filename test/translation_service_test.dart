// Unit tests for TranslationService response parsing (task 4.2).
//
// A lightweight fake http.Client is injected via clientFactory so no real
// network request is made. We extend http.BaseClient and override send(),
// which gives us a working get()/close() without any extra packages.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:hex_and_herb/services/translation_service.dart';

/// Fake client that returns a fixed body with status 200 for every request.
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

/// Fake client that fails the test if it is ever asked to send a request.
/// Used to prove the service issues no HTTP request for English.
class _NeverCalledClient extends http.BaseClient {
  bool wasCalled = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    wasCalled = true;
    fail('No HTTP request should be made for English.');
  }
}

/// Fake client whose send() always throws, simulating an offline/error path.
class _ThrowingClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw const SocketExceptionLike('network down');
  }
}

/// Fake client whose send() throws a TimeoutException, simulating the request
/// exceeding the service's own timeout (done deterministically and fast).
class _TimeoutClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw TimeoutException('simulated timeout');
  }
}

/// A tiny exception type standing in for a network failure, so the test does
/// not need to import dart:io (which is unavailable on the web target).
class SocketExceptionLike implements Exception {
  const SocketExceptionLike(this.message);
  final String message;

  @override
  String toString() => 'SocketExceptionLike: $message';
}

/// Fake "echoing/translating" client. It reads the `q` query parameter (the
/// single paragraph the service asked to translate) and returns a body of the
/// form `["<transformed q>"]`. The transform reverses the paragraph's
/// characters: deterministic, order-sensitive, and unique per paragraph, so
/// the test can prove each paragraph was translated on its own yet reassembled
/// in the same order. Every requested `q` is recorded in [requestedParas].
class _EchoReversingClient extends http.BaseClient {
  final List<String> requestedParas = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final q = request.url.queryParameters['q'] ?? '';
    requestedParas.add(q);
    final transformed = _reverse(q);
    final body = jsonEncode([transformed]);
    final bytes = utf8.encode(body);
    return http.StreamedResponse(
      Stream<List<int>>.value(bytes),
      200,
      request: request,
    );
  }
}

/// Reverses the characters of [s] (by rune so it stays correct for any text).
String _reverse(String s) =>
    String.fromCharCodes(s.runes.toList().reversed);

/// Fake "translating" client that records each requested `q` and returns a
/// body `["<translated q>"]`. It maps known English words to a fake language
/// while passing anything else (including the brand token) through untouched,
/// proving the token is what gets sent and that it survives translation.
class _WordMappingClient extends http.BaseClient {
  final List<String> requestedParas = [];

  static const Map<String, String> _dict = {
    'Academy': 'Akademia',
    'of': 'Magii',
    'Magic': 'Klatw',
  };

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final q = request.url.queryParameters['q'] ?? '';
    requestedParas.add(q);
    final translated = q
        .split(' ')
        .map((w) => _dict[w] ?? w)
        .join(' ');
    final body = jsonEncode([translated]);
    final bytes = utf8.encode(body);
    return http.StreamedResponse(
      Stream<List<int>>.value(bytes),
      200,
      request: request,
    );
  }
}

/// Fails the first request, answers every later one with `["translated"]`.
class _FailsOnceClient extends http.BaseClient {
  int calls = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    calls++;
    if (calls == 1) throw const SocketExceptionLike('network hiccup');
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode('["translated"]')),
      200,
      request: request,
    );
  }
}

void main() {
  final service = TranslationService.instance;

  setUp(() => service.resetForTesting());
  tearDown(() => service.resetForTesting());

  group('TranslationService response parsing', () {
    test('body ["translation"] resolves to "translation"', () async {
      service.clientFactory = () => _FixedBodyClient('["translation"]');

      final result = await service.translate('source text', 'xx');

      expect(result, 'translation');
    });

    test('body [["translation","en"]] resolves to "translation"', () async {
      service.clientFactory = () => _FixedBodyClient('[["translation","en"]]');

      final result = await service.translate('source text', 'xx');

      expect(result, 'translation');
    });

    test('malformed body yields English and caches nothing', () async {
      // A valid JSON object that does not match either expected list shape.
      service.clientFactory = () => _FixedBodyClient('{"bad":true}');

      const source = 'source text';
      final result = await service.translate(source, 'xx');

      // English source returned unchanged.
      expect(result, source);
      // Nothing was stored, so no revision bump happened.
      expect(service.revision.value, 0);

      // Prove nothing is cached for this source/lang pair: a follow-up fetch
      // with a working client must actually request and return a translation
      // rather than surfacing a stale cached value.
      service.clientFactory = () => _FixedBodyClient('["translated"]');
      final retried = await service.translate(source, 'xx');
      expect(retried, 'translated');
    });
  });

  group('English + offline/error fallback', () {
    test('English returns the source unchanged and makes no HTTP request',
        () async {
      final client = _NeverCalledClient();
      service.clientFactory = () => client;

      const source = 'some text';

      // Both the sync and async forms return the source unchanged for English.
      expect(service.t(source, 'en'), source);
      expect(await service.translate(source, 'en'), source);

      // The fake client was never asked to send anything, and no translation
      // was stored (so no revision bump happened).
      expect(client.wasCalled, isFalse);
      expect(service.revision.value, 0);
    });

    test('a thrown error resolves to the English source and never throws',
        () async {
      service.clientFactory = () => _ThrowingClient();

      const source = 'some text';
      final result = await service.translate(source, 'xx');

      // The English source is returned despite the network error.
      expect(result, source);
      // Nothing was stored and no revision bump happened.
      expect(service.revision.value, 0);
      expect(service.t(source, 'xx'), source);
    });

    test('a timeout resolves to the English source and never throws', () async {
      // Throwing a TimeoutException exercises the same catch path the real 6s
      // timeout would hit, but deterministically and instantly.
      service.clientFactory = () => _TimeoutClient();

      const source = 'some text';
      final result = await service.translate(source, 'xx');

      expect(result, source);
      expect(service.revision.value, 0);
      expect(service.t(source, 'xx'), source);
    });
  });

  group('brand protection', () {
    test('keeps "Hex & Herb" verbatim inside a longer translated string',
        () async {
      final client = _WordMappingClient();
      service.clientFactory = () => client;

      const source = 'Hex & Herb Academy of Magic';
      final result = await service.translate(source, 'xx');

      // The brand was tokenized before being sent: the request carries the
      // token and never the literal brand.
      expect(client.requestedParas, hasLength(1));
      final sent = client.requestedParas.single;
      expect(sent.contains('HXHB1'), isTrue);
      expect(sent.contains('Hex & Herb'), isFalse);

      // The brand is restored verbatim while the rest is translated.
      expect(result.contains('Hex & Herb'), isTrue);
      expect(result, 'Hex & Herb Akademia Magii Klatw');
    });
  });

  group('paragraph-break preservation', () {
    // Two differing separators prove byte-for-byte preservation and order: a
    // plain blank line "\n\n" and a loosely padded break " \n \n ". The first
    // paragraph begins and ends with a lowercase letter, so reversing it still
    // starts with a lowercase letter and the service's first-letter-case match
    // is a no-op, keeping the assertions exact.
    const para0 = 'first paragraph here';
    const para1 = 'Second paragraph.';
    const para2 = 'third one';
    const sep01 = '\n\n';
    const sep12 = ' \n \n ';
    const source = '$para0$sep01$para1$sep12$para2';

    test('splits into one request per paragraph and asks for each verbatim',
        () async {
      final client = _EchoReversingClient();
      service.clientFactory = () => client;

      await service.translate(source, 'xx');

      // One request per paragraph, in input order, each the raw paragraph text
      // (no separators carried into the request).
      expect(client.requestedParas, [para0, para1, para2]);
    });

    test('recombines translated paragraphs with the exact original breaks',
        () async {
      service.clientFactory = () => _EchoReversingClient();

      final result = await service.translate(source, 'xx');

      // Each paragraph is independently translated (reversed) and reassembled
      // in the same order with the same separators, byte-for-byte.
      final expected =
          '${_reverse(para0)}$sep01${_reverse(para1)}$sep12${_reverse(para2)}';
      expect(result, expected);
    });

    test('result has the same paragraph count and ordered translations',
        () async {
      service.clientFactory = () => _EchoReversingClient();

      final result = await service.translate(source, 'xx');

      // Split input and output on the same break pattern (runs of newlines with
      // any surrounding spaces/tabs) and compare structure.
      final breakPattern = RegExp(r'[ \t]*\n[ \t\n]*');
      final inputParas = source.split(breakPattern);
      final outputParas = result.split(breakPattern);

      // 1. Same number of paragraphs in and out.
      expect(outputParas.length, inputParas.length);
      expect(outputParas.length, 3);

      // 2. The original break sequence is preserved, in order, in the result.
      expect(result.contains(sep01), isTrue);
      expect(result.contains(sep12), isTrue);
      expect(result.indexOf(sep01), lessThan(result.indexOf(sep12)));

      // 3. Each output paragraph is the translation of the input paragraph at
      //    the same index (order preserved).
      for (var i = 0; i < inputParas.length; i++) {
        expect(outputParas[i], _reverse(inputParas[i]));
      }
    });
  });

  group('TranslationService retry', () {
    testWidgets(
        'first request fails, the retry after 2 s succeeds: cached, revision up',
        (tester) async {
      final client = _FailsOnceClient();
      service.clientFactory = () => client;
      expect(service.t('hello there', 'xx'), 'hello there');
      await tester.pump(const Duration(milliseconds: 100));
      expect(client.calls, 1);
      expect(service.revision.value, 0);
      await tester.pump(const Duration(seconds: 3));
      expect(client.calls, 2);
      expect(service.revision.value, greaterThan(0));
      expect(service.t('hello there', 'xx'), 'translated');
      expect(client.calls, 2, reason: 'served from the cache');
    });
  });
}
