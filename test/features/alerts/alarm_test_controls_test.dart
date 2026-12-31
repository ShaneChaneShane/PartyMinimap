import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:party_minimap/features/alerts/controllers/alarm_controller.dart';
import 'package:party_minimap/features/alerts/services/alarm_service.dart';
import 'package:party_minimap/features/alerts/widgets/alarm_test_controls.dart';

import '../../helpers/test_fakes.dart';

Widget _app(FakeAlarmService alarm) {
  return ProviderScope(
    overrides: [
      alarmServiceProvider.overrideWithValue(alarm),
      alarmPlaybackDurationProvider.overrideWithValue(
        const Duration(seconds: 5),
      ),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: const AlarmTestControls()),
      ),
    ),
  );
}

void main() {
  testWidgets('buttons disable during playback and Stop dismisses it', (
    tester,
  ) async {
    final alarm = FakeAlarmService();
    await tester.pumpWidget(_app(alarm));

    expect(find.text('Test Sound'), findsOneWidget);
    expect(find.text('Test Vibration'), findsOneWidget);
    expect(find.text('Test Alarm'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Test Sound'),
          )
          .onPressed,
      isNotNull,
    );

    await tester.tap(find.text('Test Sound'));
    await tester.pump();

    expect(alarm.calls, contains('sound'));
    expect(find.text('Playing sound'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Test Sound'),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Test Alarm'))
          .onPressed,
      isNull,
    );

    await tester.tap(find.text('Stop'));
    await tester.pump();

    expect(alarm.calls.last, 'stop');
    expect(find.text('Playing sound'), findsNothing);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Test Sound'),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('combined alarm reports unsupported vibration messaging', (
    tester,
  ) async {
    final alarm = FakeAlarmService()
      ..alarmResult = const AlarmPlayResult(
        vibrationSupported: false,
        message: 'No vibrator was reported; playing the sound only.',
      );
    await tester.pumpWidget(_app(alarm));

    await tester.tap(find.text('Test Alarm'));
    await tester.pump();

    expect(alarm.calls, contains('alarm'));
    expect(find.text('Playing sound + vibration'), findsOneWidget);
    expect(
      find.text('No vibrator was reported; playing the sound only.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Stop'));
    await tester.pump();
  });
}
