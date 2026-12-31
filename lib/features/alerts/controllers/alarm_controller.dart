import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../models/alarm_state.dart';
import '../services/alarm_drivers.dart';
import '../services/alarm_service.dart';

class AlarmController extends Notifier<AlarmState> {
  Timer? _resetTimer;
  int _requestId = 0;

  @override
  AlarmState build() {
    ref.onDispose(() {
      _requestId++;
      _resetTimer?.cancel();
    });
    return const AlarmState();
  }

  Future<void> playTestSound() {
    return _start(AlarmPhase.sound, (service) => service.playSound());
  }

  Future<void> playTestVibration() {
    return _start(AlarmPhase.vibration, (service) => service.playVibration());
  }

  Future<void> playTestAlarm() {
    return _start(AlarmPhase.combined, (service) => service.playAlarm());
  }

  Future<void> stop() async {
    _requestId++;
    _resetTimer?.cancel();
    state = const AlarmState();
    try {
      await ref.read(alarmServiceProvider).stop();
    } catch (_) {
      // Local dismissal should still leave the UI idle.
    }
  }

  Future<void> _start(
    AlarmPhase phase,
    Future<AlarmPlayResult> Function(AlarmService service) action,
  ) async {
    final request = ++_requestId;
    _resetTimer?.cancel();
    state = AlarmState(phase: phase);

    try {
      final result = await action(ref.read(alarmServiceProvider));
      if (request != _requestId) return;
      state = state.copyWith(
        message: result.message,
        vibrationSupported: result.vibrationSupported,
      );
      _scheduleReset(request);
    } catch (_) {
      if (request != _requestId) return;
      try {
        await ref.read(alarmServiceProvider).stop();
      } catch (_) {
        // Shown error is enough.
      }
      if (request != _requestId) return;
      state = const AlarmState(message: 'Could not play the alarm. Try again.');
    }
  }

  void _scheduleReset(int request) {
    _resetTimer?.cancel();
    _resetTimer = Timer(ref.read(alarmPlaybackDurationProvider), () {
      if (request != _requestId) return;
      state = state.copyWith(phase: AlarmPhase.idle);
    });
  }
}

final alarmServiceProvider = Provider<AlarmService>((ref) {
  final service = LocalAlarmService(
    audio: AudioplayersAlarmAudioDriver(),
    vibration: SystemAlarmVibrationDriver(),
  );
  ref.onDispose(() => unawaited(service.dispose()));
  return service;
});

/// UI reset delay for the five-second local demonstration. Overridable in tests.
final alarmPlaybackDurationProvider = Provider<Duration>(
  (ref) => AppConfig.alarmDuration,
);

final alarmControllerProvider = NotifierProvider<AlarmController, AlarmState>(
  AlarmController.new,
);
