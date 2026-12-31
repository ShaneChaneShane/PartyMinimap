import 'package:flutter_test/flutter_test.dart';
import 'package:party_minimap/core/config/app_config.dart';
import 'package:party_minimap/features/alerts/services/alarm_drivers.dart';
import 'package:party_minimap/features/alerts/services/alarm_service.dart';

class _FakeAudioDriver implements AlarmAudioDriver {
  bool active = false;
  bool failNext = false;
  int plays = 0;
  int stops = 0;
  int disposes = 0;
  final List<String> assets = [];

  @override
  Future<void> playAsset(String assetPath) async {
    if (active) throw StateError('audio overlapped');
    if (failNext) {
      failNext = false;
      throw StateError('audio failure');
    }
    active = true;
    plays++;
    assets.add(assetPath);
  }

  @override
  Future<void> stop() async {
    stops++;
    active = false;
  }

  @override
  Future<void> dispose() async {
    disposes++;
    active = false;
  }
}

class _FakeVibrationDriver implements AlarmVibrationDriver {
  bool active = false;
  bool supported = true;
  int starts = 0;
  int stops = 0;
  List<int>? pattern;

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<bool> startPattern(List<int> pattern) async {
    if (active) throw StateError('vibration overlapped');
    this.pattern = List<int>.of(pattern);
    if (!supported) return false;
    active = true;
    starts++;
    return true;
  }

  @override
  Future<void> stop() async {
    stops++;
    active = false;
  }
}

void main() {
  late _FakeAudioDriver audio;
  late _FakeVibrationDriver vibration;
  late LocalAlarmService service;

  setUp(() {
    audio = _FakeAudioDriver();
    vibration = _FakeVibrationDriver();
    service = LocalAlarmService(audio: audio, vibration: vibration);
  });

  tearDown(() async {
    await service.dispose();
  });

  test(
    'combined alarm starts sound and vibration with the bundled pattern',
    () async {
      final result = await service.playAlarm();

      expect(result.vibrationSupported, isTrue);
      expect(result.message, isNull);
      expect(audio.plays, 1);
      expect(audio.assets.single, AppConfig.alarmAssetPath);
      expect(vibration.starts, 1);
      expect(vibration.pattern, AppConfig.alarmVibrationPattern);
      expect(audio.active, isTrue);
      expect(vibration.active, isTrue);

      await service.stop();
      expect(audio.active, isFalse);
      expect(vibration.active, isFalse);
    },
  );

  test('unsupported vibration is reported without throwing', () async {
    vibration.supported = false;

    final result = await service.playVibration();

    expect(result.vibrationSupported, isFalse);
    expect(result.message, isNotNull);
    expect(vibration.starts, 0);
    expect(audio.plays, 0);
    expect(audio.active, isFalse);
  });

  test(
    'combined alarm falls back to sound when vibration is unsupported',
    () async {
      vibration.supported = false;

      final result = await service.playAlarm();

      expect(result.vibrationSupported, isFalse);
      expect(result.message, isNotNull);
      expect(audio.plays, 1);
      expect(vibration.starts, 0);
    },
  );

  test('sound-only test does not start vibration', () async {
    final result = await service.playSound();

    expect(result.vibrationSupported, isNull);
    expect(audio.plays, 1);
    expect(vibration.starts, 0);
  });

  test(
    'commands are serialized and stop the previous sound/vibration',
    () async {
      final played1 = service.playSound();
      final played2 = service.playSound();
      final alarm = service.playAlarm();
      final played3 = service.playSound();
      final stop = service.stop();

      await played1;
      await played2;
      await alarm;
      await played3;
      await stop;

      // The fake drivers throw if a new playback starts while the previous one
      // is still active, so reaching this point proves there was no overlap.
      expect(audio.plays, 4);
      expect(vibration.starts, 1);
      expect(audio.active, isFalse);
      expect(vibration.active, isFalse);
    },
  );

  test(
    'a playback failure is cleaned up and does not poison later commands',
    () async {
      audio.failNext = true;

      await expectLater(service.playSound(), throwsA(isA<StateError>()));
      expect(audio.active, isFalse);
      expect(vibration.active, isFalse);

      await service.playSound();
      expect(audio.plays, 1);
    },
  );

  test(
    'dispose releases the audio driver after stopping both outputs',
    () async {
      await service.playAlarm();
      await service.dispose();

      expect(audio.active, isFalse);
      expect(vibration.active, isFalse);
      expect(audio.disposes, 1);
    },
  );

  test('configured vibration pattern lasts about five seconds', () {
    final totalMs = AppConfig.alarmVibrationPattern.fold<int>(
      0,
      (sum, value) => sum + value,
    );
    expect(AppConfig.alarmDuration, const Duration(seconds: 5));
    expect(totalMs, inInclusiveRange(4500, 5500));
  });
}
