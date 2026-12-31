import 'location_sample.dart';

enum TrackingStatus {
  stopped,
  starting,
  tracking,
  permissionDenied,
  permissionDeniedForever,
  servicesDisabled,
  error,
}

/// Reactive view of the app-level tracking session. It is intentionally small:
/// one latest sample and bounded counters, never a location history.
class TrackingState {
  const TrackingState({
    this.status = TrackingStatus.stopped,
    this.source = LocationSource.real,
    this.latest,
    this.errorMessage,
    this.samplesReceived = 0,
    this.firstSampleAt,
    this.lastSampleAt,
    this.notificationsAvailable = true,
  });

  final TrackingStatus status;
  final LocationSource source;
  final LocationSample? latest;
  final String? errorMessage;

  /// Bounded counters used to demonstrate background updates.
  final int samplesReceived;
  final DateTime? firstSampleAt;
  final DateTime? lastSampleAt;

  /// False when the OS notification permission or notification display failed.
  /// Tracking itself still continues; notification denial is never blocking.
  final bool notificationsAvailable;

  bool get isActive =>
      status == TrackingStatus.starting || status == TrackingStatus.tracking;

  bool get isTracking => status == TrackingStatus.tracking;

  bool get hasFix => latest != null;

  TrackingState copyWith({
    TrackingStatus? status,
    LocationSource? source,
    LocationSample? latest,
    String? errorMessage,
    bool clearError = false,
    int? samplesReceived,
    DateTime? firstSampleAt,
    DateTime? lastSampleAt,
    bool? notificationsAvailable,
  }) {
    return TrackingState(
      status: status ?? this.status,
      source: source ?? this.source,
      latest: latest ?? this.latest,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      samplesReceived: samplesReceived ?? this.samplesReceived,
      firstSampleAt: firstSampleAt ?? this.firstSampleAt,
      lastSampleAt: lastSampleAt ?? this.lastSampleAt,
      notificationsAvailable:
          notificationsAvailable ?? this.notificationsAvailable,
    );
  }
}
