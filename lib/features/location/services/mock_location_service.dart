import 'dart:async';

import 'package:latlong2/latlong.dart';

import '../../../core/config/app_config.dart';
import '../../../core/utils/geo_offset.dart';
import '../models/location_sample.dart';
import 'location_service.dart';

/// Debug-only synthetic location source.
///
/// The service emits a fresh sample immediately on [start], on every timer
/// tick, and after each simulator control changes the position. Capture time
/// is generated at emission time so samples are always fresh.
class MockLocationService implements LocationService {
  MockLocationService({
    this.origin = AppConfig.defaultMockOrigin,
    this.accuracyMeters = AppConfig.mockAccuracyMeters,
    this.speedMps = AppConfig.mockSpeedMps,
    this.samplePeriod = AppConfig.mockSamplePeriod,
    DateTime Function()? clock,
  }) : assert(accuracyMeters >= 0),
       assert(speedMps >= 0),
       assert(samplePeriod > Duration.zero),
       _clock = clock ?? DateTime.now,
       _controller = StreamController<LocationSample>.broadcast(sync: true);

  final double accuracyMeters;
  final double speedMps;
  final Duration samplePeriod;
  final DateTime Function() _clock;
  final StreamController<LocationSample> _controller;

  LatLng origin;
  double _northMeters = 0;
  double _eastMeters = 0;
  Timer? _timer;
  bool _running = false;
  bool _disposed = false;

  @override
  LocationSource get source => LocationSource.mock;

  @override
  Stream<LocationSample> get samples => _controller.stream;

  double get northMeters => _northMeters;

  double get eastMeters => _eastMeters;

  bool get isRunning => _running;

  LatLng get currentPosition => GeoOffset.offset(
    origin,
    northMeters: _northMeters,
    eastMeters: _eastMeters,
  );

  @override
  Future<void> start() async {
    if (_disposed) {
      throw StateError('Cannot start a disposed MockLocationService.');
    }
    await stop();
    _running = true;
    _emit();
    _timer = Timer.periodic(samplePeriod, (_) => _emit());
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _running = false;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    await stop();
    _disposed = true;
    await _controller.close();
  }

  /// Moves the synthetic position by a relative number of metres.
  void moveByMeters({double northMeters = 0, double eastMeters = 0}) {
    if (_disposed) return;
    _setOffsets(
      north: _northMeters + northMeters,
      east: _eastMeters + eastMeters,
    );
  }

  /// Sets a known offset north/east of the synthetic origin, e.g. 10 m north.
  void setOffsetFromOrigin({double northMeters = 0, double eastMeters = 0}) {
    if (_disposed) return;
    _setOffsets(north: northMeters, east: eastMeters);
  }

  /// Returns the synthetic position to its origin.
  void resetOffset() => setOffsetFromOrigin();

  /// Changes the synthetic origin and moves the simulated position to it.
  void setOrigin(LatLng origin) {
    if (_disposed) return;
    this.origin = origin;
    _northMeters = 0;
    _eastMeters = 0;
    _emitIfRunning();
  }

  void _setOffsets({required double north, required double east}) {
    _northMeters = north;
    _eastMeters = east;
    _emitIfRunning();
  }

  void _emitIfRunning() {
    if (_running) _emit();
  }

  void _emit() {
    if (!_running || _disposed) return;
    _controller.add(
      LocationSample(
        latitude: currentPosition.latitude,
        longitude: currentPosition.longitude,
        accuracyMeters: accuracyMeters,
        speedMps: speedMps,
        capturedAt: _clock(),
        source: source,
      ),
    );
  }
}
