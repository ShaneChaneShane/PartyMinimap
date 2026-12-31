import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/utils/format.dart';
import '../../../debug/screens/debug_screen.dart';
import '../../location/models/location_sample.dart';
import '../../location/models/tracking_state.dart';
import '../../location/providers/location_providers.dart';
import '../../location/widgets/tracking_panel.dart';
import '../widgets/device_location_marker.dart';

/// Map and tracking UI. The map camera is user-controlled after one automatic
/// recenter on the first fix of each tracking session.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  static const int _mapInteractionFlags =
      InteractiveFlag.all & ~InteractiveFlag.rotate;

  final MapController _mapController = MapController();
  late final NetworkTileProvider _tileProvider;

  bool _mapReady = false;
  bool _recenterOnNextFix = false;

  @override
  void initState() {
    super.initState();
    _tileProvider = NetworkTileProvider(
      cachingProvider: BuiltInMapCachingProvider.getOrCreateInstance(
        maxCacheSize: 100 * 1024 * 1024,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tracking = ref.watch(locationTrackingControllerProvider);
    final latest = tracking.latest;

    ref.listen<TrackingState>(locationTrackingControllerProvider, (
      previous,
      next,
    ) {
      if (next.status == TrackingStatus.starting &&
          previous?.status != TrackingStatus.starting) {
        _recenterOnNextFix = true;
      }
    });

    ref.listen<LocationSample?>(
      locationTrackingControllerProvider.select((state) => state.latest),
      (previous, next) {
        if (next != null && _recenterOnNextFix) _maybeRecenter();
      },
    );

    final inaccurate =
        latest != null &&
        !latest.isAccurateForSeparation(AppConfig.maxReliableAccuracyMeters);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConfig.appName),
        actions: [
          if (AppConfig.debugToolsEnabled)
            IconButton(
              icon: const Icon(Icons.bug_report_outlined),
              tooltip: 'Debug tools',
              onPressed: _openDebug,
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: AppConfig.defaultMapCenter,
                    initialZoom: AppConfig.defaultMapZoom,
                    minZoom: AppConfig.minMapZoom,
                    maxZoom: AppConfig.maxMapZoom,
                    backgroundColor: const Color(0xFFE6E2DA),
                    keepAlive: true,
                    interactionOptions: const InteractionOptions(
                      flags: _mapInteractionFlags,
                    ),
                    onMapReady: _handleMapReady,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: AppConfig.osmTileUrlTemplate,
                      userAgentPackageName: AppConfig.userAgentPackageName,
                      tileProvider: _tileProvider,
                      maxZoom: AppConfig.maxMapZoom,
                    ),
                    if (latest != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: latest.position,
                            width: 90,
                            height: 60,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _showSampleDetails(latest),
                              child: DeviceLocationMarker(
                                sample: latest,
                                isInaccurate: inaccurate,
                              ),
                            ),
                          ),
                        ],
                      ),
                    SimpleAttributionLayer(
                      alignment: Alignment.bottomRight,
                      builder: (context) {
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            unawaited(
                              ref
                                  .read(systemSettingsServiceProvider)
                                  .openUrl(
                                    Uri.parse(AppConfig.osmCopyrightUrl),
                                  ),
                            );
                          },
                          child: const Text(
                            AppConfig.osmAttributionText,
                            style: TextStyle(
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  right: 64,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _mapNotices(tracking),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: FloatingActionButton.small(
                    heroTag: 'map-recenter',
                    tooltip: 'Recenter on my location',
                    onPressed: latest == null
                        ? null
                        : () => _moveMap(
                            latest.position,
                            AppConfig.trackingMapZoom,
                          ),
                    child: const Icon(Icons.my_location),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.48,
              ),
              child: const SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: TrackingPanel(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _mapNotices(TrackingState tracking) {
    final notices = <Widget>[];
    final latest = tracking.latest;

    if (tracking.isActive && latest == null) {
      notices.add(
        _MapNotice(
          icon: Icons.gps_fixed,
          text: tracking.status == TrackingStatus.starting
              ? 'Starting location tracking…'
              : 'Waiting for the first GPS fix…',
        ),
      );
    }

    if (latest != null &&
        !latest.isAccurateForSeparation(AppConfig.maxReliableAccuracyMeters)) {
      notices.add(
        _MapNotice(
          icon: Icons.warning_amber_rounded,
          text: AppConfig.debugToolsEnabled
              ? 'Low GPS accuracy (${latest.accuracyMeters.toStringAsFixed(1)} m)'
              : 'Low GPS accuracy',
        ),
      );
    }

    if (tracking.source == LocationSource.mock) {
      notices.add(
        const _MapNotice(
          icon: Icons.science_outlined,
          text: 'Simulated location',
        ),
      );
    }

    return notices;
  }

  void _handleMapReady() {
    _mapReady = true;
    _maybeRecenter();
  }

  void _maybeRecenter() {
    if (!mounted || !_mapReady || !_recenterOnNextFix) return;
    final latest = ref.read(locationTrackingControllerProvider).latest;
    if (latest == null) return;
    _recenterOnNextFix = false;
    _moveMap(latest.position, AppConfig.trackingMapZoom);
  }

  void _moveMap(LatLng position, double zoom) {
    if (!_mapReady) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _mapController.move(position, zoom);
    });
  }

  void _openDebug() {
    if (!AppConfig.debugToolsEnabled) return;
    unawaited(
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const DebugScreen())),
    );
  }

  void _showSampleDetails(LocationSample sample) {
    final debug = AppConfig.debugToolsEnabled;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Latest location'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Source: ${sample.source.label}'),
              const SizedBox(height: 4),
              Text('Captured: ${formatLocalDateTime(sample.capturedAt)}'),
              const SizedBox(height: 4),
              if (debug) ...[
                Text('Accuracy: ${_formatAccuracy(sample.accuracyMeters)}'),
                const SizedBox(height: 4),
                Text('Speed: ${_formatSpeed(sample.speedMps)}'),
              ] else
                Text(
                  sample.isAccurateForSeparation(
                        AppConfig.maxReliableAccuracyMeters,
                      )
                      ? 'GPS accuracy: normal'
                      : 'GPS accuracy: low',
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  String _formatAccuracy(double meters) =>
      meters.isFinite ? '${meters.toStringAsFixed(1)} m' : 'unknown';

  String _formatSpeed(double? metersPerSecond) => metersPerSecond == null
      ? 'not reported'
      : '${metersPerSecond.toStringAsFixed(1)} m/s';
}

class _MapNotice extends StatelessWidget {
  const _MapNotice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      elevation: 2,
      borderRadius: BorderRadius.circular(20),
      color: colors.surface.withValues(alpha: 0.94),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: colors.primary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                style: Theme.of(context).textTheme.labelMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
