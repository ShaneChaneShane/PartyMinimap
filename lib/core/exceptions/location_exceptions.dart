/// Friendly, structured location failures produced by the local
/// [LocationService] implementations and mapped to UI states by the controller.
sealed class LocationException implements Exception {
  const LocationException(this.message);

  final String message;

  @override
  String toString() => message;
}

final class LocationPermissionDeniedException extends LocationException {
  const LocationPermissionDeniedException()
    : super('Location permission was denied.');
}

final class LocationPermissionPermanentlyDeniedException
    extends LocationException {
  const LocationPermissionPermanentlyDeniedException()
    : super(
        'Location permission is permanently denied. Enable it in Settings.',
      );
}

final class LocationServicesDisabledException extends LocationException {
  const LocationServicesDisabledException()
    : super('Location services are turned off on this device.');
}

final class LocationUnavailableException extends LocationException {
  const LocationUnavailableException([
    super.message = 'Location is unavailable.',
  ]);
}
