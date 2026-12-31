import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Small local offset helper used by the debug simulator.
///
/// This approximates the Earth as a sphere and is only intended for metre-level
/// synthetic offsets, not for navigation or production distance calculations.
abstract final class GeoOffset {
  /// Mean Earth radius used by the haversine calculation in latlong2.
  static const double earthRadiusMeters = 6371000;

  static const double _metersPerDegreeLatitude =
      math.pi * earthRadiusMeters / 180;

  /// Offsets [origin] by [northMeters] and [eastMeters].
  static LatLng offset(
    LatLng origin, {
    double northMeters = 0,
    double eastMeters = 0,
  }) {
    final latitudeRadians = origin.latitude * math.pi / 180;
    final longitudeScale = math.cos(latitudeRadians);

    final latitude = (origin.latitude + northMeters / _metersPerDegreeLatitude)
        .clamp(-90.0, 90.0);

    double longitude = origin.longitude;
    if (longitudeScale.abs() > 1e-9) {
      longitude += eastMeters / (_metersPerDegreeLatitude * longitudeScale);
    }

    return LatLng(latitude, _normalizeLongitude(longitude));
  }

  static double _normalizeLongitude(double longitude) {
    var normalized = longitude;
    while (normalized > 180) {
      normalized -= 360;
    }
    while (normalized < -180) {
      normalized += 360;
    }
    return normalized;
  }
}
