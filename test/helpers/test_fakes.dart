import 'dart:async';

import 'package:party_minimap/core/services/system_settings_service.dart';
import 'package:party_minimap/features/alerts/services/alarm_service.dart';
import 'package:party_minimap/features/location/models/location_sample.dart';
import 'package:party_minimap/features/location/services/location_service.dart';
import 'package:party_minimap/features/location/services/tracking_notification_service.dart';

class FakeLocationService implements LocationService {
  FakeLocationService(this.source);

  @override
  final LocationSource source;

  final StreamController<LocationSample> samplesController =
      StreamController<LocationSample>.broadcast(sync: true);

  int startCount = 0;
  int stopCount = 0;
  Object? startError;

  @override
  Stream<LocationSample> get samples => samplesController.stream;

  @override
  Future<void> start() async {
    startCount++;
    final error = startError;
    if (error != null) throw error;
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }

  @override
  Future<void> dispose() async {
    await stop();
    await samplesController.close();
  }

  bool get hasListener => samplesController.hasListener;

  void emit(LocationSample sample) => samplesController.add(sample);
}

class FakeNotificationService implements TrackingNotificationService {
  bool available = true;
  bool? lastSimulated;
  int showCount = 0;
  int hideCount = 0;

  @override
  Future<bool> show({required bool simulated}) async {
    showCount++;
    lastSimulated = simulated;
    return available;
  }

  @override
  Future<void> hide() async {
    hideCount++;
  }

  @override
  Future<void> dispose() async {}
}

class FakeSystemSettingsService implements SystemSettingsService {
  int appSettingsCalls = 0;
  int locationSettingsCalls = 0;
  int urlCalls = 0;
  bool result = true;
  Uri? lastUrl;

  @override
  Future<bool> openAppSettings() async {
    appSettingsCalls++;
    return result;
  }

  @override
  Future<bool> openLocationSettings() async {
    locationSettingsCalls++;
    return result;
  }

  @override
  Future<bool> openUrl(Uri uri) async {
    urlCalls++;
    lastUrl = uri;
    return result;
  }
}

class FakeAlarmService implements AlarmService {
  final List<String> calls = [];
  AlarmPlayResult soundResult = const AlarmPlayResult();
  AlarmPlayResult vibrationResult = const AlarmPlayResult();
  AlarmPlayResult alarmResult = const AlarmPlayResult();

  @override
  Future<AlarmPlayResult> playAlarm() async {
    calls.add('alarm');
    return alarmResult;
  }

  @override
  Future<AlarmPlayResult> playSound() async {
    calls.add('sound');
    return soundResult;
  }

  @override
  Future<AlarmPlayResult> playVibration() async {
    calls.add('vibration');
    return vibrationResult;
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
  }

  @override
  Future<void> dispose() async {
    calls.add('dispose');
  }
}

LocationSample testSample(
  LocationSource source, {
  DateTime? capturedAt,
  double latitude = 51.5074,
  double longitude = -0.1278,
  double accuracy = 5,
}) {
  return LocationSample(
    latitude: latitude,
    longitude: longitude,
    accuracyMeters: accuracy,
    speedMps: 0,
    capturedAt: capturedAt ?? DateTime.utc(2026, 12, 31, 10),
    source: source,
  );
}
