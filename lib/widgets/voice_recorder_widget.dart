import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../services/voice_service.dart';
import '../theme/app_design.dart';

/// Interactive Voice Recorder section for creating/editing reminders.
///
/// Supports:
/// - Start/Stop recording
/// - Play/Stop preview
/// - Delete recording
/// - Re-record
class VoiceRecorderWidget extends StatefulWidget {
  const VoiceRecorderWidget({
    super.key,
    this.initialPath,
    required this.onChanged,
  });

  /// Existing recording file path if editing a reminder.
  final String? initialPath;

  /// Callback when voice recording path changes (path or null).
  final ValueChanged<String?> onChanged;

  @override
  State<VoiceRecorderWidget> createState() => _VoiceRecorderWidgetState();
}

class _VoiceRecorderWidgetState extends State<VoiceRecorderWidget> {
  String? _recordingPath;
  bool _isRecording = false;
  bool _isPlaying = false;
  int _recordSeconds = 0;
  Timer? _timer;
  StreamSubscription<PlayerState>? _playerSub;

  @override
  void initState() {
    super.initState();
    _recordingPath = widget.initialPath;
    _verifyExistingFile();
  }

  @override
  void didUpdateWidget(covariant VoiceRecorderWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialPath != oldWidget.initialPath) {
      _recordingPath = widget.initialPath;
      _verifyExistingFile();
    }
  }

  Future<void> _verifyExistingFile() async {
    if (_recordingPath != null) {
      final file = File(_recordingPath!);
      if (!await file.exists()) {
        if (mounted) {
          setState(() {
            _recordingPath = null;
          });
          widget.onChanged(null);
        }
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _playerSub?.cancel();
    VoiceService.instance.stopPreview();
    super.dispose();
  }

  void _startTimer() {
    _recordSeconds = 0;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _recordSeconds++;
        });
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  String get _formattedDuration {
    final mins = (_recordSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_recordSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _handleStartRecord() async {
    // If preview is playing, stop it
    await _stopPreview();

    final path = await VoiceService.instance.startRecording();
    if (path == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Microphone permission required to record audio.'),
            duration: Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    if (mounted) {
      setState(() {
        _recordingPath = path;
        _isRecording = true;
      });
      _startTimer();
    }
  }

  Future<void> _handleStopRecord() async {
    _stopTimer();
    final path = await VoiceService.instance.stopRecording();
    if (mounted) {
      setState(() {
        _isRecording = false;
        if (path != null) {
          _recordingPath = path;
        }
      });
      widget.onChanged(_recordingPath);
    }
  }

  Future<void> _handlePlayPreview() async {
    if (_recordingPath == null) return;

    final file = File(_recordingPath!);
    if (!await file.exists()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Voice recording file missing.')),
        );
        setState(() {
          _recordingPath = null;
        });
        widget.onChanged(null);
      }
      return;
    }

    final stream = await VoiceService.instance.playPreview(_recordingPath!);
    if (stream == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to play preview.')),
        );
      }
      return;
    }

    _playerSub?.cancel();
    setState(() => _isPlaying = true);

    _playerSub = stream.listen((state) {
      if (state.processingState == ProcessingState.completed ||
          !state.playing) {
        if (mounted) {
          setState(() => _isPlaying = false);
        }
      }
    });
  }

  Future<void> _stopPreview() async {
    await VoiceService.instance.stopPreview();
    _playerSub?.cancel();
    if (mounted) {
      setState(() => _isPlaying = false);
    }
  }

  Future<void> _handleDelete() async {
    await _stopPreview();
    if (_recordingPath != null) {
      await VoiceService.instance.deleteRecording(_recordingPath!);
    }
    if (mounted) {
      setState(() {
        _recordingPath = null;
        _isRecording = false;
        _isPlaying = false;
      });
      widget.onChanged(null);
    }
  }

  Future<void> _handleReRecord() async {
    await _handleDelete();
    await _handleStartRecord();
  }

  @override
  Widget build(BuildContext context) {
    final hasRecording = _recordingPath != null && !_isRecording;

    return Container(
      padding: const EdgeInsets.all(AppDesign.spaceMd),
      decoration: BoxDecoration(
        color: AppDesign.card,
        borderRadius: BorderRadius.circular(AppDesign.radiusLg),
        border: Border.all(
          color: _isRecording
              ? Colors.redAccent.withValues(alpha: 0.6)
              : AppDesign.divider,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Voice Note',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppDesign.spaceSm),

          if (_isRecording) ...[
            // Recording State UI
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(
                    color: Colors.redAccent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppDesign.spaceSm),
                Text(
                  'Recording... $_formattedDuration',
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: _handleStopRecord,
                  icon: const Icon(Icons.stop, size: 18, color: Colors.white),
                  label: const Text('Stop'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppDesign.radiusFull),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDesign.spaceMd,
                      vertical: AppDesign.spaceXs,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (hasRecording) ...[
            // Recorded State UI
            Row(
              children: [
                GestureDetector(
                  onTap: _isPlaying ? _stopPreview : _handlePlayPreview,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppDesign.accent,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppDesign.accent.withValues(alpha: 0.4),
                          blurRadius: 8,
                        )
                      ],
                    ),
                    child: Icon(
                      _isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: AppDesign.spaceMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isPlaying ? 'Playing Preview...' : 'Voice Note Saved',
                        style: TextStyle(
                          color: _isPlaying
                              ? AppDesign.accentLight
                              : Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Will play automatically when answered',
                        style: TextStyle(
                          color: AppDesign.onSurfaceMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _handleReRecord,
                  icon: const Icon(Icons.mic_none, color: AppDesign.accentLight),
                  tooltip: 'Re-record',
                ),
                IconButton(
                  onPressed: _handleDelete,
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  tooltip: 'Delete recording',
                ),
              ],
            ),
          ] else ...[
            // Idle State UI (No recording)
            Row(
              children: [
                const Icon(
                  Icons.mic_none_rounded,
                  color: AppDesign.onSurfaceMuted,
                  size: 24,
                ),
                const SizedBox(width: AppDesign.spaceSm),
                const Expanded(
                  child: Text(
                    'Record a spoken reminder',
                    style: TextStyle(
                      color: AppDesign.onSurfaceMuted,
                      fontSize: 14,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _handleStartRecord,
                  icon: const Icon(Icons.mic, size: 18, color: Colors.white),
                  label: const Text('Record'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppDesign.radiusFull),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDesign.spaceMd,
                      vertical: AppDesign.spaceXs,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
