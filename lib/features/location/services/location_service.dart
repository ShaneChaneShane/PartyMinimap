import '../models/location_sample.dart';

/// Interchangeable source of fresh location samples.
///
/// Implementations own their platform subscription/timer and clean it up in
/// [stop]; [dispose] releases anything permanent such as a stream controller.
abstract interface class LocationService {
  LocationSource get source;

  /// Samples are delivered only after [start] succeeds.
  Stream<LocationSample> get samples;

  /// Acquires any permission needed and begins producing samples.
  ///
  /// Throws a [LocationException] for a structured, user-actionable failure.
  Future<void> start();

  /// Cancels the platform subscription/timer. Safe to call when stopped.
  Future<void> stop();

  /// Stops and releases resources. The service is not reused afterwards.
  Future<void> dispose();
}
