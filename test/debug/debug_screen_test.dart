import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:party_minimap/debug/screens/debug_screen.dart';
import 'package:party_minimap/features/alerts/controllers/alarm_controller.dart';
import 'package:party_minimap/features/location/models/location_sample.dart';
import 'package:party_minimap/features/location/providers/location_providers.dart';
import 'package:party_minimap/features/location/services/mock_location_service.dart';

import '../helpers/test_fakes.dart';

Widget _app({
  required MockLocationService mock,
  required FakeLocationService real,
  required FakeNotificationService notification,
  required FakeAlarmService alarm,
}) {
  return ProviderScope(
    overrides: [
      mockLocationServiceProvider.overrideWithValue(mock),
      realLocationServiceProvider.overrideWithValue(real),
      trackingNotificationServiceProvider.overrideWithValue(notification),
      alarmServiceProvider.overrideWithValue(alarm),
    ],
    child: const MaterialApp(home: DebugScreen()),
  );
}

void main() {
  testWidgets('mock tracking emits samples and movement controls update the '
      'latest sample', (tester) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mock = MockLocationService(
      origin: const LatLng(51.5074, -0.1278),
      samplePeriod: const Duration(hours: 1),
    );
    addTearDown(mock.dispose);
    final real = FakeLocationService(LocationSource.real);
    final notification = FakeNotificationService();
    final alarm = FakeAlarmService();

    await tester.pumpWidget(
      _app(mock: mock, real: real, notification: notification, alarm: alarm),
    );

    expect(find.text('Start simulated tracking'), findsOneWidget);
    expect(find.textContaining('No sample yet'), findsOneWidget);

    await tester.tap(find.text('Start simulated tracking'));
    await tester.pumpAndSettle();

    expect(mock.isRunning, isTrue);
    expect(notification.showCount, 1);
    expect(
      find.textContaining('Simulated tracking is running'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Current offset: N 0.0 m, E 0.0 m'),
      findsOneWidget,
    );
    expect(find.textContaining('Captured at'), findsOneWidget);

    await tester.ensureVisible(find.text('North +1 m'));
    await tester.tap(find.text('North +1 m'));
    await tester.pump();

    expect(
      find.textContaining('Current offset: N 1.0 m, E 0.0 m'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('10 m N'));
    await tester.tap(find.text('10 m N'));
    await tester.pump();

    expect(
      find.textContaining('Current offset: N 10.0 m, E 0.0 m'),
      findsOneWidget,
    );
  });

  testWidgets('invalid synthetic origin is rejected without changing state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mock = MockLocationService(
      origin: const LatLng(51.5074, -0.1278),
      samplePeriod: const Duration(hours: 1),
    );
    addTearDown(mock.dispose);

    await tester.pumpWidget(
      _app(
        mock: mock,
        real: FakeLocationService(LocationSource.real),
        notification: FakeNotificationService(),
        alarm: FakeAlarmService(),
      ),
    );

    await tester.tap(find.text('Start simulated tracking'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Apply origin'));
    final latitudeField = find.widgetWithText(TextField, 'Latitude');
    await tester.ensureVisible(latitudeField);
    await tester.enterText(latitudeField, '999');
    await tester.tap(find.text('Apply origin'));
    await tester.pump();

    expect(
      find.textContaining('Latitude must be between -90 and 90'),
      findsOneWidget,
    );
    expect(mock.origin.latitude, 51.5074);
  });
}
