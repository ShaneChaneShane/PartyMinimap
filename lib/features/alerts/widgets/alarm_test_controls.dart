import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/alarm_controller.dart';
import '../models/alarm_state.dart';

/// Debug-only local alarm test. It validates foreground sound and vibration,
/// not FCM delivery or background notifications.
class AlarmTestControls extends ConsumerWidget {
  const AlarmTestControls({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(alarmControllerProvider);
    final controller = ref.read(alarmControllerProvider.notifier);
    final active = state.isActive;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Alarm test',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (active)
                  Chip(
                    label: Text(_phaseLabel(state.phase)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Local foreground proof only: about five seconds of the bundled '
              'comedic sound and a predefined vibration pattern. No push/FCM '
              'delivery is involved. Stop dismisses both.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: active
                      ? null
                      : () async {
                          await controller.playTestSound();
                        },
                  icon: const Icon(Icons.music_note),
                  label: const Text('Test Sound'),
                ),
                OutlinedButton.icon(
                  onPressed: active
                      ? null
                      : () async {
                          await controller.playTestVibration();
                        },
                  icon: const Icon(Icons.vibration),
                  label: const Text('Test Vibration'),
                ),
                FilledButton.icon(
                  onPressed: active
                      ? null
                      : () async {
                          await controller.playTestAlarm();
                        },
                  icon: const Icon(Icons.campaign_outlined),
                  label: const Text('Test Alarm'),
                ),
                OutlinedButton.icon(
                  onPressed: active
                      ? () async {
                          await controller.stop();
                        }
                      : null,
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: const Text('Stop'),
                ),
              ],
            ),
            if (state.message != null) ...[
              const SizedBox(height: 8),
              Text(state.message!),
            ],
          ],
        ),
      ),
    );
  }

  String _phaseLabel(AlarmPhase phase) {
    switch (phase) {
      case AlarmPhase.idle:
        return 'Idle';
      case AlarmPhase.sound:
        return 'Playing sound';
      case AlarmPhase.vibration:
        return 'Playing vibration';
      case AlarmPhase.combined:
        return 'Playing sound + vibration';
    }
  }
}
