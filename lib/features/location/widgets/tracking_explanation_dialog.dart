import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/location_sample.dart';
import '../providers/location_providers.dart';

/// Explains the local tracking behaviour before any location permission prompt.
Future<bool> showTrackingExplanationDialog(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Track your location?'),
        content: const SingleChildScrollView(
          child: Text(
            'While tracking is on, PartyMinimap uses your device location to '
            'show your position on the map and keeps an ongoing notification on '
            'Android.\n\n'
            'In this local technical test, readings stay on this device and are '
            'not uploaded or stored as history. The app will ask for location '
            'permission (and, on Android, notification permission) next.\n\n'
            'You can stop tracking at any time.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Continue'),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}

/// Starts real or simulated tracking from UI. Real tracking is always preceded
/// by the explanation dialog, before the OS permission prompts.
Future<void> startTrackingFromUi(
  BuildContext context,
  WidgetRef ref,
  LocationSource source,
) async {
  if (source == LocationSource.real) {
    final confirmed = await showTrackingExplanationDialog(context);
    if (!confirmed || !context.mounted) return;
  }
  await ref.read(locationTrackingControllerProvider.notifier).start(source);
}
