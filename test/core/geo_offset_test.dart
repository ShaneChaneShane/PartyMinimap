import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:party_minimap/core/utils/geo_offset.dart';

void main() {
  const origin = LatLng(51.5074, -0.1278);
  const distance = Distance(roundResult: false);

  double metresBetween(LatLng from, LatLng to) =>
      distance.as(LengthUnit.Meter, from, to);

  group('GeoOffset', () {
    test('north offsets keep longitude and match haversine distance', () {
      for (final metres in const [1.0, 5.0, 100.0]) {
        final moved = GeoOffset.offset(origin, northMeters: metres);
        expect(moved.longitude, closeTo(origin.longitude, 1e-12));
        expect(moved.latitude, greaterThan(origin.latitude));
        expect(
          metresBetween(origin, moved),
          closeTo(metres, 0.01 + metres * 0.004),
        );
      }
    });

    test('east offsets keep latitude and match haversine distance', () {
      for (final metres in const [1.0, 10.0, 100.0]) {
        final moved = GeoOffset.offset(origin, eastMeters: metres);
        expect(moved.latitude, closeTo(origin.latitude, 1e-12));
        expect(moved.longitude, greaterThan(origin.longitude));
        expect(
          metresBetween(origin, moved),
          closeTo(metres, 0.01 + metres * 0.004),
        );
      }
    });

    test('combined offsets produce the expected straight-line distance', () {
      final moved = GeoOffset.offset(origin, northMeters: 30, eastMeters: 40);
      expect(metresBetween(origin, moved), closeTo(50, 0.25));
    });

    test('west and south use negative offsets', () {
      final moved = GeoOffset.offset(origin, northMeters: -5, eastMeters: -10);
      expect(moved.latitude, lessThan(origin.latitude));
      expect(moved.longitude, lessThan(origin.longitude));
      expect(metresBetween(origin, moved), closeTo(11.1803, 0.05));
    });

    test('longitude wraps across the antimeridian', () {
      const dateline = LatLng(0, 179.9995);
      final moved = GeoOffset.offset(dateline, eastMeters: 100);
      expect(moved.longitude, lessThan(0));
      expect(metresBetween(dateline, moved), closeTo(100, 0.45));
    });

    test('latitude is clamped to the poles', () {
      final moved = GeoOffset.offset(const LatLng(0, 0), northMeters: 9000000);
      expect(moved.latitude, lessThanOrEqualTo(90));
    });
  });
}
