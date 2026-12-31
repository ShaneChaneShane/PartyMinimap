import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/utils/format.dart';
import '../models/location_sample.dart';
import '../models/tracking_state.dart';
import '../providers/location_providers.dart';
import 'tracking_explanation_dialog.dart';

/// Bottom panel on the map screen. Shows status and owns Start/Stop actions.
class TrackingPanel extends ConsumerWidget {
  const TrackingPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracking = ref.watch(locationTrackingControllerProvider);
    final controller = ref.read(locationTrackingControllerProvider.notifier);
    final colors = Theme.of(context).colorScheme;
    final latest = tracking.latest;
    final inaccurate =
        latest != null &&
        !latest.isAccurateForSeparation(AppConfig.maxReliableAccuracyMeters);

    final (statusLabel, statusColors) = _statusPresentation(tracking, colors);
    final detail = _detailText(tracking);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.location_searching, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Location tracking',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: statusColors.$1,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      statusLabel,
                      style: Theme.of(context).textTheme.labelMedium
                          ?.copyWith(color: statusColors.$2),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(detail, style: Theme.of(context).textTheme.bodyMedium),
            if (tracking.isActive && !tracking.notificationsAvailable) ...[
              const SizedBox(height: 8),
              _inlineWarning(
                context,
                'Notifications are off, so the ongoing tracking notification '
                'cannot be shown. Tracking is not blocked.',
              ),
            ],
            if (inaccurate) ...[
              const SizedBox(height: 8),
              _inlineWarning(
                context,
                AppConfig.debugToolsEnabled
                    ? 'GPS accuracy is low (${latest.accuracyMeters.toStringAsFixed(1)} m). '
                          'The marker may be imprecise.'
                    : 'GPS accuracy is low. The marker may be imprecise.',
              ),
            ],
            if (tracking.source == LocationSource.mock) ...[
              const SizedBox(height: 8),
              _inlineWarning(
                context,
                'Simulated location (debug only). No real GPS reading is used.',
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _actions(context, ref, tracking, controller),
            ),
            const SizedBox(height: 6),
            Text(
              'Local technical test: nothing is uploaded and no location '
              'history is stored.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _actions(
    BuildContext context,
    WidgetRef ref,
    TrackingState tracking,
    LocationTrackingController controller,
  ) {
    if (tracking.isActive) {
      return [
        FilledButton.tonalIcon(
          onPressed: () async {
            await controller.stop();
          },
          icon: const Icon(Icons.stop_circle_outlined),
          label: const Text('Stop tracking'),
        ),
      ];
    }

    final tryAgain = FilledButton.icon(
      onPressed: () => startTrackingFromUi(context, ref, LocationSource.real),
      icon: const Icon(Icons.play_arrow),
      label: Text(
        tracking.status == TrackingStatus.stopped
            ? 'Start tracking'
            : 'Try again',
      ),
    );

    switch (tracking.status) {
      case TrackingStatus.permissionDeniedForever:
        return [
          FilledButton.icon(
            onPressed: () => _openSettings(context, ref, openAppSettings: true),
            icon: const Icon(Icons.settings),
            label: const Text('Open app settings'),
          ),
          OutlinedButton(
            onPressed: () =>
                startTrackingFromUi(context, ref, LocationSource.real),
            child: const Text('Try again'),
          ),
        ];
      case TrackingStatus.servicesDisabled:
        return [
          FilledButton.icon(
            onPressed: () =>
                _openSettings(context, ref, openAppSettings: false),
            icon: const Icon(Icons.location_on_outlined),
            label: const Text('Open location settings'),
          ),
          OutlinedButton(
            onPressed: () =>
                startTrackingFromUi(context, ref, LocationSource.real),
            child: const Text('Try again'),
          ),
        ];
      case TrackingStatus.permissionDenied:
      case TrackingStatus.error:
      case TrackingStatus.stopped:
        return [tryAgain];
      case TrackingStatus.starting:
      case TrackingStatus.tracking:
        return const [];
    }
  }

  Future<void> _openSettings(
    BuildContext context,
    WidgetRef ref, {
    required bool openAppSettings,
  }) async {
    final settings = ref.read(systemSettingsServiceProvider);
    final opened = openAppSettings
        ? await settings.openAppSettings()
        : await settings.openLocationSettings();
    if (!context.mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open the system settings.')),
    );
  }

  String _detailText(TrackingState tracking) {
    switch (tracking.status) {
      case TrackingStatus.stopped:
        return 'Tracking is off. Location is not being requested.';
      case TrackingStatus.starting:
        return 'Starting tracking and checking permissions…';
      case TrackingStatus.tracking:
        final latest = tracking.latest;
        if (latest == null) {
          return 'Waiting for the first GPS fix…';
        }
        return '${tracking.source.label} · updates ${tracking.samplesReceived} '
            '· last fix ${formatLocalClock(latest.capturedAt)}';
      case TrackingStatus.permissionDenied:
      case TrackingStatus.permissionDeniedForever:
      case TrackingStatus.servicesDisabled:
      case TrackingStatus.error:
        return tracking.errorMessage ?? 'Location tracking needs attention.';
    }
  }

  (String, (Color, Color)) _statusPresentation(
    TrackingState tracking,
    ColorScheme colors,
  ) {
    switch (tracking.status) {
      case TrackingStatus.stopped:
        return (
          'Off',
          (colors.surfaceContainerHighest, colors.onSurfaceVariant),
        );
      case TrackingStatus.starting:
      case TrackingStatus.tracking:
        return (
          tracking.status == TrackingStatus.starting ? 'Starting' : 'Tracking',
          (colors.primaryContainer, colors.onPrimaryContainer),
        );
      case TrackingStatus.permissionDenied:
      case TrackingStatus.permissionDeniedForever:
      case TrackingStatus.servicesDisabled:
      case TrackingStatus.error:
        return (
          'Needs attention',
          (colors.errorContainer, colors.onErrorContainer),
        );
    }
  }

  Widget _inlineWarning(BuildContext context, String message) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              size: 18,
              color: colors.onTertiaryContainer,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onTertiaryContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
