import 'package:shared_preferences/shared_preferences.dart';

/// Lifetime round count and best score, stored on the device only.
class Stats {
  Stats(this._prefs);

  final SharedPreferences _prefs;
  static const _roundsKey = 'rounds';
  static const _bestKey = 'best';

  int get rounds => _prefs.getInt(_roundsKey) ?? 0;
  int get best => _prefs.getInt(_bestKey) ?? 0;

  /// Records a finished round. Returns true when it beats an earlier best
  /// (the very first round never counts as a new best).
  Future<bool> record(int percentage) async {
    final hadRounds = rounds > 0;
    final isBest = percentage > best;
    await _prefs.setInt(_roundsKey, rounds + 1);
    if (isBest) await _prefs.setInt(_bestKey, percentage);
    return hadRounds && isBest;
  }
}
