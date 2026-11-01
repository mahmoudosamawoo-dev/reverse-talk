import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/strings.dart';
import '../models/phrases.dart';
import '../services/ad_config.dart';
import '../services/audio_engine.dart';
import '../services/monetization.dart';
import '../services/scoring_service.dart';
import '../services/share_service.dart';
import '../services/voice_effects.dart';
import '../services/stats.dart';
import '../theme/app_theme.dart';
import '../widgets/play_row.dart';
import '../widgets/record_button.dart';
import '../widgets/stage_indicator.dart';

enum Stage { record, imitate, result }

/// Why the last action failed. Shown in place, never as a fake result.
enum Problem { tooShort, micBusy, processFailed, playFailed, shareFailed }

/// What the player picked in the Pro sheet.
enum ProAction { buy, watchAd, restore, privacy }

/// The whole app: record -> listen to it reversed & copy it -> compare.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.engine,
    required this.sharer,
    required this.stats,
    required this.monetization,
    required this.now,
    required this.openSettings,
    required this.onToggleLanguage,
    this.random,
  });

  final AudioEngine engine;
  final Sharer sharer;
  final Stats stats;
  final Monetization monetization;
  final DateTime Function() now;
  final Future<void> Function() openSettings;
  final VoidCallback onToggleLanguage;
  final Random? random;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  static const minRecording = Duration(milliseconds: 700);
  static const recordButtonKey = ValueKey('record-button');

  AudioEngine get _engine => widget.engine;
  late final Random _random = widget.random ?? Random();

  Stage _stage = Stage.record;
  bool _recording = false;
  bool _starting = false;
  bool _busy = false;
  DateTime? _recordStart;
  Timer? _ticker;

  String? _phrase;
  String? _original;
  String? _reversed;
  String? _reconstructed;
  String? _playing;
  ScoreResult? _score;
  bool _newBest = false;
  double _speed = 1.0;
  Problem? _problem;
  final _shareKey = GlobalKey();
  String _packId = 'everyday';

  late bool _wasPro = widget.monetization.isPro;

  late final StreamSubscription<void> _finishedSub;

  @override
  void initState() {
    super.initState();
    _finishedSub = _engine.onPlaybackFinished.listen((_) {
      if (mounted) setState(() => _playing = null);
    });
    widget.monetization.addListener(_onMonetization);
  }

  void _onMonetization() {
    if (!mounted) return;
    final m = widget.monetization;
    if (m.isPro && !_wasPro) _toast(S.of(context).youArePro);
    _wasPro = m.isPro;
    setState(() {});
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _finishedSub.cancel();
    widget.monetization.removeListener(_onMonetization);
    _engine.stop();
    super.dispose();
  }

  // ---------------------------------------------------------------- actions

  Future<void> _reset() async {
    HapticFeedback.lightImpact();
    _ticker?.cancel();
    if (_recording) await _stopRecorder();
    await _engine.stop();
    if (!mounted) return;
    setState(() {
      _stage = Stage.record;
      _recording = _busy = _newBest = false;
      _phrase = _original = _reversed = _reconstructed = _playing = null;
      _score = null;
      _speed = 1.0;
      _problem = null;
    });
  }

  void _toggleLanguage() {
    HapticFeedback.selectionClick();
    // A suggested phrase belongs to the old language; drop it.
    setState(() => _phrase = null);
    widget.onToggleLanguage();
  }

  void _suggest(S s) {
    HapticFeedback.selectionClick();
    final list = _currentPack(s).phrases(arabic: s.ar);
    String next;
    do {
      next = list[_random.nextInt(list.length)];
    } while (next == _phrase && list.length > 1);
    setState(() => _phrase = next);
  }

  /// The chosen pack if it is still open in this language, else the free one.
  PhrasePack _currentPack(S s) {
    for (final p in packsFor(arabic: s.ar)) {
      if (p.id == _packId && widget.monetization.isUnlocked(p)) return p;
    }
    return PhrasePack.freeEverydayPack();
  }

  Future<void> _openPacks(S s) async {
    HapticFeedback.selectionClick();
    final picked = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _PackSheet(
        s: s,
        monetization: widget.monetization,
        currentId: _currentPack(s).id,
      ),
    );
    if (!mounted || picked == null) return;
    if (picked is PhrasePack) {
      if (widget.monetization.isUnlocked(picked)) {
        _usePack(s, picked);
      } else {
        await _openPro(s, pack: picked);
      }
    } else if (picked == ProAction.buy) {
      await _openPro(s);
    }
  }

  void _usePack(S s, PhrasePack pack) {
    setState(() {
      _packId = pack.id;
      _phrase = null;
    });
    _suggest(s);
  }

  Future<void> _openPro(S s, {PhrasePack? pack}) async {
    final m = widget.monetization;
    final action = await showModalBottomSheet<ProAction>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _ProSheet(s: s, monetization: m, pack: pack),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case ProAction.buy:
        if (!await m.buyPro() && mounted) _toast(s.storeUnavailable);
      case ProAction.watchAd:
        if (pack == null) return;
        await _engine.stop();
        final ok = await m.unlockWithAd(pack.id);
        if (!mounted) return;
        if (ok) {
          _usePack(s, pack);
          _toast(s.packUnlocked(pack.name(arabic: s.ar)));
        } else {
          _toast(s.noAdNow);
        }
      case ProAction.restore:
        await m.restore();
      case ProAction.privacy:
        await launchUrl(
          Uri.parse(Links.privacyPolicy),
          mode: LaunchMode.externalApplication,
        );
    }
  }

  /// Leaving a finished round is the only moment an interstitial may show.
  Future<void> _newRound() async {
    await _engine.stop();
    await widget.monetization.roundFinished();
    if (mounted) await _reset();
  }

  /// Pro: runs the player's original take through a voice effect and plays it.
  Future<void> _applyEffect(S s, Uint8List Function(Uint8List) effect) async {
    final original = _original;
    if (original == null || _recording || _busy) return;
    HapticFeedback.selectionClick();
    try {
      final wav = await File(original).readAsBytes();
      final effected = await compute(effect, wav);
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/effect_${DateTime.now().millisecondsSinceEpoch}.wav';
      await File(path).writeAsBytes(effected);
      if (!mounted) return;
      await _toggle(path);
    } catch (_) {
      if (mounted) setState(() => _problem = Problem.playFailed);
    }
  }

  /// Sends the reversed take so a friend has to guess what was said.
  Future<void> _sendRiddle(S s, BuildContext button) async {
    final reversed = _reversed;
    if (reversed == null) return;
    HapticFeedback.selectionClick();
    final box = button.findRenderObject() as RenderBox?;
    try {
      await widget.sharer.share(
        files: [reversed],
        text: s.riddleText(Links.store),
        origin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
    } catch (_) {
      if (mounted) setState(() => _problem = Problem.shareFailed);
    }
  }

  Future<void> _startRecording() async {
    if (_starting || _busy || _recording) return;
    _starting = true;
    try {
      if (!await _engine.hasPermission()) {
        if (mounted) _showMicOff();
        return;
      }
      await _engine.stop();
      if (!mounted) return;
      setState(() {
        _playing = null;
        _problem = null;
      });
      HapticFeedback.mediumImpact();
      // The cue completes before the mic opens, so it never lands in the take.
      await _engine.cue(Cue.start);
      await _engine.startRecording(_stage == Stage.record ? 'orig' : 'imit');
      _recordStart = widget.now();
      _ticker?.cancel();
      _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (mounted) setState(() {});
      });
      if (mounted) setState(() => _recording = true);
    } catch (_) {
      if (mounted) setState(() => _problem = Problem.micBusy);
    } finally {
      _starting = false;
    }
  }

  Future<String?> _stopRecorder() async {
    try {
      return await _engine.stopRecording();
    } catch (_) {
      return null;
    }
  }

  Future<void> _stopRecording() async {
    _ticker?.cancel();
    HapticFeedback.lightImpact();
    final elapsed = _elapsed;
    final path = await _stopRecorder();
    if (!mounted) return;
    setState(() => _recording = false);
    unawaited(_engine.cue(Cue.stop));

    if (path == null) {
      setState(() => _problem = Problem.processFailed);
      return;
    }
    if (elapsed < minRecording) {
      setState(() => _problem = Problem.tooShort);
      return;
    }

    setState(() => _busy = true);
    try {
      if (_stage == Stage.record) {
        final reversed = await _engine.reverse(path, 'rev');
        if (!mounted) return;
        setState(() {
          _original = path;
          _reversed = reversed;
          _stage = Stage.imitate;
        });
      } else {
        final reconstructed = await _engine.reverse(path, 'recon');
        final score = await _engine.score(_original!, reconstructed);
        final best = await widget.stats.record(score.percentage);
        if (!mounted) return;
        HapticFeedback.heavyImpact();
        unawaited(_engine.cue(Cue.success));
        setState(() {
          _reconstructed = reconstructed;
          _score = score;
          _newBest = best;
          _stage = Stage.result;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _problem = Problem.processFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle(String? path) async {
    if (path == null || _recording || _busy) return;
    HapticFeedback.selectionClick();
    if (_playing == path) {
      await _engine.stop();
      if (mounted) setState(() => _playing = null);
      return;
    }
    setState(() {
      _playing = path;
      _problem = null;
    });
    try {
      await _engine.play(path, speed: path == _reversed ? _speed : 1.0);
    } catch (_) {
      if (mounted) {
        setState(() {
          _playing = null;
          _problem = Problem.playFailed;
        });
      }
    }
  }

  Future<void> _toggleSpeed() async {
    HapticFeedback.selectionClick();
    setState(() => _speed = _speed == 1.0 ? 0.7 : 1.0);
    if (_playing == _reversed) await _engine.setSpeed(_speed);
  }

  Future<void> _share(S s) async {
    final score = _score;
    final original = _original;
    final copy = _reconstructed;
    if (score == null || original == null || copy == null) return;
    HapticFeedback.selectionClick();
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    try {
      await widget.sharer.share(
        files: [original, copy],
        text: s.shareText(score.percentage, _phrase),
        origin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
    } catch (_) {
      if (mounted) setState(() => _problem = Problem.shareFailed);
    }
  }

  void _showMicOff() {
    final s = S.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog.adaptive(
        title: Text(s.micOffTitle),
        content: Text(s.micOffBody),
        actions: [
          _dialogAction(ctx, s.notNow, () => Navigator.of(ctx).pop()),
          _dialogAction(ctx, s.openSettings, () {
            Navigator.of(ctx).pop();
            widget.openSettings();
          }, primary: true),
        ],
      ),
    );
  }

  Widget _dialogAction(
    BuildContext ctx,
    String label,
    VoidCallback onTap, {
    bool primary = false,
  }) {
    final platform = Theme.of(ctx).platform;
    if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
      return CupertinoDialogAction(
        isDefaultAction: primary,
        onPressed: onTap,
        child: Text(label),
      );
    }
    return TextButton(onPressed: onTap, child: Text(label));
  }

  // --------------------------------------------------------------------- UI

  Duration get _elapsed => _recordStart == null
      ? Duration.zero
      : widget.now().difference(_recordStart!);

  String get _clock {
    final s = _elapsed.inSeconds;
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  String _problemText(S s, Problem p) => switch (p) {
    Problem.tooShort => s.tooShort,
    Problem.micBusy => s.micBusy,
    Problem.processFailed => s.processFailed,
    Problem.playFailed => s.playFailed,
    Problem.shareFailed => s.shareFailed,
  };

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = S.of(context);
    final reduce = MediaQuery.of(context).disableAnimations;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            _header(p, s),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: AnimatedSwitcher(
                  duration: reduce
                      ? Duration.zero
                      : const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: _busy ? _processing(p) : _body(p, s),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(AppPalette p, S s) => Container(
    height: 56,
    padding: const EdgeInsetsDirectional.only(start: 24, end: 12),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: p.border)),
    ),
    child: Row(
      children: [
        Text(
          s.appName,
          style: TextStyle(
            color: p.text,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 12),
        StageIndicator(stage: _stage.index, label: s.stage(_stage.index, 3)),
        const Spacer(),
        if (_stage == Stage.record && !_recording)
          TextButton(
            onPressed: _busy ? null : _toggleLanguage,
            child: Text(s.otherLanguage),
          )
        else
          TextButton(onPressed: _reset, child: Text(s.startOver)),
      ],
    ),
  );

  Widget _processing(AppPalette p) => Center(
    key: const ValueKey('busy'),
    child: SizedBox(
      width: 24,
      height: 24,
      child: CircularProgressIndicator(strokeWidth: 1.5, color: p.ink),
    ),
  );

  Widget _body(AppPalette p, S s) => switch (_stage) {
    Stage.record => _recordStage(p, s),
    Stage.imitate => _imitateStage(p, s),
    Stage.result => _resultStage(p, s),
  };

  Widget _title(AppPalette p, String text, {Widget? sub}) => Column(
    children: [
      Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: p.text,
          fontSize: 28,
          fontWeight: FontWeight.w600,
          height: 1.25,
        ),
      ),
      if (sub != null) ...[const SizedBox(height: 8), sub],
    ],
  );

  Widget _notice(AppPalette p, S s) {
    final problem = _problem!;
    final retryable =
        problem == Problem.micBusy || problem == Problem.processFailed;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            _problemText(s, problem),
            textAlign: TextAlign.center,
            style: TextStyle(color: p.record, fontSize: 15),
          ),
        ),
        if (retryable)
          TextButton(onPressed: _startRecording, child: Text(s.retry)),
      ],
    );
  }

  Widget _recorder(AppPalette p, S s, {required String idle}) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        height: 34,
        child: Text(
          _recording ? _clock : '',
          textDirection: TextDirection.ltr,
          style: TextStyle(
            color: p.record,
            fontSize: 22,
            fontWeight: FontWeight.w500,
            fontFeatures: AppStyles.tabular,
          ),
        ),
      ),
      const SizedBox(height: 16),
      RecordButton(
        key: recordButtonKey,
        isRecording: _recording,
        label: _recording ? s.stop : idle,
        onTap: _recording ? _stopRecording : _startRecording,
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 48,
        child: Center(
          child: _problem != null
              ? _notice(p, s)
              : Text(
                  _recording ? s.tapToStop : idle,
                  style: TextStyle(color: p.textSecondary, fontSize: 15),
                ),
        ),
      ),
    ],
  );

  Widget _recordStage(AppPalette p, S s) {
    final phrase = _phrase;
    final rounds = widget.stats.rounds;
    return Column(
      key: const ValueKey('record'),
      children: [
        const Spacer(flex: 2),
        _title(
          p,
          phrase == null ? s.sayAnything : s.quote(phrase),
          sub: _recording
              ? SizedBox(
                  height: 44,
                  child: Center(
                    child: Text(
                      s.willReverse,
                      style: TextStyle(color: p.textSecondary, fontSize: 15),
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      FilledButton.tonal(
                        onPressed: () => _suggest(s),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.surface,
                          foregroundColor: p.text,
                          side: BorderSide(color: p.border),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        child: Text(phrase == null ? s.suggest : s.another),
                      ),
                      FilledButton.tonal(
                        key: const ValueKey('pack-button'),
                        onPressed: () => _openPacks(s),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.surface,
                          foregroundColor: p.text,
                          side: BorderSide(color: p.border),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.layers_outlined,
                              size: 18,
                              color: p.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(_currentPack(s).name(arabic: s.ar)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        const Spacer(flex: 2),
        _recorder(p, s, idle: s.record),
        SizedBox(
          height: 24,
          child: rounds == 0
              ? null
              : Text(
                  s.stats(rounds, widget.stats.best),
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: 13,
                    fontFeatures: AppStyles.tabular,
                  ),
                ),
        ),
        const Spacer(),
      ],
    );
  }

  Widget _imitateStage(AppPalette p, S s) => Column(
    key: const ValueKey('imitate'),
    children: [
      const SizedBox(height: 32),
      _title(
        p,
        s.listenAndCopy,
        sub: Text(
          s.passPhone,
          style: TextStyle(color: p.textSecondary, fontSize: 15),
        ),
      ),
      const SizedBox(height: 32),
      PlayRow(
        label: s.reversed,
        semanticLabel: _playing == _reversed && _playing != null
            ? s.pause(s.reversed)
            : s.play(s.reversed),
        emphasized: true,
        isPlaying: _playing != null && _playing == _reversed,
        onTap: () => _toggle(_reversed),
        trailing: _SpeedChip(
          speed: _speed,
          label: _speed == 1.0 ? s.normalSpeed : s.slow,
          onTap: _toggleSpeed,
        ),
      ),
      const SizedBox(height: 8),
      Builder(
        builder: (button) => TextButton.icon(
          onPressed: () => _sendRiddle(s, button),
          icon: const Icon(Icons.quiz_outlined, size: 18),
          label: Text(s.sendRiddle),
        ),
      ),
      const Spacer(),
      _recorder(p, s, idle: s.copy),
      const Spacer(),
    ],
  );

  Widget _resultStage(AppPalette p, S s) {
    final score = _score!;
    bool isPlaying(String? path) => path != null && _playing == path;
    final banner = widget.monetization.banner();
    return Column(
      key: const ValueKey('result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top of the screen, far from the buttons, to avoid accidental taps.
        if (banner != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Center(child: banner),
          ),
        const Spacer(),
        Semantics(
          label: s.match(score.percentage, score.grade),
          excludeSemantics: true,
          child: Column(
            children: [
              SizedBox(
                height: 36,
                child: _newBest
                    ? Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: p.record),
                          ),
                          child: Text(
                            s.newBest,
                            style: TextStyle(
                              color: p.record,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                    : null,
              ),
              Text(
                '${score.percentage}%',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: p.text,
                  fontSize: 88,
                  fontWeight: FontWeight.w600,
                  height: 1,
                  letterSpacing: -2.5,
                  fontFeatures: AppStyles.tabular,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                s.grade(score.grade),
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        PlayRow(
          label: s.original,
          semanticLabel: isPlaying(_original)
              ? s.pause(s.original)
              : s.play(s.original),
          isPlaying: isPlaying(_original),
          onTap: () => _toggle(_original),
        ),
        const SizedBox(height: 10),
        PlayRow(
          label: s.copyFlipped,
          semanticLabel: isPlaying(_reconstructed)
              ? s.pause(s.copyFlipped)
              : s.play(s.copyFlipped),
          isPlaying: isPlaying(_reconstructed),
          onTap: () => _toggle(_reconstructed),
        ),
        if (widget.monetization.isPro)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _EffectChip(
                  label: s.effectRobot,
                  onTap: () => _applyEffect(s, VoiceEffects.robot),
                ),
                _EffectChip(
                  label: s.effectChipmunk,
                  onTap: () => _applyEffect(s, VoiceEffects.chipmunk),
                ),
                _EffectChip(
                  label: s.effectDeep,
                  onTap: () => _applyEffect(s, VoiceEffects.deep),
                ),
                _EffectChip(
                  label: s.effectEcho,
                  onTap: () => _applyEffect(s, VoiceEffects.echo),
                ),
                _EffectChip(
                  label: s.effectSlowMo,
                  onTap: () => _applyEffect(s, VoiceEffects.slowMo),
                ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: InkWell(
                key: const ValueKey('effects-locked'),
                borderRadius: BorderRadius.circular(8),
                onTap: () => _openPro(s),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: p.record.withValues(alpha: 0.08),
                    border: Border.all(color: p.record.withValues(alpha: 0.3)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline, color: p.record, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        s.effects,
                        style: TextStyle(
                          color: p.record,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '(${s.goPro})',
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        SizedBox(
          height: 44,
          child: _problem == null ? null : Center(child: _notice(p, s)),
        ),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _newRound,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.ink,
                    foregroundColor: p.onInk,
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontFamily: AppStyles.fontFamily,
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  child: Text(s.newRound),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Semantics(
              button: true,
              label: s.share,
              excludeSemantics: true,
              child: SizedBox(
                key: _shareKey,
                width: 52,
                height: 52,
                child: OutlinedButton(
                  onPressed: () => _share(s),
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                    side: BorderSide(color: p.border),
                    foregroundColor: p.ink,
                  ),
                  child: const Icon(Icons.ios_share_rounded, size: 22),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SpeedChip extends StatelessWidget {
  const _SpeedChip({
    required this.speed,
    required this.label,
    required this.onTap,
  });

  final double speed;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final slow = speed != 1.0;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 52,
          height: 44,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: slow ? p.ink : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: slow ? p.ink : p.border),
              ),
              child: Text(
                slow ? '0.7×' : '1×',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: slow ? p.onInk : p.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  fontFeatures: AppStyles.tabular,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet to pick a phrase pack.
class _PackSheet extends StatelessWidget {
  const _PackSheet({
    required this.s,
    required this.monetization,
    required this.currentId,
  });

  final S s;
  final Monetization monetization;
  final String currentId;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final packs = packsFor(arabic: s.ar);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 20),
              child: Text(
                s.choosePack,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ...packs.map((pack) {
              final isActive = pack.id == currentId;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, pack),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: isActive ? p.record : p.border,
                      width: isActive ? 2 : 1,
                    ),
                    backgroundColor: isActive
                        ? p.record.withValues(alpha: 0.08)
                        : null,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              pack.name(arabic: s.ar),
                              style: TextStyle(
                                color: p.text,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (!monetization.isUnlocked(pack))
                            Icon(
                              Icons.lock_outline,
                              size: 16,
                              color: p.textSecondary,
                            ),
                          if (!monetization.isPro &&
                              monetization.unlockLeft(pack.id) != null)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 8,
                              ),
                              child: Icon(
                                Icons.hourglass_top,
                                size: 16,
                                color: p.record,
                              ),
                            ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          s.phraseCount(pack.phrases(arabic: s.ar).length),
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: OutlinedButton(
                onPressed: monetization.isPro
                    ? null
                    : () => Navigator.pop(context, ProAction.buy),
                child: Text(
                  monetization.isPro
                      ? s.youArePro
                      : s.buyPro(monetization.proPrice),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet with Pro perks, purchase, and account options.
class _ProSheet extends StatefulWidget {
  const _ProSheet({required this.s, required this.monetization, this.pack});

  final S s;
  final Monetization monetization;
  final PhrasePack? pack;

  @override
  State<_ProSheet> createState() => _ProSheetState();
}

class _ProSheetState extends State<_ProSheet> {
  late bool _isPro = widget.monetization.isPro;
  late String? _price = widget.monetization.proPrice;

  @override
  void initState() {
    super.initState();
    widget.monetization.addListener(_update);
  }

  void _update() => setState(() {
    _isPro = widget.monetization.isPro;
    _price = widget.monetization.proPrice;
  });

  @override
  void dispose() {
    widget.monetization.removeListener(_update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = widget.s;
    final pack = widget.pack;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 20),
              child: Column(
                children: [
                  Text(
                    s.goPro,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (!_isPro)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _price ?? '',
                        style: TextStyle(color: p.textSecondary, fontSize: 14),
                      ),
                    ),
                ],
              ),
            ),
            if (!_isPro) ...[
              _Perk(title: s.perkNoAds),
              _Perk(title: s.perkPacks),
              _Perk(title: s.perkEffects),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  s.perkOnce,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppPalette.of(context).textSecondary,
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, ProAction.buy),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.record,
                    foregroundColor: p.onInk,
                  ),
                  child: Text(s.buyPro(_price)),
                ),
              ),
            ],
            if (pack != null && !_isPro)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FilledButton.tonal(
                  onPressed: () => Navigator.pop(context, ProAction.watchAd),
                  child: Text(s.watchToUnlock),
                ),
              ),
            if (_isPro)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  s.youArePro,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.record,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            Divider(color: p.border),
            TextButton(
              onPressed: () => Navigator.pop(context, ProAction.restore),
              child: Text(s.restore),
            ),
            if (Links.privacyPolicy.isNotEmpty)
              TextButton(
                onPressed: () => Navigator.pop(context, ProAction.privacy),
                child: Text(s.privacy),
              ),
          ],
        ),
      ),
    );
  }
}

class _Perk extends StatelessWidget {
  const _Perk({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: p.record, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title, style: TextStyle(color: p.text, fontSize: 15)),
          ),
        ],
      ),
    );
  }
}

class _EffectChip extends StatelessWidget {
  const _EffectChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: p.surface,
          border: Border.all(color: p.border),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: p.text,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
