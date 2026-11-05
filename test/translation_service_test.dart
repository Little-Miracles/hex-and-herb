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
}
