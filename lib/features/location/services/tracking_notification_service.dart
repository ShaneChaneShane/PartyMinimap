import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../core/config/app_config.dart';

/// Shows the visible, ongoing "tracking is active" notification.
///
/// geolocator_android 5.3.1 starts a foreground service but creates its own
/// notification channel with `IMPORTANCE_NONE`, which hides that notification.
/// To meet the Phase 1 persistent-notification requirement this service adds a
/// separate low-importance ongoing notification while tracking. The foreground
/// service still comes from geolocator. iOS has no equivalent plugin
/// notification here (the real service uses an in-use location configuration).
abstract interface class TrackingNotificationService {
  /// Returns whether the visible notification is available/shown. A false
  /// result must not stop tracking (notification denial is non-blocking).
  Future<bool> show({required bool simulated});

  Future<void> hide();

  Future<void> dispose();
}

class LocalTrackingNotificationService implements TrackingNotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  Future<void>? _initialization;
  bool _disposed = false;

  @override
  Future<bool> show({required bool simulated}) async {
    if (_disposed) return false;
    if (defaultTargetPlatform != TargetPlatform.android) return true;

    try {
      await _ensureInitialized();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final granted = await android?.requestNotificationsPermission();
      if (granted == false) return false;

      await _plugin.show(
        id: AppConfig.trackingNotificationId,
        title: simulated
            ? AppConfig.simulatedNotificationTitle
            : AppConfig.trackingNotificationTitle,
        body: simulated
            ? AppConfig.simulatedNotificationBody
            : AppConfig.trackingNotificationBody,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AppConfig.trackingChannelId,
            AppConfig.trackingChannelName,
            channelDescription: AppConfig.trackingChannelDescription,
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            showWhen: false,
            playSound: false,
            enableVibration: false,
            category: AndroidNotificationCategory.locationSharing,
            icon: '@drawable/ic_stat_tracking',
          ),
        ),
      );
      return true;
    } catch (_) {
      // Never make notification display failure block location tracking.
      return false;
    }
  }

  @override
  Future<void> hide() async {
    if (_disposed) return;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _ensureInitialized();
      await _plugin.cancel(id: AppConfig.trackingNotificationId);
    } catch (_) {
      // Best-effort cleanup.
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    await hide();
    _disposed = true;
  }

  Future<void> _ensureInitialized() {
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@drawable/ic_stat_tracking'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
      ),
    );
    await _plugin.initialize(settings: settings);

    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          AppConfig.trackingChannelId,
          AppConfig.trackingChannelName,
          description: AppConfig.trackingChannelDescription,
          importance: Importance.low,
          playSound: false,
          enableVibration: false,
          showBadge: false,
        ),
      );
    }
  }
}
