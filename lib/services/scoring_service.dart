import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

enum Grade { genius, great, close, far }

class ScoreResult {
  final int percentage;
  final Grade grade;
  const ScoreResult({required this.percentage, required this.grade});
}

/// Compares the loudness envelope and length of two 16-bit mono WAV files.
/// Throws instead of inventing a score when the audio can't be read.
class ScoringService {
  static const _buckets = 40;

  static Future<ScoreResult> calculateScore({
    required String originalPath,
    required String reconstructedPath,
  }) async {
    final a = await File(originalPath).readAsBytes();
    final b = await File(reconstructedPath).readAsBytes();
    return scoreBytes(a, b);
  }

  static ScoreResult scoreBytes(Uint8List original, Uint8List reconstructed) {
    final origEnv = _envelope(original);
    final reconEnv = _envelope(reconstructed);
    if (origEnv.isEmpty || reconEnv.isEmpty) {
      throw const FormatException('Recording too short to score');
    }

    final durationRatio = min(original.length, reconstructed.length) /
        max(original.length, reconstructed.length);
    final durationScore = (durationRatio * 100).clamp(0.0, 100.0);

    final corr = _correlation(origEnv, reconEnv);
    final envelopeScore = ((corr + 1) / 2 * 100).clamp(0.0, 100.0);

    final raw = envelopeScore * 0.65 + durationScore * 0.35;
    // Product choice: a gentle floor/boost keeps the party game encouraging.
    final pct = (raw * 0.85 + 15).clamp(25.0, 98.0).round();
    return ScoreResult(percentage: pct, grade: gradeFor(pct));
  }

  static Grade gradeFor(int pct) {
    if (pct >= 88) return Grade.genius;
    if (pct >= 70) return Grade.great;
    if (pct >= 50) return Grade.close;
    return Grade.far;
  }

  static List<double> _envelope(Uint8List wav) {
    if (wav.length <= 44) return const [];
    final data = ByteData.sublistView(wav);
    final totalSamples = (wav.length - 44) ~/ 2;
    if (totalSamples < _buckets) return const [];
    final perBucket = totalSamples ~/ _buckets;
    final out = <double>[];
    for (var b = 0; b < _buckets; b++) {
      var sum = 0.0;
      final start = 44 + b * perBucket * 2;
      for (var i = 0; i < perBucket; i++) {
        final idx = start + i * 2;
        if (idx + 1 < wav.length) {
          final s = data.getInt16(idx, Endian.little) / 32768.0;
          sum += s * s;
        }
      }
      out.add(sqrt(sum / perBucket));
    }
    return out;
  }

  static double _correlation(List<double> x, List<double> y) {
    final n = min(x.length, y.length);
    var sx = 0.0, sy = 0.0, sxy = 0.0, sx2 = 0.0, sy2 = 0.0;
    for (var i = 0; i < n; i++) {
      sx += x[i];
      sy += y[i];
      sxy += x[i] * y[i];
      sx2 += x[i] * x[i];
      sy2 += y[i] * y[i];
    }
    final den = sqrt((n * sx2 - sx * sx) * (n * sy2 - sy * sy));
    if (den == 0) return 0.5;
    return ((n * sxy - sx * sy) / den).clamp(-1.0, 1.0);
  }
}
