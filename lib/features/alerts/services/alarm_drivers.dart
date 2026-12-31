import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';

/// Small adapter around the audio plugin so playback logic is unit-testable.
abstract interface class AlarmAudioDriver {
  Future<void> playAsset(String assetPath);

  Future<void> stop();

  Future<void> dispose();
}

/// Small adapter around the vibration plugin. Unsupported devices report
/// `false` rather than throwing.
abstract interface class AlarmVibrationDriver {
  Future<bool> isSupported();

  /// Starts a wait/vibrate pattern in milliseconds.
  Future<bool> startPattern(List<int> pattern);

  Future<void> stop();
}

class AudioplayersAlarmAudioDriver implements AlarmAudioDriver {
  AudioPlayer? _player;
  bool _configured = false;

  @override
  Future<void> playAsset(String assetPath) async {
    final player = _player ??= AudioPlayer();
    if (!_configured) {
      await player.setReleaseMode(ReleaseMode.stop);
      _configured = true;
    }
    // Keeping the OS media volume in control: no forced volume, and an iOS
    // ambient session follows the Ring/Silent switch. Android requests the
    // alarm usage stream with transient focus, so alarm volume / DND apply.
    await player.play(
      AssetSource(assetPath),
      volume: 1.0,
      ctx: AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.alarm,
          audioFocus: AndroidAudioFocus.gainTransient,
        ),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
      ),
    );
  }

  @override
  Future<void> stop() async {
    final player = _player;
    if (player == null) return;
    await player.stop();
  }

  @override
  Future<void> dispose() async {
    final player = _player;
    _player = null;
    _configured = false;
    if (player != null) {
      await player.dispose();
    }
  }
}

class SystemAlarmVibrationDriver implements AlarmVibrationDriver {
  @override
  Future<bool> isSupported() async {
    try {
      return await Vibration.hasVibrator();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> startPattern(List<int> pattern) async {
    try {
      if (!await isSupported()) return false;
      await Vibration.vibrate(pattern: pattern);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await Vibration.cancel();
    } catch (_) {
      // Some platforms throw when no custom vibration is active.
    }
  }
}
