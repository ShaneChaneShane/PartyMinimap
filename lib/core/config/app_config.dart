import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

/// Compile-time and app-level constants for the Phase 1 local proof.
///
/// Nothing here is secret. The OpenStreetMap tile URL, attribution link and
/// user-agent package name are the values required by the OSM tile policy.
abstract final class AppConfig {
  static const String appName = 'PartyMinimap';

  /// Keep in sync with `applicationId` in android/app/build.gradle.kts.
  static const String userAgentPackageName = 'com.example.party_minimap';

  static const String osmTileUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String osmAttributionText = '© OpenStreetMap contributors';
  static const String osmCopyrightUrl =
      'https://www.openstreetmap.org/copyright';

  /// A neutral world view shown before the first location fix. This is a map
  /// camera fallback, not a location reading.
  static const LatLng defaultMapCenter = LatLng(20, 0);
  static const double defaultMapZoom = 3;
  static const double minMapZoom = 2;
  static const double maxMapZoom = 19;
  static const double trackingMapZoom = 17;

  /// Fixed, synthetic origin used by the debug simulator. It is not the user's
  /// location and can be changed from the debug panel.
  static const LatLng defaultMockOrigin = LatLng(51.5074, -0.1278);
  static const double mockAccuracyMeters = 5;
  static const double mockSpeedMps = 0;
  static const Duration mockSamplePeriod = Duration(seconds: 1);
  static const Duration realLocationInterval = Duration(seconds: 1);

  /// Readings at or below this accuracy are treated as reliable by the future
  /// separation engine. Phase 1 only uses it to label poor readings in debug UI.
  static const double maxReliableAccuracyMeters = 15;

  static const String trackingNotificationTitle =
      'PartyMinimap is tracking your location';
  static const String trackingNotificationBody =
      'Local technical test. Open the app to stop.';
  static const String simulatedNotificationTitle =
      'PartyMinimap is simulating location';
  static const String simulatedNotificationBody =
      'Debug simulation is running. Open the app to stop.';
  static const int trackingNotificationId = 1001;
  static const String trackingChannelId = 'partyminimap_tracking';
  static const String trackingChannelName = 'Location tracking';
  static const String trackingChannelDescription =
      'Low-priority ongoing notification shown while tracking is active.';
  static const String geolocatorForegroundChannelName =
      'Location service (foreground)';

  static const String alarmAssetPath = 'audio/party_alarm.wav';
  static const Duration alarmDuration = Duration(seconds: 5);

  /// Wait/vibrate alternation in milliseconds. Fourteen vibration pulses
  /// separated by thirteen 90 ms pauses total 5,020 ms, matching the asset.
  static const List<int> alarmVibrationPattern = <int>[
    0,
    250,
    90,
    250,
    90,
    250,
    90,
    300,
    90,
    300,
    90,
    300,
    90,
    300,
    90,
    300,
    90,
    250,
    90,
    250,
    90,
    250,
    90,
    250,
    90,
    250,
    90,
    350,
  ];

  /// Debug tools (simulator, raw metrics and alarm test controls) are present
  /// only in debug builds. Release builds cannot reach them.
  static const bool debugToolsEnabled = kDebugMode;
}
