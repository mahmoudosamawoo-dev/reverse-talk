import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:reverse_talk/services/scoring_service.dart';

void main() {
  test('scoring: identical audio scores high', () {
    final bytes = Uint8List(44 + 8000);
    final bd = ByteData.sublistView(bytes);
    for (var i = 0; i < 4000; i++) {
      final val = ((i % 400) < 200 ? 8000 : -8000) * (i ~/ 400 + 1) ~/ 10;
      bd.setInt16(44 + i * 2, val, Endian.little);
    }
    final r = ScoringService.scoreBytes(bytes, bytes);
    expect(r.percentage, greaterThanOrEqualTo(90));
  });

  test('grade bands map', () {
    expect(ScoringService.gradeFor(90), Grade.genius);
    expect(ScoringService.gradeFor(75), Grade.great);
    expect(ScoringService.gradeFor(55), Grade.close);
    expect(ScoringService.gradeFor(40), Grade.far);
  });

  test('too-short audio rejected', () {
    expect(
      () => ScoringService.scoreBytes(Uint8List(40), Uint8List(44)),
      throwsFormatException,
    );
  });
}
