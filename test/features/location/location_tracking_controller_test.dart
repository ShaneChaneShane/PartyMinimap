import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:party_minimap/core/exceptions/location_exceptions.dart';
import 'package:party_minimap/features/location/models/location_sample.dart';
import 'package:party_minimap/features/location/models/tracking_state.dart';
import 'package:party_minimap/features/location/providers/location_providers.dart';
import 'package:party_minimap/features/location/services/location_service.dart';
import 'package:party_minimap/features/location/services/mock_location_service.dart';
import 'package:party_minimap/features/location/services/tracking_notification_service.dart';

class _FakeLocationService implements LocationService {
  _FakeLocationService(this.source);

  @override
  final LocationSource source;

  final StreamController<LocationSample> samplesController =
      StreamController<LocationSample>.broadcast(sync: true);

  int startCount = 0;
  int stopCount = 0;
  int disposeCount = 0;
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
    disposeCount++;
    await stop();
    await samplesController.close();
  }

  void emit(LocationSample sample) => samplesController.add(sample);

  bool get hasListener => samplesController.hasListener;
}

class _FakeNotificationService implements TrackingNotificationService {
  bool available = true;
  int showCount = 0;
  int hideCount = 0;
  bool? lastSimulated;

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

const _origin = LatLng(51.5074, -0.1278);

LocationSample _sample(
  LocationSource source, {
  DateTime? capturedAt,
  double accuracy = 5,
  double latitude = 51.5074,
  double longitude = -0.1278,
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

ProviderContainer _container({
  required _FakeLocationService real,
  required LocationService mock,
  required _FakeNotificationService notification,
}) {
  final container = ProviderContainer(
    overrides: [
      realLocationServiceProvider.overrideWithValue(real),
      mockLocationServiceProvider.overrideWithValue(mock),
      trackingNotificationServiceProvider.overrideWithValue(notification),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('LocationTrackingController', () {
    test('starts real tracking and accepts the latest sample', () async {
      final real = _FakeLocationService(LocationSource.real);
      final mock = _FakeLocationService(LocationSource.mock);
      final notification = _FakeNotificationService();
      final container = _container(
        real: real,
        mock: mock,
        notification: notification,
      );
      final controller = container.read(
        locationTrackingControllerProvider.notifier,
      );

      await controller.start(LocationSource.real);

      var state = container.read(locationTrackingControllerProvider);
      expect(state.status, TrackingStatus.tracking);
      expect(state.source, LocationSource.real);
      expect(state.latest, isNull);
      expect(state.samplesReceived, 0);
      expect(real.startCount, 1);
      expect(real.hasListener, isTrue);
      expect(notification.showCount, 1);
      expect(notification.lastSimulated, isFalse);

      final capturedAt = DateTime.utc(2026, 12, 31, 10, 0, 1);
      final sample = _sample(
        LocationSource.real,
        capturedAt: capturedAt,
        accuracy: 12,
      );
      real.emit(sample);

      state = container.read(locationTrackingControllerProvider);
      expect(state.latest, same(sample));
      expect(state.samplesReceived, 1);
      expect(state.firstSampleAt, capturedAt);
      expect(state.lastSampleAt, capturedAt);
      expect(state.notificationsAvailable, isTrue);
      expect(state.errorMessage, isNull);
    });

    test('stop cancels the subscription, stops the service and keeps the last '
        'sample', () async {
      final real = _FakeLocationService(LocationSource.real);
      final mock = _FakeLocationService(LocationSource.mock);
      final notification = _FakeNotificationService();
      final container = _container(
        real: real,
        mock: mock,
        notification: notification,
      );
      final controller = container.read(
        locationTrackingControllerProvider.notifier,
      );

      await controller.start(LocationSource.real);
      final sample = _sample(LocationSource.real);
      real.emit(sample);
      final hidesBeforeStop = notification.hideCount;

      await controller.stop();

      final state = container.read(locationTrackingControllerProvider);
      expect(state.status, TrackingStatus.stopped);
      expect(state.latest, same(sample));
      expect(state.isActive, isFalse);
      expect(real.hasListener, isFalse);
      expect(real.stopCount, 1);
      expect(notification.hideCount, greaterThan(hidesBeforeStop));
    });

    test('switching source cancels the old subscription and ignores its '
        'late events', () async {
      final real = _FakeLocationService(LocationSource.real);
      final mock = _FakeLocationService(LocationSource.mock);
      final notification = _FakeNotificationService();
      final container = _container(
        real: real,
        mock: mock,
        notification: notification,
      );
      final controller = container.read(
        locationTrackingControllerProvider.notifier,
      );

      await controller.start(LocationSource.real);
      real.emit(_sample(LocationSource.real));

      await controller.start(LocationSource.mock);

      var state = container.read(locationTrackingControllerProvider);
      expect(state.source, LocationSource.mock);
      expect(state.latest, isNull);
      expect(state.samplesReceived, 0);
      expect(real.hasListener, isFalse);
      expect(real.stopCount, 1);
      expect(mock.startCount, 1);
      expect(mock.hasListener, isTrue);
      expect(notification.lastSimulated, isTrue);

      final mockSample = _sample(
        LocationSource.mock,
        capturedAt: DateTime.utc(2026, 12, 31, 11),
      );
      mock.emit(mockSample);
      state = container.read(locationTrackingControllerProvider);
      expect(state.latest, same(mockSample));

      real.emit(
        _sample(
          LocationSource.real,
          capturedAt: DateTime.utc(2026, 12, 31, 12),
        ),
      );
      state = container.read(locationTrackingControllerProvider);
      expect(state.latest, same(mockSample));
      expect(state.samplesReceived, 1);
    });

    test('maps structured permission and service failures', () async {
      final cases = <(LocationException, TrackingStatus)>[
        (
          const LocationPermissionDeniedException(),
          TrackingStatus.permissionDenied,
        ),
        (
          const LocationPermissionPermanentlyDeniedException(),
          TrackingStatus.permissionDeniedForever,
        ),
        (
          const LocationServicesDisabledException(),
          TrackingStatus.servicesDisabled,
        ),
      ];

      for (final (failure, expectedStatus) in cases) {
        final real = _FakeLocationService(LocationSource.real)
          ..startError = failure;
        final mock = _FakeLocationService(LocationSource.mock);
        final notification = _FakeNotificationService();
        final container = _container(
          real: real,
          mock: mock,
          notification: notification,
        );
        final controller = container.read(
          locationTrackingControllerProvider.notifier,
        );

        await controller.start(LocationSource.real);

        final state = container.read(locationTrackingControllerProvider);
        expect(state.status, expectedStatus);
        expect(state.errorMessage, failure.message);
        expect(state.isActive, isFalse);
        expect(real.hasListener, isFalse);
        expect(notification.showCount, 0);
      }
    });

    test('a failed start can be retried', () async {
      final real = _FakeLocationService(LocationSource.real)
        ..startError = const LocationPermissionDeniedException();
      final mock = _FakeLocationService(LocationSource.mock);
      final notification = _FakeNotificationService();
      final container = _container(
        real: real,
        mock: mock,
        notification: notification,
      );
      final controller = container.read(
        locationTrackingControllerProvider.notifier,
      );

      await controller.start(LocationSource.real);
      expect(
        container.read(locationTrackingControllerProvider).status,
        TrackingStatus.permissionDenied,
      );

      real.startError = null;
      await controller.start(LocationSource.real);

      final state = container.read(locationTrackingControllerProvider);
      expect(state.status, TrackingStatus.tracking);
      expect(state.errorMessage, isNull);
      expect(notification.showCount, 1);
    });

    test('notification denial does not block tracking', () async {
      final real = _FakeLocationService(LocationSource.real);
      final mock = _FakeLocationService(LocationSource.mock);
      final notification = _FakeNotificationService()..available = false;
      final container = _container(
        real: real,
        mock: mock,
        notification: notification,
      );
      final controller = container.read(
        locationTrackingControllerProvider.notifier,
      );

      await controller.start(LocationSource.real);

      final state = container.read(locationTrackingControllerProvider);
      expect(state.status, TrackingStatus.tracking);
      expect(state.notificationsAvailable, isFalse);
    });

    test('stream errors stop tracking and map to a failure state', () async {
      final real = _FakeLocationService(LocationSource.real);
      final mock = _FakeLocationService(LocationSource.mock);
      final notification = _FakeNotificationService();
      final container = _container(
        real: real,
        mock: mock,
        notification: notification,
      );
      final controller = container.read(
        locationTrackingControllerProvider.notifier,
      );

      await controller.start(LocationSource.real);
      real.samplesController.addError(
        const LocationServicesDisabledException(),
      );
      await pumpEventQueue();

      final state = container.read(locationTrackingControllerProvider);
      expect(state.status, TrackingStatus.servicesDisabled);
      expect(state.errorMessage, isNotEmpty);
      expect(real.hasListener, isFalse);
      expect(real.stopCount, 1);
    });

    test('the latest requested source wins when starts are queued', () async {
      final real = _FakeLocationService(LocationSource.real);
      final mock = _FakeLocationService(LocationSource.mock);
      final notification = _FakeNotificationService();
      final container = _container(
        real: real,
        mock: mock,
        notification: notification,
      );
      final controller = container.read(
        locationTrackingControllerProvider.notifier,
      );

      final first = controller.start(LocationSource.real);
      final second = controller.start(LocationSource.mock);
      await Future.wait([first, second]);

      final state = container.read(locationTrackingControllerProvider);
      expect(state.source, LocationSource.mock);
      expect(state.status, TrackingStatus.tracking);
      expect(real.startCount, 0);
      expect(mock.startCount, 1);
      expect(real.hasListener, isFalse);
    });

    test('debug simulator controls move the mock service and emit fresh '
        'samples', () async {
      final mock = MockLocationService(
        origin: _origin,
        samplePeriod: const Duration(hours: 1),
      );
      addTearDown(mock.dispose);
      final real = _FakeLocationService(LocationSource.real);
      final notification = _FakeNotificationService();
      final container = _container(
        real: real,
        mock: mock,
        notification: notification,
      );
      final controller = container.read(
        locationTrackingControllerProvider.notifier,
      );
      const distance = Distance(roundResult: false);

      await controller.start(LocationSource.mock);

      var state = container.read(locationTrackingControllerProvider);
      expect(state.latest, isNotNull);
      expect(state.source, LocationSource.mock);
      expect(state.latest!.source, LocationSource.mock);
      expect(state.latest!.accuracyMeters, mock.accuracyMeters);
      expect(
        distance.as(LengthUnit.Meter, _origin, state.latest!.position),
        closeTo(0, 0.01),
      );
      expect(controller.mockOrigin, _origin);

      controller.moveMockByMeters(northMeters: 10);
      state = container.read(locationTrackingControllerProvider);
      expect(
        distance.as(LengthUnit.Meter, _origin, state.latest!.position),
        closeTo(10, 0.05),
      );
      expect(state.samplesReceived, 2);

      controller.setMockOffsetFromOrigin(northMeters: 30);
      state = container.read(locationTrackingControllerProvider);
      expect(
        distance.as(LengthUnit.Meter, _origin, state.latest!.position),
        closeTo(30, 0.05),
      );

      controller.resetMockOffset();
      state = container.read(locationTrackingControllerProvider);
      expect(
        distance.as(LengthUnit.Meter, _origin, state.latest!.position),
        closeTo(0, 0.01),
      );

      final changed = controller.setMockOrigin(latitude: 40.0, longitude: -3.0);
      expect(changed, isTrue);
      state = container.read(locationTrackingControllerProvider);
      expect(state.latest!.latitude, closeTo(40, 1e-9));
      expect(state.latest!.longitude, closeTo(-3, 1e-9));
    });

    test('mock controls are ignored while the real source is active', () async {
      final mock = MockLocationService(
        origin: _origin,
        samplePeriod: const Duration(hours: 1),
      );
      addTearDown(mock.dispose);
      final real = _FakeLocationService(LocationSource.real);
      final notification = _FakeNotificationService();
      final container = _container(
        real: real,
        mock: mock,
        notification: notification,
      );
      final controller = container.read(
        locationTrackingControllerProvider.notifier,
      );

      await controller.start(LocationSource.real);
      real.emit(_sample(LocationSource.real));
      final before = container.read(locationTrackingControllerProvider).latest;

      controller.moveMockByMeters(northMeters: 50);
      controller.setMockOrigin(latitude: 10, longitude: 20);

      final state = container.read(locationTrackingControllerProvider);
      expect(state.latest, same(before));
      expect(mock.isRunning, isFalse);
      expect(controller.mockOrigin, isNull);
    });
  });
}
