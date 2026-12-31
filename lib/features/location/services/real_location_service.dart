import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/config/app_config.dart';
import '../../../core/exceptions/location_exceptions.dart';
import '../models/location_sample.dart';
import 'location_service.dart';

/// Real device location through geolocator.
///
/// Android is started from the visible app with a foreground-service
/// notification configuration, so the plugin keeps a foreground service while
/// the stream is active. iOS uses an in-use configuration only; background iOS
/// validation is deliberately out of scope for this phase.
class RealLocationService implements LocationService {
  final StreamController<LocationSample> _samples =
      StreamController<LocationSample>.broadcast();

  StreamSubscription<Position>? _positionSubscription;
  bool _started = false;
  bool _disposed = false;

  @override
  LocationSource get source => LocationSource.real;

  @override
  Stream<LocationSample> get samples => _samples.stream;

  @override
  Future<void> start() async {
    if (_disposed) {
      throw StateError('Cannot start a disposed RealLocationService.');
    }

    await stop();

    // Permission/service order: explain in the UI, check the OS service, then
    // request location permission, then start the foreground stream.
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationServicesDisabledException();
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationPermissionDeniedException();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationPermissionPermanentlyDeniedException();
    }
    if (permission == LocationPermission.unableToDetermine) {
      throw const LocationUnavailableException(
        'The device could not determine location permission.',
      );
    }

    // The user may have changed the system toggle while the permission dialog
    // was open.
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationServicesDisabledException();
    }

    _started = true;
    try {
      _positionSubscription =
          Geolocator.getPositionStream(locationSettings: _defaultSettings())
              .listen(
                (position) {
                  if (_started) _samples.add(_toSample(position));
                },
                onError: (Object error, StackTrace stackTrace) {
                  if (_started) {
                    _samples.addError(_mapStreamError(error), stackTrace);
                  }
                },
                onDone: () {
                  if (_started) {
                    _started = false;
                    _samples.addError(
                      const LocationUnavailableException(
                        'The location stream ended unexpectedly.',
                      ),
                    );
                  }
                },
              );
    } catch (_) {
      _started = false;
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    _started = false;
    final subscription = _positionSubscription;
    _positionSubscription = null;
    await subscription?.cancel();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    await stop();
    _disposed = true;
    await _samples.close();
  }

  LocationSample _toSample(Position position) {
    final rawAccuracy = position.accuracy;
    final accuracy = rawAccuracy.isFinite
        ? (rawAccuracy < 0 ? 0.0 : rawAccuracy)
        : double.infinity;
    final speed =
        position.hasSpeed && position.speed.isFinite && position.speed >= 0
        ? position.speed
        : null;

    return LocationSample(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracyMeters: accuracy,
      speedMps: speed,
      // This is the GPS fix timestamp supplied by the platform. No fresh
      // timestamp is invented when the platform reports one.
      capturedAt: position.timestamp,
      source: source,
    );
  }

  LocationSettings _defaultSettings() {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: AppConfig.realLocationInterval,
        maxUpdateAge: Duration.zero,
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: AppConfig.trackingNotificationTitle,
          notificationText: AppConfig.trackingNotificationBody,
          notificationChannelName: AppConfig.geolocatorForegroundChannelName,
          notificationIcon: const AndroidResource(
            name: 'ic_stat_tracking',
            defType: 'drawable',
          ),
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        pauseLocationUpdatesAutomatically: false,
        activityType: ActivityType.fitness,
        allowBackgroundLocationUpdates: false,
        showBackgroundLocationIndicator: false,
      );
    }

    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 0,
    );
  }

  Object _mapStreamError(Object error) {
    if (error is LocationServiceDisabledException) {
      return const LocationServicesDisabledException();
    }
    if (error is PermissionDeniedException) {
      return const LocationPermissionDeniedException();
    }
    if (error is PermissionDefinitionsNotFoundException) {
      return const LocationUnavailableException(
        'Location permission configuration is missing from the app.',
      );
    }
    if (error is LocationException) return error;
    return const LocationUnavailableException(
      'The device reported a location stream error.',
    );
  }
}
