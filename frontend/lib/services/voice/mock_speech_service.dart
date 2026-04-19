import 'dart:async';

import 'speech_service.dart';

class MockSpeechService implements SpeechService {
  @override
  Stream<String> listen({
    required String simulatedTranscript,
    Duration stepDelay = const Duration(milliseconds: 38),
  }) async* {
    var transcript = '';
    for (final rune in simulatedTranscript.runes) {
      transcript += String.fromCharCode(rune);
      yield transcript;
      await Future<void>.delayed(stepDelay);
    }
  }
}
