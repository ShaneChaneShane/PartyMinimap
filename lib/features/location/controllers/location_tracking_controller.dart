import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/config/app_config.dart';
import '../../../core/exceptions/location_exceptions.dart';
import '../models/location_sample.dart';
import '../models/tracking_state.dart';
import '../providers/location_service_providers.dart';
import '../services/location_service.dart';
import '../services/mock_location_service.dart';
import '../services/tracking_notification_service.dart';

/// App-level owner of the active tracking session.
///
/// It is a non-auto-dispose provider so subscriptions and the active sample
/// outlive any map or debug widget. The controller serializes start/stop
/// operations and ignores late events from a previous source.
class LocationTrackingController extends Notifier<TrackingState> {
  Future<void> _serial = Future<void>.value();
  int _session = 0;
  StreamSubscription<LocationSample>? _subscription;
  LocationService? _service;
  late TrackingNotificationService _notificationService;

  @override
  TrackingState build() {
    _notificationService = ref.read(trackingNotificationServiceProvider);
    ref.onDispose(() {
      _session++;
      final subscription = _subscription;
      _subscription = null;
      final service = _service;
      _service = null;
      if (subscription != null) unawaited(subscription.cancel());
      if (service != null) unawaited(service.stop());
      unawaited(_notificationService.hide());
    });
    return const TrackingState();
  }

  /// Starts tracking from [source], replacing any active source first.
  Future<void> start(LocationSource source) {
    final session = ++_session;
    return _enqueue(() => _start(session, source));
  }

  /// Explicitly stops tracking and hides the ongoing notification.
  Future<void> stop() {
    final session = ++_session;
    return _enqueue(() => _stop(session));
  }

  Future<void> _start(int session, LocationSource source) async {
    if (session != _session) return;

    if (source == LocationSource.mock && !AppConfig.debugToolsEnabled) {
      await _releaseActiveAndHide();
      if (session != _session) return;
      state = state.copyWith(
        status: TrackingStatus.error,
        source: source,
        errorMessage: 'Simulated location is unavailable in release builds.',
      );
      return;
    }

    await _releaseActiveAndHide();
    if (session != _session) return;

    final service = source == LocationSource.mock
        ? ref.read(mockLocationServiceProvider)
        : ref.read(realLocationServiceProvider);
    final subscription = service.samples.listen(
      (sample) => _onSample(session, service, sample),
      onError: (Object error, StackTrace stackTrace) {
        unawaited(_handleStreamError(session, service, error));
      },
    );

    _service = service;
    _subscription = subscription;
    state = TrackingState(status: TrackingStatus.starting, source: source);

    try {
      await service.start();
    } on LocationException catch (error) {
      await _fail(session, service, _statusFor(error), error.message);
      return;
    } catch (_) {
      await _fail(
        session,
        service,
        TrackingStatus.error,
        'Location tracking could not start. Check location settings and try again.',
      );
      return;
    }

    if (session != _session || _service != service) return;

    var notificationsAvailable = true;
    try {
      notificationsAvailable = await _notificationService.show(
        simulated: source == LocationSource.mock,
      );
    } catch (_) {
      notificationsAvailable = false;
    }

    if (session != _session || _service != service) return;
    state = state.copyWith(
      status: TrackingStatus.tracking,
      clearError: true,
      notificationsAvailable: notificationsAvailable,
    );
  }

  Future<void> _stop(int session) async {
    if (session != _session) return;
    await _releaseActiveAndHide();
    if (session != _session) return;
    state = state.copyWith(status: TrackingStatus.stopped, clearError: true);
  }

  Future<void> _fail(
    int session,
    LocationService service,
    TrackingStatus status,
    String message,
  ) async {
    if (session != _session || _service != service) return;
    await _releaseActiveAndHide();
    if (session != _session) return;
    state = state.copyWith(status: status, errorMessage: message);
  }

  Future<void> _handleStreamError(
    int session,
    LocationService service,
    Object error,
  ) async {
    if (session != _session || _service != service) return;
    _session++;
    await _enqueue(() async {
      if (_service != service) return;
      final status = _statusFor(error);
      final message = _messageFor(error);
      await _releaseActiveAndHide();
      state = state.copyWith(status: status, errorMessage: message);
    });
  }

  Future<void> _releaseActiveAndHide() async {
    final subscription = _subscription;
    _subscription = null;
    final service = _service;
    _service = null;

    await subscription?.cancel();
    if (service != null) {
      try {
        await service.stop();
      } catch (_) {
        // Continue cleanup; the next start will report a fresh failure.
      }
    }
    try {
      await _notificationService.hide();
    } catch (_) {
      // Notification cleanup is best-effort.
    }
  }

  void _onSample(int session, LocationService service, LocationSample sample) {
    if (session != _session || _service != service) return;
    if (sample.source != state.source) return;

    final previous = state.latest;
    if (previous != null &&
        previous.source == sample.source &&
        sample.capturedAt.isBefore(previous.capturedAt)) {
      // Keep the newest reading only; ignore an out-of-order delivery.
      return;
    }

    state = state.copyWith(
      latest: sample,
      samplesReceived: state.samplesReceived + 1,
      firstSampleAt: state.firstSampleAt ?? sample.capturedAt,
      lastSampleAt: sample.capturedAt,
    );
  }

  TrackingStatus _statusFor(Object error) {
    if (error is LocationPermissionDeniedException) {
      return TrackingStatus.permissionDenied;
    }
    if (error is LocationPermissionPermanentlyDeniedException) {
      return TrackingStatus.permissionDeniedForever;
    }
    if (error is LocationServicesDisabledException) {
      return TrackingStatus.servicesDisabled;
    }
    return TrackingStatus.error;
  }

  String _messageFor(Object error) {
    if (error is LocationException) return error.message;
    return 'Location tracking stopped because of an unexpected error.';
  }

  // ---------------------------------------------------------------------------
  // Debug-only simulation controls. All entry points are gated by the
  // compile-time debug flag and the active source, so release builds cannot
  // reach them even if called programmatically.
  // ---------------------------------------------------------------------------

  bool get _mockControlsEnabled =>
      AppConfig.debugToolsEnabled && state.source == LocationSource.mock;

  MockLocationService? get _mockService {
    final service = ref.read(mockLocationServiceProvider);
    return service is MockLocationService ? service : null;
  }

  LatLng? get mockOrigin => _mockControlsEnabled ? _mockService?.origin : null;

  double? get mockNorthMeters =>
      _mockControlsEnabled ? _mockService?.northMeters : null;

  double? get mockEastMeters =>
      _mockControlsEnabled ? _mockService?.eastMeters : null;

  void moveMockByMeters({double northMeters = 0, double eastMeters = 0}) {
    if (!_mockControlsEnabled) return;
    _mockService?.moveByMeters(
      northMeters: northMeters,
      eastMeters: eastMeters,
    );
  }

  void setMockOffsetFromOrigin({
    double northMeters = 0,
    double eastMeters = 0,
  }) {
    if (!_mockControlsEnabled) return;
    _mockService?.setOffsetFromOrigin(
      northMeters: northMeters,
      eastMeters: eastMeters,
    );
  }

  void resetMockOffset() {
    if (!_mockControlsEnabled) return;
    _mockService?.resetOffset();
  }

  bool setMockOrigin({required double latitude, required double longitude}) {
    if (!_mockControlsEnabled) return false;
    if (latitude < -90 || latitude > 90) return false;
    if (longitude < -180 || longitude > 180) return false;
    final service = _mockService;
    if (service == null) return false;
    service.setOrigin(LatLng(latitude, longitude));
    return true;
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final completer = Completer<void>();
    _serial = _serial.then((_) async {
      try {
        await action();
        if (!completer.isCompleted) completer.complete();
      } catch (error, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      }
    });
    return completer.future;
  }
}

final locationTrackingControllerProvider =
    NotifierProvider<LocationTrackingController, TrackingState>(
      LocationTrackingController.new,
    );
