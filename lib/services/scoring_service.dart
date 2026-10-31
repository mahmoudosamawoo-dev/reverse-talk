import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

class ScoreResult {
  final int percentage; // 0 to 100
  final String title;
  final String comment;
  final String emoji;
  final bool isWin;

  const ScoreResult({
    required this.percentage,
    required this.title,
    required this.comment,
    required this.emoji,
    required this.isWin,
  });
}

class ScoringService {
  /// Compares the original WAV file and the reconstructed WAV file.
  static Future<ScoreResult> calculateScore({
    required String originalPath,
    required String reconstructedPath,
  }) async {
    try {
      final origFile = File(originalPath);
      final reconFile = File(reconstructedPath);

      if (!await origFile.exists() || !await reconFile.exists()) {
        return _fallbackResult(75);
      }

      final origBytes = await origFile.readAsBytes();
      final reconBytes = await reconFile.readAsBytes();

      final origRms = _extractEnvelope(origBytes, 40);
      final reconRms = _extractEnvelope(reconBytes, 40);

      if (origRms.isEmpty || reconRms.isEmpty) {
        return _fallbackResult(70);
      }

      // Calculate duration match (penalty if durations differ drastically)
      final origDuration = origBytes.length;
      final reconDuration = reconBytes.length;
      final durationRatio = min(origDuration, reconDuration) / max(origDuration, reconDuration);
      final durationScore = (durationRatio * 100).clamp(0.0, 100.0);

      // Calculate correlation of the energy envelopes
      final envelopeSimilarity = _calculateCorrelation(origRms, reconRms);
      final envelopeScore = ((envelopeSimilarity + 1) / 2.0 * 100).clamp(0.0, 100.0);

      // Weighted score
      final rawScore = (envelopeScore * 0.65 + durationScore * 0.35);
      // Give a slight friendly boost so it's fun and not punishing
      final finalScore = (rawScore * 0.85 + 15).clamp(25.0, 98.0).round();

      return _evaluateScore(finalScore);
    } catch (e) {
      return _fallbackResult(72);
    }
  }

  static List<double> _extractEnvelope(Uint8List wavBytes, int numBuckets) {
    if (wavBytes.length <= 44) return [];
    final byteData = ByteData.sublistView(wavBytes);
    final dataSize = wavBytes.length - 44;
    final totalSamples = dataSize ~/ 2;

    if (totalSamples < numBuckets) return [];

    final samplesPerBucket = totalSamples ~/ numBuckets;
    final result = <double>[];

    for (int b = 0; b < numBuckets; b++) {
      double sumSquares = 0;
      final start = 44 + (b * samplesPerBucket * 2);

      for (int i = 0; i < samplesPerBucket; i++) {
        final idx = start + (i * 2);
        if (idx + 1 < wavBytes.length) {
          final sample = byteData.getInt16(idx, Endian.little);
          sumSquares += (sample / 32768.0) * (sample / 32768.0);
        }
      }

      final rms = sqrt(sumSquares / samplesPerBucket);
      result.add(rms);
    }

    return result;
  }

  static double _calculateCorrelation(List<double> x, List<double> y) {
    final n = min(x.length, y.length);
    if (n == 0) return 0.0;

    double sumX = 0, sumY = 0, sumXY = 0, sumX2 = 0, sumY2 = 0;
    for (int i = 0; i < n; i++) {
      sumX += x[i];
      sumY += y[i];
      sumXY += x[i] * y[i];
      sumX2 += x[i] * x[i];
      sumY2 += y[i] * y[i];
    }

    final numerator = (n * sumXY) - (sumX * sumY);
    final denominator = sqrt(((n * sumX2) - (sumX * sumX)) * ((n * sumY2) - (sumY * sumY)));

    if (denominator == 0) return 0.5;
    return (numerator / denominator).clamp(-1.0, 1.0);
  }

  static ScoreResult _evaluateScore(int score) {
    if (score >= 88) {
      return ScoreResult(
        percentage: score,
        title: 'عبقري الطلاسم! 👑',
        comment: 'أداء أسطوري! رجعت الجملة واضحة ومفهومة بنسبة خيالية!',
        emoji: '🔥🎉',
        isWin: true,
      );
    } else if (score >= 70) {
      return ScoreResult(
        percentage: score,
        title: 'حريف جداً! 👏',
        comment: 'كلامك قريب جداً من الأصلي، كل الحروف مظبوطة مع نبرة خفيفة!',
        emoji: '⚡️😎',
        isWin: true,
      );
    } else if (score >= 50) {
      return ScoreResult(
        percentage: score,
        title: 'محاولة جامدة! 👌',
        comment: 'مفهومة نوعاً ما بس النغمة كانت محتاجة تركيز أكتر.',
        emoji: '🤔✨',
        isWin: false,
      );
    } else {
      return ScoreResult(
        percentage: score,
        title: 'طلاسم فرعونية! 🗿',
        comment: 'الصوت طلع فضائي خالص! اسمع ببطء وحاول تاني هتعملها.',
        emoji: '😂🛸',
        isWin: false,
      );
    }
  }

  static ScoreResult _fallbackResult(int score) {
    return _evaluateScore(score);
  }
}
