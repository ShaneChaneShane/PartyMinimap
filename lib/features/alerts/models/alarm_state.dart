enum AlarmPhase { idle, sound, vibration, combined }

class AlarmState {
  const AlarmState({
    this.phase = AlarmPhase.idle,
    this.message,
    this.vibrationSupported,
  });

  final AlarmPhase phase;

  /// User-facing result, for example that this device has no vibrator.
  final String? message;

  /// Null until a playback result reports it.
  final bool? vibrationSupported;

  bool get isActive => phase != AlarmPhase.idle;

  AlarmState copyWith({
    AlarmPhase? phase,
    String? message,
    bool clearMessage = false,
    bool? vibrationSupported,
  }) {
    return AlarmState(
      phase: phase ?? this.phase,
      message: clearMessage ? null : message ?? this.message,
      vibrationSupported: vibrationSupported ?? this.vibrationSupported,
    );
  }
}
