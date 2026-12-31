import 'package:latlong2/latlong.dart';

/// Where a location reading came from. Simulation is only reachable in debug
/// builds.
enum LocationSource {
  real,
  mock;

  String get label => switch (this) {
    LocationSource.real => 'Real GPS',
    LocationSource.mock => 'Mock simulator',
  };
}

/// One fresh location reading. Only the latest sample is kept in memory.
class LocationSample {
  const LocationSample({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.speedMps,
    required this.capturedAt,
    required this.source,
  }) : assert(accuracyMeters >= 0),
       assert(speedMps == null || speedMps >= 0);

  final double latitude;
  final double longitude;
  final double accuracyMeters;

  /// Metres per second, or `null` when the platform did not report a speed.
  final double? speedMps;

  /// Capture time reported with the reading. The controller does not fabricate
  /// a location, and this value is shown in the debug panel.
  final DateTime capturedAt;

  final LocationSource source;

  LatLng get position => LatLng(latitude, longitude);

  /// Whether the reported horizontal accuracy is within the Phase 4
  /// separation-eligibility limit.
  bool isAccurateForSeparation(double limitMeters) =>
      accuracyMeters.isFinite && accuracyMeters <= limitMeters;
}
