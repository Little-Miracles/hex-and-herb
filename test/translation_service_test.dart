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
}
