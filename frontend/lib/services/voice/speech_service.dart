abstract class SpeechService {
  Stream<String> listen({
    required String simulatedTranscript,
    Duration stepDelay = const Duration(milliseconds: 38),
  });
}
