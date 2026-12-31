import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

/// Thin wrapper around OS actions so widgets and tests do not call plugins
/// directly.
abstract interface class SystemSettingsService {
  Future<bool> openAppSettings();

  Future<bool> openLocationSettings();

  Future<bool> openUrl(Uri uri);
}

class PlatformSystemSettingsService implements SystemSettingsService {
  const PlatformSystemSettingsService();

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<bool> openUrl(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);
}
