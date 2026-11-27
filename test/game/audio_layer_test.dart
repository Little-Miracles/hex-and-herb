// Spec points-balance / sounds (27 Nov): an effect on the layer plays on its
// own player and never stops the voice player, and a new voice never stops
// a layer effect. The audioplayers platform side is a fake that records
// every call with its player id.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/audio_service.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const MethodChannel _players = MethodChannel('xyz.luan/audioplayers');
const MethodChannel _global = MethodChannel('xyz.luan/audioplayers.global');
const MethodChannel _paths = MethodChannel('plugins.flutter.io/path_provider');

const String _voice = 'assets/audio/voice_wizard.mp3';
const String _effect = 'assets/audio/point_ting.mp3';

/// Calls that end or silence a player.
const Set<String> _stopping = {'stop', 'release', 'dispose', 'pause'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <({String method, String? id})>[];
  late Directory tmp;

  setUp(() {
    calls.clear();
    tmp = Directory.systemTemp.createTempSync('hex_audio_');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(_players, (call) async {
      final args = call.arguments;
      final id = args is Map ? args['playerId']?.toString() : null;
      calls.add((method: call.method, id: id));
      final events = 'xyz.luan/audioplayers/events/$id';
      if (call.method == 'create') {
        // The player's event stream: listen and cancel just succeed.
        m.setMockMethodCallHandler(MethodChannel(events), (_) async => null);
      }
      if (call.method.startsWith('setSource')) {
        // The platform says "prepared", as a real one does.
        Future<void>.delayed(Duration.zero, () {
          m.handlePlatformMessage(
              events,
              const StandardMethodCodec().encodeSuccessEnvelope(
                  {'event': 'audio.onPrepared', 'value': true}),
              (_) {});
        });
      }
      return 1;
    });
    m.setMockMethodCallHandler(_global, (call) async => 1);
    m.setMockMethodCallHandler(_paths, (call) async => tmp.path);
  });

  tearDown(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(_players, null);
    m.setMockMethodCallHandler(_global, null);
    m.setMockMethodCallHandler(_paths, null);
    tmp.deleteSync(recursive: true);
  });

  Future<AudioState> soundOn() async {
    SharedPreferences.setMockInitialValues({'sound_on': true});
    final s = AudioState();
    await s.init();
    return s;
  }

  /// The player that got a `resume` after [from] in [calls].
  String? resumedAfter(int from) => calls
      .skip(from)
      .firstWhere((c) => c.method == 'resume',
          orElse: () => (method: '', id: null))
      .id;

  test('an effect on the layer does not stop the voice, and back', () async {
    final audio = AudioService.instance..allowPlayback();
    final state = await soundOn();

    await audio.play(_voice, state);
    final voiceId = resumedAfter(0);
    expect(voiceId, isNotNull, reason: 'the voice reached the backend: $calls');

    final mark = calls.length;
    expect(await audio.playLayer(_effect, state), isTrue);
    final effectId = resumedAfter(mark);
    expect(effectId, isNotNull);
    expect(effectId, isNot(voiceId), reason: 'its own player');
    expect(
        calls
            .skip(mark)
            .where((c) => c.id == voiceId && _stopping.contains(c.method)),
        isEmpty,
        reason: 'the voice player was not touched');

    // A new voice replaces the old voice only, never the layer effect.
    final mark2 = calls.length;
    await audio.play(_voice, state);
    expect(
        calls
            .skip(mark2)
            .where((c) => c.id == effectId && _stopping.contains(c.method)),
        isEmpty);

    await audio.stopLayer();
    await audio.stop();
  });

  test('with the sound off the layer plays nothing', () async {
    SharedPreferences.setMockInitialValues({'sound_on': false});
    final off = AudioState();
    await off.init();
    AudioService.instance.allowPlayback();
    expect(await AudioService.instance.playLayer(_effect, off), isFalse);
    expect(calls, isEmpty);
  });
}
