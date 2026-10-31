import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../services/audio_manager.dart';
import '../theme/app_theme.dart';
import 'waveform_visualizer.dart';

class AudioPlayerCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final String audioPath;
  final Color accentColor;
  final IconData leadingIcon;
  final bool showSpeedControls;
  final VoidCallback? onPlayStarted;

  const AudioPlayerCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.audioPath,
    this.accentColor = AppColors.primary,
    this.leadingIcon = Icons.graphic_eq_rounded,
    this.showSpeedControls = true,
    this.onPlayStarted,
  });

  @override
  State<AudioPlayerCard> createState() => _AudioPlayerCardState();
}

class _AudioPlayerCardState extends State<AudioPlayerCard> {
  final AudioManager _audio = AudioManager();
  PlayerState _playerState = PlayerState.stopped;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  double _speed = 1.0;

  StreamSubscription? _stateSub;
  StreamSubscription? _posSub;
  StreamSubscription? _durSub;

  bool _isThisPlaying = false;

  @override
  void initState() {
    super.initState();
    _listenPlayer();
  }

  void _listenPlayer() {
    _stateSub = _audio.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _playerState = state;
          if (state == PlayerState.stopped || state == PlayerState.completed) {
            _isThisPlaying = false;
            _position = Duration.zero;
          }
        });
      }
    });

    _posSub = _audio.onPositionChanged.listen((pos) {
      if (mounted && _isThisPlaying) {
        setState(() => _position = pos);
      }
    });

    _durSub = _audio.onDurationChanged.listen((dur) {
      if (mounted && _isThisPlaying) {
        setState(() => _duration = dur);
      }
    });
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_isThisPlaying && _playerState == PlayerState.playing) {
      await _audio.pause();
      setState(() => _playerState = PlayerState.paused);
    } else if (_isThisPlaying && _playerState == PlayerState.paused) {
      await _audio.resume();
      setState(() => _playerState = PlayerState.playing);
    } else {
      widget.onPlayStarted?.call();
      setState(() {
        _isThisPlaying = true;
        _playerState = PlayerState.playing;
      });
      await _audio.playFile(widget.audioPath, speed: _speed);
    }
  }

  Future<void> _changeSpeed(double speed) async {
    setState(() => _speed = speed);
    if (_isThisPlaying) {
      await _audio.setSpeed(speed);
    }
  }

  Future<void> _shareAudio() async {
    try {
      await Share.shareXFiles(
        [XFile(widget.audioPath)],
        text: 'استمع للتحدي الصوتي في تطبيق بالعكس! 🎙️🔄',
      );
    } catch (_) {}
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = _isThisPlaying && _playerState == PlayerState.playing;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(16),
      decoration: AppStyles.clayCard(
        bgColor: Colors.white,
        borderColor: isPlaying ? widget.accentColor : AppColors.borderClay,
        borderWidth: isPlaying ? 2.5 : 2.0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header info
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: widget.accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: widget.accentColor.withValues(alpha: 0.4),
                    width: 1.5,
                  ),
                ),
                child: Icon(widget.leadingIcon, color: widget.accentColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.share_rounded, color: AppColors.textSecondary, size: 20),
                tooltip: 'مشاركة المقطع',
                onPressed: _shareAudio,
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Waveform
          WaveformVisualizer(
            isRecording: false,
            isPlaying: isPlaying,
            primaryColor: widget.accentColor,
            secondaryColor: widget.accentColor.withValues(alpha: 0.7),
            height: 42,
          ),

          const SizedBox(height: 4),

          // Slider & Timers
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4.0,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: widget.accentColor,
              inactiveTrackColor: AppColors.borderClay,
              thumbColor: widget.accentColor,
            ),
            child: Slider(
              value: _position.inMilliseconds.toDouble().clamp(
                    0.0,
                    _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0,
                  ),
              max: _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0,
              onChanged: (val) {
                if (_isThisPlaying) {
                  _audio.seek(Duration(milliseconds: val.toInt()));
                }
              },
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(_position),
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.bold),
                ),
                Text(
                  _formatDuration(_duration),
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Controls (Play Button & Speed)
          Row(
            children: [
              // Speed choices
              if (widget.showSpeedControls)
                Expanded(
                  child: Row(
                    children: [0.5, 0.75, 1.0].map((s) {
                      final isSelected = _speed == s;
                      return GestureDetector(
                        onTap: () => _changeSpeed(s),
                        child: Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: isSelected ? widget.accentColor : AppColors.bgCardSubtle,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? widget.accentColor : AppColors.borderClay,
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            '${s}x',
                            style: TextStyle(
                              color: isSelected ? Colors.white : AppColors.textPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                )
              else
                const Spacer(),

              // Play Button (Chunky Playful Style)
              GestureDetector(
                onTap: _togglePlay,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                  decoration: BoxDecoration(
                    color: widget.accentColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: widget.accentColor.withValues(alpha: 0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: 5),
                      Text(
                        isPlaying ? 'إيقاف' : 'تشغيل',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
