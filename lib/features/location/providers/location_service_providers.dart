import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/services/system_settings_service.dart';
import '../services/location_service.dart';
import '../services/mock_location_service.dart';
import '../services/real_location_service.dart';
import '../services/tracking_notification_service.dart';

/// Real and simulated services are interchangeable and outlive map widgets.
final realLocationServiceProvider = Provider<LocationService>((ref) {
  final service = RealLocationService();
  ref.onDispose(() => unawaited(service.dispose()));
  return service;
});

/// Debug-only provider. Release builds have no UI path and this also throws if
/// the provider is ever read in a release build.
final mockLocationServiceProvider = Provider<LocationService>((ref) {
  if (!AppConfig.debugToolsEnabled) {
    throw UnsupportedError('Mock location is only available in debug builds.');
  }
  final service = MockLocationService();
  ref.onDispose(() => unawaited(service.dispose()));
  return service;
});

final trackingNotificationServiceProvider =
    Provider<TrackingNotificationService>((ref) {
      final service = LocalTrackingNotificationService();
      ref.onDispose(() => unawaited(service.dispose()));
      return service;
    });

final systemSettingsServiceProvider = Provider<SystemSettingsService>(
  (ref) => const PlatformSystemSettingsService(),
);
