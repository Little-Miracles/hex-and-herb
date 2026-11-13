// Spec game-start, task 7.2: DialogueService lookup, fallback and loading.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/dialogue_service.dart';

import '../helpers/prop_test.dart';

const String _asset = 'assets/data/dialogue.json';

/// Serves [json] as dialogue.json (null = the file is missing).
void _serve(String? json) {
  rootBundle.evict(_asset);
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMessageHandler('flutter/assets', (ByteData? message) async {
    final key = utf8.decode(message!.buffer.asUint8List());
    if (key != _asset || json == null) return null;
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(json)));
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final service = DialogueService.instance;

  setUp(service.resetForTesting);
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null);
    rootBundle.evict(_asset);
    service.resetForTesting();
  });

  // Feature: game-start, Property 1: Dialogue lookup correctness
  // **Validates: Requirements 1.3, 5.3, 6.2, 6.3, 6.5, 7.3, 7.4, 8.2, 10.1**
  propTest('Property 1: get(key) returns the stored value', (random) {
    final g = Gen(random);
    final cache = <String, String>{};
    final count = g.intInRange(1, 8);
    for (var i = 0; i < count; i++) {
      cache['${g.word()}.${g.word()}'] = g.string();
    }
    service.setCacheForTesting(cache);
    for (final entry in cache.entries) {
      expect(service.get(entry.key), entry.value);
      // A stored value wins over any fallback.
      expect(service.get(entry.key, fallback: 'other'), entry.value);
    }
  });

  // Feature: game-start, Property 2: Dialogue fallback when a key is missing
  // **Validates: Requirement 10.2**
  // Updated by spec recipe-and-path-choice (Property 8, see
  // dialogue_fallback_prop_test.dart): a miss no longer shows the key itself
  // but the caller's English fallback, or '' when there is none.
  propTest('Property 2: a missing key gives the fallback, never the key',
      (random) {
    final g = Gen(random);
    final cache = <String, String>{
      for (var i = 0; i < g.intInRange(0, 5); i++) 'a.${g.word()}': g.string(),
    };
    final missing = 'missing.${g.word()}_${g.word()}';
    service.setCacheForTesting(cache);
    final fallback = g.sentence();
    expect(service.get(missing, fallback: fallback), fallback);
    expect(service.get(missing), '');
    expect(service.get(missing), isNot(missing));
  });

  test('before load() every lookup gives the fallback', () {
    expect(service.get('title.play_button', fallback: 'Play'), 'Play');
    expect(service.get('title.play_button'), '');
    expect(service.ready.value, isFalse);
  });

  test('load() reads the texts and marks the service ready', () async {
    _serve('{"title.play_button":"Play","voices":{"x":{"start":"y"}}}');
    await service.load();
    expect(service.get('title.play_button'), 'Play');
    // Objects such as "voices" are not texts.
    expect(service.get('voices'), '');
    expect(service.ready.value, isTrue);
  });

  test('malformed JSON sets an empty cache and the service is still ready',
      () async {
    _serve('{ this is not json');
    await service.load();
    expect(service.ready.value, isTrue);
    expect(service.get('title.play_button', fallback: 'Play'), 'Play');
    expect(service.get('title.play_button'), '');
  });

  test('a JSON root that is not an object sets an empty cache', () async {
    _serve('["a","b"]');
    await service.load();
    expect(service.ready.value, isTrue);
    expect(service.get('a'), '');
  });

  test('a missing dialogue.json falls back without throwing', () async {
    _serve(null);
    await service.load();
    expect(service.ready.value, isTrue);
    expect(service.get('title.play_button', fallback: 'Play'), 'Play');
  });

  test('load() is a no-op once the cache is filled', () async {
    service.setCacheForTesting({'k': 'v'});
    _serve('{"k":"changed"}');
    await service.load();
    expect(service.get('k'), 'v');
  });
}
