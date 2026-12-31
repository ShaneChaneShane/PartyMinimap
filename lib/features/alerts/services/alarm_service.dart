import 'dart:async';

import '../../../core/config/app_config.dart';
import 'alarm_drivers.dart';

class AlarmPlayResult {
  const AlarmPlayResult({this.vibrationSupported, this.message});

  /// Null for sound-only playback; false/true after a vibration request.
  final bool? vibrationSupported;
  final String? message;
}

abstract interface class AlarmService {
  Future<AlarmPlayResult> playAlarm();

  Future<AlarmPlayResult> playSound();

  Future<AlarmPlayResult> playVibration();

  Future<void> stop();

  Future<void> dispose();
}

/// Serializes every playback command and always stops the previous half before
/// starting the next, so sound and vibration can never overlap.
class LocalAlarmService implements AlarmService {
  LocalAlarmService({required this.audio, required this.vibration});

  final AlarmAudioDriver audio;
  final AlarmVibrationDriver vibration;
  Future<void> _tail = Future<void>.value();

  @override
  Future<AlarmPlayResult> playAlarm() {
    return _enqueue(() async {
      await _stopDrivers();
      try {
        final vibrationSupported = await vibration.startPattern(
          AppConfig.alarmVibrationPattern,
        );
        await audio.playAsset(AppConfig.alarmAssetPath);
        return AlarmPlayResult(
          vibrationSupported: vibrationSupported,
          message: vibrationSupported
              ? null
              : 'No vibrator was reported; playing the sound only.',
        );
      } catch (_) {
        await _stopDrivers();
        rethrow;
      }
    });
  }

  @override
  Future<AlarmPlayResult> playSound() {
    return _enqueue(() async {
      await _stopDrivers();
      try {
        await audio.playAsset(AppConfig.alarmAssetPath);
        return const AlarmPlayResult();
      } catch (_) {
        await _stopDrivers();
        rethrow;
      }
    });
  }

  @override
  Future<AlarmPlayResult> playVibration() {
    return _enqueue(() async {
      await _stopDrivers();
      final supported = await vibration.startPattern(
        AppConfig.alarmVibrationPattern,
      );
      return AlarmPlayResult(
        vibrationSupported: supported,
        message: supported ? null : 'This device did not report a vibrator.',
      );
    });
  }

  @override
  Future<void> stop() => _enqueue(_stopDrivers);

  @override
  Future<void> dispose() {
    return _enqueue(() async {
      await _stopDrivers();
      await audio.dispose();
    });
  }

  Future<void> _stopDrivers() async {
    await audio.stop();
    await vibration.stop();
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        final result = await action();
        if (!completer.isCompleted) completer.complete(result);
      } catch (error, stackTrace) {
        if (!completer.isCompleted) completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }
}
