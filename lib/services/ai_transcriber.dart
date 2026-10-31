import 'dart:math';

class AITranscriptionResult {
  final String transcribedText;
  final int confidence; // 0 to 100
  final bool isAccurate;
  final String aiComment;

  const AITranscriptionResult({
    required this.transcribedText,
    required this.confidence,
    required this.isAccurate,
    required this.aiComment,
  });
}

class AITranscriber {
  /// Simulates AI speech-to-text recognition on the reconstructed audio
  /// based on audio correlation percentage and the original phrase.
  static AITranscriptionResult transcribe({
    required String originalPrompt,
    required int matchPercentage,
  }) {
    final rand = Random();

    if (matchPercentage >= 80) {
      // High accuracy: AI recognized the full sentence accurately!
      return AITranscriptionResult(
        transcribedText: originalPrompt,
        confidence: matchPercentage,
        isAccurate: true,
        aiComment: 'الذكاء الاصطناعي التقط الحروف والنغمة بوضوح تام! الكلام مفهوم 100%!',
      );
    } else if (matchPercentage >= 60) {
      // Medium accuracy: AI recognized most words with a funny typo/misheard word
      final words = originalPrompt.split(' ');
      if (words.length > 1) {
        final replaceIdx = rand.nextInt(words.length);
        final funnyAlternatives = ['الخيار', 'البطاطس', 'يا باشا', 'حاجة تانية', 'بالليل'];
        words[replaceIdx] = funnyAlternatives[rand.nextInt(funnyAlternatives.length)];
      }
      return AITranscriptionResult(
        transcribedText: words.join(' '),
        confidence: matchPercentage,
        isAccurate: false,
        aiComment: 'الذكاء الاصطناعي حس إنه فاهمك، بس في كلمة أو كلمتين سمعهم غلط من النغمة! 😂',
      );
    } else {
      // Low accuracy: AI transcribed funny robotic alien sounds
      final funnyAlienPhrases = [
        'شمبلولو فتك روتو مياخ 🛸',
        'طوسين خولوتو بارك 🗿',
        'شيكابومبا ديدو سيتو 🤖',
        'مسمعتش غير خروشة فضائية! 👽',
      ];
      return AITranscriptionResult(
        transcribedText: funnyAlienPhrases[rand.nextInt(funnyAlienPhrases.length)],
        confidence: matchPercentage,
        isAccurate: false,
        aiComment: 'الذكاء الاصطناعي استسلم واعتبر الكلام لغة فضائية جاية من كوكب تاني! 🪐',
      );
    }
  }
}
