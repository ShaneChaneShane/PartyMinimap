import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:party_minimap/core/exceptions/location_exceptions.dart';
import 'package:party_minimap/features/location/models/location_sample.dart';
import 'package:party_minimap/features/location/providers/location_providers.dart';
import 'package:party_minimap/features/location/widgets/tracking_panel.dart';

import '../../helpers/test_fakes.dart';

Widget _app({
  required FakeLocationService real,
  required FakeNotificationService notification,
  required FakeSystemSettingsService settings,
}) {
  return ProviderScope(
    overrides: [
      realLocationServiceProvider.overrideWithValue(real),
      mockLocationServiceProvider.overrideWithValue(
        FakeLocationService(LocationSource.mock),
      ),
      trackingNotificationServiceProvider.overrideWithValue(notification),
      systemSettingsServiceProvider.overrideWithValue(settings),
    ],
    child: const MaterialApp(home: Scaffold(body: TrackingPanel())),
  );
}

/// The controller's queued async chain includes stream cancellation, which in
/// a widget test needs a real event-loop turn. Then pump the resulting frame.
Future<void> _settleAsyncChain(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('explains before requesting permission and shows permanent '
      'denial recovery', (tester) async {
    final real = FakeLocationService(LocationSource.real)
      ..startError = const LocationPermissionPermanentlyDeniedException();
    final notification = FakeNotificationService();
    final settings = FakeSystemSettingsService();

    await tester.pumpWidget(
      _app(real: real, notification: notification, settings: settings),
    );

    expect(find.text('Start tracking'), findsOneWidget);
    await tester.tap(find.text('Start tracking'));
    await tester.pumpAndSettle();

    expect(find.text('Track your location?'), findsOneWidget);
    // The explanation must come before the service is allowed to request OS
    // permissions.
    expect(real.startCount, 0);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await _settleAsyncChain(tester);

    expect(real.startCount, 1);
    expect(
      find.text(
        'Location permission is permanently denied. Enable it in '
        'Settings.',
      ),
      findsOneWidget,
    );
    expect(find.text('Open app settings'), findsOneWidget);
    expect(notification.showCount, 0);

    await tester.tap(find.text('Open app settings'));
    await tester.pump();
    expect(settings.appSettingsCalls, 1);
  });

  testWidgets('start and stop are wired to the tracking controller', (
    tester,
  ) async {
    final real = FakeLocationService(LocationSource.real);
    final notification = FakeNotificationService();
    final settings = FakeSystemSettingsService();

    await tester.pumpWidget(
      _app(real: real, notification: notification, settings: settings),
    );

    await tester.tap(find.text('Start tracking'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await _settleAsyncChain(tester);

    expect(real.startCount, 1);
    expect(real.hasListener, isTrue);
    expect(notification.showCount, 1);
    expect(find.text('Tracking'), findsOneWidget);
    expect(find.text('Stop tracking'), findsOneWidget);

    await tester.tap(find.text('Stop tracking'));
    await tester.pumpAndSettle();
    await _settleAsyncChain(tester);

    expect(real.hasListener, isFalse);
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('Start tracking'), findsOneWidget);
  });
}
