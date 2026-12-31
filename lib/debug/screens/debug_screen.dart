import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/format.dart';
import '../../features/alerts/widgets/alarm_test_controls.dart';
import '../../features/location/models/location_sample.dart';
import '../../features/location/models/tracking_state.dart';
import '../../features/location/providers/location_providers.dart';
import '../../features/location/services/mock_location_service.dart';
import '../../features/location/widgets/tracking_explanation_dialog.dart';

/// Debug-only technical panel: GPS metrics, simulator and local alarm test.
class DebugScreen extends ConsumerStatefulWidget {
  const DebugScreen({super.key});

  @override
  ConsumerState<DebugScreen> createState() => _DebugScreenState();
}

class _DebugScreenState extends ConsumerState<DebugScreen> {
  late final TextEditingController _latitudeController;
  late final TextEditingController _longitudeController;
  String? _originError;

  @override
  void initState() {
    super.initState();
    var origin = AppConfig.defaultMockOrigin;
    if (AppConfig.debugToolsEnabled) {
      final service = ref.read(mockLocationServiceProvider);
      if (service is MockLocationService) {
        origin = service.origin;
      }
    }
    _latitudeController = TextEditingController(
      text: origin.latitude.toStringAsFixed(6),
    );
    _longitudeController = TextEditingController(
      text: origin.longitude.toStringAsFixed(6),
    );
  }

  @override
  void dispose() {
    _latitudeController.dispose();
    _longitudeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.debugToolsEnabled) {
      return const Scaffold(
        body: Center(
          child: Text('Debug tools are unavailable in release builds.'),
        ),
      );
    }

    final tracking = ref.watch(locationTrackingControllerProvider);
    final controller = ref.read(locationTrackingControllerProvider.notifier);
    final mockSource = tracking.source == LocationSource.mock;
    final mockTracking = mockSource && tracking.isActive;

    return Scaffold(
      appBar: AppBar(title: const Text('Debug tools')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _card(
            context,
            title: 'Tracking',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Status: ${_statusLabel(tracking.status)} · '
                  'Source: ${tracking.source.label}',
                ),
                const SizedBox(height: 6),
                Text(
                  'Switching source restarts tracking and cancels the previous '
                  'subscription.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (tracking.errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    tracking.errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Press Start real GPS to retry, or use the map screen '
                    'buttons to open system settings.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (tracking.isActive && !tracking.notificationsAvailable) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Notifications are off; the ongoing notification cannot be '
                    'shown. Tracking itself continues.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => startTrackingFromUi(
                        context,
                        ref,
                        LocationSource.real,
                      ),
                      icon: const Icon(Icons.gps_fixed),
                      label: Text(
                        tracking.source == LocationSource.real &&
                                tracking.isActive
                            ? 'Restart real GPS'
                            : 'Start real GPS',
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => startTrackingFromUi(
                        context,
                        ref,
                        LocationSource.mock,
                      ),
                      icon: const Icon(Icons.science_outlined),
                      label: Text(
                        mockTracking
                            ? 'Restart simulated tracking'
                            : 'Start simulated tracking',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: tracking.isActive
                          ? () async {
                              await controller.stop();
                            }
                          : null,
                      icon: const Icon(Icons.stop_circle_outlined),
                      label: const Text('Stop tracking'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _card(
            context,
            title: 'Latest sample',
            child: _latestSampleContent(context, tracking),
          ),
          const SizedBox(height: 8),
          _card(
            context,
            title: 'Simulated movement',
            child: _simulatorContent(
              context,
              tracking,
              controller,
              mockSource: mockSource,
              mockTracking: mockTracking,
            ),
          ),
          const SizedBox(height: 8),
          const AlarmTestControls(),
          const SizedBox(height: 16),
          Text(
            'Debug panel: raw coordinates and controls are not present in '
            'release builds.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _latestSampleContent(BuildContext context, TrackingState tracking) {
    final latest = tracking.latest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (latest == null)
          Text(
            tracking.isActive
                ? 'Waiting for the first location sample…'
                : 'No sample yet. Start tracking to receive one.',
          )
        else ...[
          _metricRow(context, 'Source', latest.source.label),
          _metricRow(
            context,
            'Accuracy',
            _formatAccuracy(latest.accuracyMeters),
          ),
          _metricRow(context, 'Speed', _formatSpeed(latest.speedMps)),
          _metricRow(
            context,
            'Captured at',
            formatLocalDateTime(latest.capturedAt),
          ),
          _metricRow(
            context,
            'Position',
            '${latest.latitude.toStringAsFixed(6)}, '
                '${latest.longitude.toStringAsFixed(6)}',
          ),
        ],
        const Divider(height: 20),
        _metricRow(
          context,
          'Updates received',
          tracking.samplesReceived.toString(),
        ),
        _metricRow(
          context,
          'First sample',
          tracking.firstSampleAt == null
              ? '—'
              : formatLocalDateTime(tracking.firstSampleAt!),
        ),
        _metricRow(
          context,
          'Last sample',
          tracking.lastSampleAt == null
              ? '—'
              : formatLocalDateTime(tracking.lastSampleAt!),
        ),
        const SizedBox(height: 4),
        Text(
          'Only the latest sample is kept; counters are bounded.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _simulatorContent(
    BuildContext context,
    TrackingState tracking,
    LocationTrackingController controller, {
    required bool mockSource,
    required bool mockTracking,
  }) {
    final controlsEnabled = mockTracking;
    final origin = controller.mockOrigin;
    final north = controller.mockNorthMeters;
    final east = controller.mockEastMeters;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          controlsEnabled
              ? 'Simulated tracking is running. Every movement emits a fresh '
                    'sample with a new capture time.'
              : mockSource
              ? 'Simulated tracking is stopped. Start or restart it to '
                    'enable movement.'
              : 'Start simulated tracking to enable movement and offset '
                    'controls.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Origin: ${origin == null ? 'start simulated tracking' : '${origin.latitude.toStringAsFixed(6)}, ${origin.longitude.toStringAsFixed(6)}'}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        Text(
          'Current offset: ${north == null || east == null ? '—' : 'N ${north.toStringAsFixed(1)} m, E ${east.toStringAsFixed(1)} m'}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _moveButton(
              context,
              controller,
              enabled: controlsEnabled,
              label: 'North +1 m',
              northMeters: 1,
            ),
            _moveButton(
              context,
              controller,
              enabled: controlsEnabled,
              label: 'South -1 m',
              northMeters: -1,
            ),
            _moveButton(
              context,
              controller,
              enabled: controlsEnabled,
              label: 'East +1 m',
              eastMeters: 1,
            ),
            _moveButton(
              context,
              controller,
              enabled: controlsEnabled,
              label: 'West -1 m',
              eastMeters: -1,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Known offsets (north of origin; resets east/west):',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final meters in const [2, 5, 10, 30, 100])
              OutlinedButton(
                onPressed: controlsEnabled
                    ? () {
                        setState(() {
                          controller.setMockOffsetFromOrigin(
                            northMeters: meters.toDouble(),
                          );
                        });
                      }
                    : null,
                child: Text('$meters m N'),
              ),
            OutlinedButton(
              onPressed: controlsEnabled
                  ? () {
                      setState(controller.resetMockOffset);
                    }
                  : null,
              child: const Text('Reset to origin'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text('Synthetic origin', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _latitudeController,
                enabled: mockSource,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Latitude',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _longitudeController,
                enabled: mockSource,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Longitude',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        if (_originError != null) ...[
          const SizedBox(height: 6),
          Text(
            _originError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: mockSource ? () => _applyOrigin(controller) : null,
          icon: const Icon(Icons.place_outlined),
          label: const Text('Apply origin'),
        ),
        const SizedBox(height: 6),
        Text(
          'The origin is fixed until changed here; it is not a real GPS reading.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _moveButton(
    BuildContext context,
    LocationTrackingController controller, {
    required bool enabled,
    required String label,
    double northMeters = 0,
    double eastMeters = 0,
  }) {
    return OutlinedButton(
      onPressed: enabled
          ? () {
              setState(() {
                controller.moveMockByMeters(
                  northMeters: northMeters,
                  eastMeters: eastMeters,
                );
              });
            }
          : null,
      child: Text(label),
    );
  }

  void _applyOrigin(LocationTrackingController controller) {
    final latitude = double.tryParse(_latitudeController.text.trim());
    final longitude = double.tryParse(_longitudeController.text.trim());
    if (latitude == null ||
        !latitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude == null ||
        !longitude.isFinite ||
        longitude < -180 ||
        longitude > 180) {
      setState(() {
        _originError = 'Latitude must be between -90 and 90; longitude between -180 and 180.';
      });
      return;
    }

    final accepted = controller.setMockOrigin(
      latitude: latitude,
      longitude: longitude,
    );
    setState(() {
      _originError = accepted
          ? null
          : 'Start simulated tracking before changing the origin.';
    });
  }

  Widget _metricRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Widget _card(
    BuildContext context, {
    required String title,
    required Widget child,
  }) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }

  String _formatAccuracy(double meters) {
    final text = meters.isFinite ? '${meters.toStringAsFixed(1)} m' : 'unknown';
    if (!meters.isFinite || meters > AppConfig.maxReliableAccuracyMeters) {
      return '$text (inaccurate; > '
          '${AppConfig.maxReliableAccuracyMeters.toStringAsFixed(0)} m)';
    }
    return text;
  }

  String _formatSpeed(double? metersPerSecond) => metersPerSecond == null
      ? 'not reported'
      : '${metersPerSecond.toStringAsFixed(1)} m/s';

  String _statusLabel(TrackingStatus status) {
    switch (status) {
      case TrackingStatus.stopped:
        return 'Stopped';
      case TrackingStatus.starting:
        return 'Starting';
      case TrackingStatus.tracking:
        return 'Tracking';
      case TrackingStatus.permissionDenied:
        return 'Permission denied';
      case TrackingStatus.permissionDeniedForever:
        return 'Permission permanently denied';
      case TrackingStatus.servicesDisabled:
        return 'Location services disabled';
      case TrackingStatus.error:
        return 'Error';
    }
  }
}
