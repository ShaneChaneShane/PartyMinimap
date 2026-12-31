import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:party_minimap/core/config/app_config.dart';
import 'package:party_minimap/features/location/models/location_sample.dart';
import 'package:party_minimap/features/location/services/mock_location_service.dart';

void main() {
  const origin = LatLng(51.5074, -0.1278);
  const distance = Distance(roundResult: false);

  double metres(LatLng from, LocationSample sample) =>
      distance.as(LengthUnit.Meter, from, sample.position);

  group('MockLocationService', () {
    test('start emits an immediate controlled sample', () async {
      final capturedAt = DateTime.utc(2026, 12, 31, 10);
      final service = MockLocationService(
        origin: origin,
        samplePeriod: const Duration(hours: 1),
        clock: () => capturedAt,
      );
      final samples = <LocationSample>[];
      final subscription = service.samples.listen(samples.add);

      await service.start();

      expect(samples, hasLength(1));
      final sample = samples.single;
      expect(sample.source, LocationSource.mock);
      expect(sample.latitude, origin.latitude);
      expect(sample.longitude, origin.longitude);
      expect(sample.accuracyMeters, AppConfig.mockAccuracyMeters);
      expect(sample.speedMps, AppConfig.mockSpeedMps);
      expect(sample.capturedAt, capturedAt);

      await service.dispose();
      await subscription.cancel();
    });

    test('periodic updates keep coming fresh until stop', () async {
      final service = MockLocationService(
        origin: origin,
        samplePeriod: const Duration(milliseconds: 20),
      );
      final samples = <LocationSample>[];
      final subscription = service.samples.listen(samples.add);

      await service.start();
      await Future<void>.delayed(const Duration(milliseconds: 90));
      expect(samples.length, greaterThanOrEqualTo(3));
      expect(
        samples.first.capturedAt.isAfter(samples.last.capturedAt),
        isFalse,
      );

      await service.stop();
      final countAfterStop = samples.length;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(samples.length, countAfterStop);

      await service.dispose();
      await subscription.cancel();
    });

    test(
      'movement controls accumulate offsets and emit fresh samples',
      () async {
        final service = MockLocationService(
          origin: origin,
          samplePeriod: const Duration(hours: 1),
        );
        final samples = <LocationSample>[];
        final subscription = service.samples.listen(samples.add);
        await service.start();

        service.moveByMeters(northMeters: 1);
        expect(samples, hasLength(2));
        expect(metres(origin, samples.last), closeTo(1, 0.05));

        service.moveByMeters(eastMeters: 1);
        expect(samples, hasLength(3));
        expect(metres(origin, samples.last), closeTo(1.4142, 0.05));

        service.moveByMeters(northMeters: -1, eastMeters: -1);
        expect(metres(origin, samples.last), closeTo(0, 0.05));

        await service.dispose();
        await subscription.cancel();
      },
    );

    test('known offsets place the simulator north of the origin', () async {
      final service = MockLocationService(
        origin: origin,
        samplePeriod: const Duration(hours: 1),
      );
      final samples = <LocationSample>[];
      final subscription = service.samples.listen(samples.add);
      await service.start();

      for (final metresAway in const [2.0, 5.0, 10.0, 30.0, 100.0]) {
        service.setOffsetFromOrigin(northMeters: metresAway);
        expect(service.northMeters, metresAway);
        expect(service.eastMeters, 0);
        expect(
          metres(origin, samples.last),
          closeTo(metresAway, 0.01 + metresAway * 0.004),
        );
      }

      service.resetOffset();
      expect(service.northMeters, 0);
      expect(service.eastMeters, 0);
      expect(metres(origin, samples.last), closeTo(0, 0.05));

      await service.dispose();
      await subscription.cancel();
    });

    test('origin can be changed and resets the offset', () async {
      final service = MockLocationService(
        origin: origin,
        samplePeriod: const Duration(hours: 1),
      );
      final samples = <LocationSample>[];
      final subscription = service.samples.listen(samples.add);
      await service.start();

      service.setOffsetFromOrigin(northMeters: 30);
      expect(service.northMeters, 30);

      final newOrigin = LatLng(40.0, -3.0);
      service.setOrigin(newOrigin);

      expect(service.origin, newOrigin);
      expect(service.northMeters, 0);
      expect(service.eastMeters, 0);
      expect(samples.last.latitude, closeTo(newOrigin.latitude, 1e-9));
      expect(samples.last.longitude, closeTo(newOrigin.longitude, 1e-9));

      await service.dispose();
      await subscription.cancel();
    });

    test(
      'movement while stopped does not emit, and restart uses new position',
      () async {
        final service = MockLocationService(
          origin: origin,
          samplePeriod: const Duration(hours: 1),
        );
        final samples = <LocationSample>[];
        final subscription = service.samples.listen(samples.add);
        await service.start();
        await service.stop();

        final countAfterStop = samples.length;
        service.moveByMeters(northMeters: 5);
        expect(samples.length, countAfterStop);

        await service.start();
        expect(samples.length, countAfterStop + 1);
        expect(metres(origin, samples.last), closeTo(5, 0.05));

        await service.dispose();
        await subscription.cancel();
      },
    );

    test('start after dispose fails instead of silently reviving', () async {
      final service = MockLocationService();
      await service.dispose();
      await expectLater(service.start(), throwsStateError);
    });
  });
}
