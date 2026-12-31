import 'package:material_ui/material_ui.dart';

import '../../location/models/location_sample.dart';

/// Current-device marker. No accuracy circle or connecting line is drawn.
class DeviceLocationMarker extends StatelessWidget {
  const DeviceLocationMarker({
    super.key,
    required this.sample,
    required this.isInaccurate,
  });

  final LocationSample sample;
  final bool isInaccurate;

  @override
  Widget build(BuildContext context) {
    final simulated = sample.source == LocationSource.mock;
    final color = simulated
        ? const Color(0xFF6A1B9A)
        : isInaccurate
        ? const Color(0xFFE65100)
        : const Color(0xFF1565C0);
    final badge = simulated ? 'SIM' : (isInaccurate ? 'GPS?' : 'YOU');

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [
              BoxShadow(
                color: Color(0x55000000),
                blurRadius: 5,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(Icons.my_location, color: Colors.white, size: 18),
        ),
        const SizedBox(height: 2),
        DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            child: Text(
              badge,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
