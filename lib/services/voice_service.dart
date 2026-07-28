import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

/// Helper service managing voice recording, preview playback,
/// and alarm voice playback using `record` and `just_audio`.
class VoiceService {
  VoiceService._();
  static final VoiceService instance = VoiceService._();

  AudioRecorder? _recorder;
  AudioPlayer? _previewPlayer;
  AudioPlayer? _alarmPlayer;

  bool _isRecording = false;
  bool get isRecording => _isRecording;

  /// Requests microphone permission only when starting recording.
  /// Returns `true` if granted, `false` if denied or permanently denied.
  Future<bool> requestMicrophonePermission() async {
    final status = await Permission.microphone.status;
    if (status.isGranted) return true;
    final result = await Permission.microphone.request();
    return result.isGranted;
  }

  /// Starts recording an .m4a (AAC) voice file into app private storage.
  /// Returns the absolute path of the recording file if successful, or null on error/denial.
  Future<String?> startRecording() async {
    final hasPermission = await requestMicrophonePermission();
    if (!hasPermission) {
      debugPrint("VoiceService: Microphone permission denied.");
      return null;
    }

    try {
      await stopPreview();
      _recorder ??= AudioRecorder();

      final dir = await getApplicationDocumentsDirectory();
      final voiceDir = Directory('${dir.path}/voice_reminders');
      if (!await voiceDir.exists()) {
        await voiceDir.create(recursive: true);
      }

      final fileName = 'voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      final path = '${voiceDir.path}/$fileName';

      await _recorder!.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );

      _isRecording = true;
      debugPrint("VoiceService: Started recording to $path");
      return path;
    } catch (e) {
      debugPrint("VoiceService: Failed to start recording: $e");
      _isRecording = false;
      return null;
    }
  }

  /// Stops current recording session and returns the recorded file path.
  Future<String?> stopRecording() async {
    if (!_isRecording || _recorder == null) return null;
    try {
      final path = await _recorder!.stop();
      _isRecording = false;
      debugPrint("VoiceService: Stopped recording at $path");
      if (path != null && await File(path).exists()) {
        return path;
      }
      return null;
    } catch (e) {
      debugPrint("VoiceService: Error stopping recording: $e");
      _isRecording = false;
      return null;
    }
  }

  /// Cancels recording if active and deletes the temporary file if created.
  Future<void> cancelRecording(String? path) async {
    try {
      if (_isRecording && _recorder != null) {
        final stoppedPath = await _recorder!.stop();
        _isRecording = false;
        final targetPath = path ?? stoppedPath;
        if (targetPath != null) {
          await deleteRecording(targetPath);
        }
      } else if (path != null) {
        await deleteRecording(path);
      }
    } catch (e) {
      debugPrint("VoiceService: Error cancelling recording: $e");
      _isRecording = false;
    }
  }

  /// Safely deletes a recorded file from disk if it exists.
  Future<void> deleteRecording(String filePath) async {
    try {
      await stopPreview();
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
        debugPrint("VoiceService: Deleted file at $filePath");
      }
    } catch (e) {
      debugPrint("VoiceService: Error deleting file: $e");
    }
  }

  /// Plays preview of recorded file. Returns stream of player state or null on error.
  Future<Stream<PlayerState>?> playPreview(String filePath) async {
    try {
      await stopPreview();
      final file = File(filePath);
      if (!await file.exists()) {
        debugPrint("VoiceService: Preview failed, file missing: $filePath");
        return null;
      }

      _previewPlayer = AudioPlayer();
      await _previewPlayer!.setFilePath(filePath);
      _previewPlayer!.play();

      // Automatically release player when playback completes
      _previewPlayer!.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          stopPreview();
        }
      });

      return _previewPlayer!.playerStateStream;
    } catch (e) {
      debugPrint("VoiceService: Error playing preview: $e");
      await stopPreview();
      return null;
    }
  }

  /// Stops preview audio playback and disposes player instance.
  Future<void> stopPreview() async {
    try {
      if (_previewPlayer != null) {
        await _previewPlayer!.stop();
        await _previewPlayer!.dispose();
        _previewPlayer = null;
      }
    } catch (e) {
      debugPrint("VoiceService: Error stopping preview: $e");
      _previewPlayer = null;
    }
  }

  /// Plays voice reminder audio when an alarm is answered.
  /// Automatically releases the player after playback completes or if interrupted.
  Future<void> playAlarmVoiceNote(String filePath, {VoidCallback? onComplete}) async {
    try {
      await stopAlarmVoiceNote();
      final file = File(filePath);
      if (!await file.exists()) {
        debugPrint("VoiceService: Alarm voice note missing: $filePath");
        onComplete?.call();
        return;
      }

      _alarmPlayer = AudioPlayer();
      await _alarmPlayer!.setFilePath(filePath);

      late StreamSubscription sub;
      sub = _alarmPlayer!.playerStateStream.listen((state) async {
        if (state.processingState == ProcessingState.completed) {
          await sub.cancel();
          await stopAlarmVoiceNote();
          onComplete?.call();
        }
      });

      await _alarmPlayer!.play();
    } catch (e) {
      debugPrint("VoiceService: Error playing alarm voice note: $e");
      await stopAlarmVoiceNote();
      onComplete?.call();
    }
  }

  /// Stops alarm voice note playback and releases resources.
  Future<void> stopAlarmVoiceNote() async {
    try {
      if (_alarmPlayer != null) {
        await _alarmPlayer!.stop();
        await _alarmPlayer!.dispose();
        _alarmPlayer = null;
      }
    } catch (e) {
      debugPrint("VoiceService: Error stopping alarm voice note: $e");
      _alarmPlayer = null;
    }
  }

  /// Disposes all active resources.
  Future<void> dispose() async {
    await stopPreview();
    await stopAlarmVoiceNote();
    if (_isRecording && _recorder != null) {
      await _recorder!.stop();
      _isRecording = false;
    }
    await _recorder!.dispose();
    _recorder = null;
  }
}
