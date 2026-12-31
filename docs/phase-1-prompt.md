# Phase 1 — Local technical proof of concept

Act as the implementation agent for PartyMinimap. Read AGENTS.md (or AGENT.md) in the repository root and inspect the existing Flutter project before editing. Implement this phase in the existing repository, not a new project. The goal is to establish technical feasibility on Android with no backend, while preserving iOS-compatible abstractions. Do not implement later phases.

## 1. Inspect and establish a baseline
Inspect Git status, Flutter/Dart version, pubspec and lockfile, existing lib/ and test/ files, Android manifest/Gradle configuration and available devices. Check flutter doctor -v, flutter devices, flutter analyze and existing tests as feasible. Identify pre-existing errors separately. Verify Phase 0 prerequisites; fix only necessary, safe blockers and document them. Do not blindly upgrade SDKs or overwrite existing code.

## 2. Install only needed dependencies
Use SDK-compatible versions of flutter_riverpod, flutter_map, latlong2, geolocator, audioplayers and vibration; introduce others only if demonstrably required. Check current documentation. Preserve the lockfile. Do not configure Supabase, Firebase or FCM yet.

## 3. Organize the local implementation
Introduce lightweight feature-first structure consistent with AGENTS.md. Separate map presentation, location acquisition, tracking lifecycle and alarm service. Use Riverpod for shared state/dependency selection and setState for temporary local UI. Define LocationService and a location sample model (coordinates, horizontal accuracy, speed, capture time); implement RealLocationService and MockLocationService. Ensure subscriptions/timers are cleaned up and tracking does not depend on map widget lifetime.

## 4. Map and location
Render an interactive flutter_map using OpenStreetMap raster tiles, appropriate app identification, visible attribution and policy-compliant caching. Display current device marker, pan/zoom, and recenter button. Handle missing permissions, disabled location services, no first fix, inaccurate readings and errors. Show the latest reported accuracy/speed/timestamp in the debug panel. Do not fabricate a real GPS reading.

## 5. Background tracking feasibility
Configure Android location permissions and geolocator foreground location service per installed SDK/package guidance, including the relevant foreground-service type/permissions. Explain tracking before asking permission; request permissions in a valid order and handle denied/permanently denied states. Start tracking while the app is visible, display a persistent tracking notification, and test continued location acquisition when navigating away, switching apps and locking the screen. Avoid adding a separate background plugin unless the simpler approach fails and document the evidence first. Preserve iOS-compatible code and document outstanding platform configuration/testing; do not claim iOS works. Explicit Stop must cancel subscriptions/service and stop tracking. Local debug testing outside a party is allowed in this phase only. Use a bounded debug counter/timestamps to demonstrate background updates, not persistent GPS history.

## 6. Debug simulation
Implement a debug-only location panel with real/mock selection, a stable configurable synthetic origin, controls to move north/south/east/west by 1 m and set known offsets (2 m, 5 m, 10 m, 30 m, 100 m), reset and inspect current source/accuracy/speed/capture time. Use correct geographic offset math. Switching sources cancels the old subscription. Emit fresh controlled samples while simulated tracking runs; distinguish simulated from real. Keep controls and mock-selection path inaccessible in release builds. No separation state machine yet.

## 7. Sound and vibration
Bundle an original or appropriately licensed short comedic audio asset (document provenance; use an original generated tone if necessary). Implement manual Test Sound, Test Vibration, combined alarm and Stop controls. Aim for ~5 seconds with a predefined pulse pattern; respect volume and OS settings. Prevent concurrent playback, release resources and handle unsupported vibration. This validates local foreground playback, not background FCM delivery.

## 8. Testing and documentation
Add unit tests for simulation offsets/source switching and tracking lifecycle where feasible; widget tests for basic error/debug controls if useful. Run dart format, flutter analyze, flutter test and an Android debug build. Run on emulator/physical device if actually accessible. Document setup commands, permission flow, dependencies and manual physical tests in README or docs/phase-1.md. Report results honestly; do not claim screen-lock or vibration success without hardware evidence.

## Acceptance criteria
- Map tiles and attribution render, pan/zoom/recenter work, current location marker updates.
- Permission denial and disabled GPS do not crash the app.
- Tracking can start/stop and survives navigation; physical-device app-switch and screen-lock tracking demonstrated, including persistent notification.
- Debug panel reports GPS metrics and supports controlled mock movement; no debug controls in release.
- Local sound/vibration work, can be dismissed, and do not overlap.
- No backend, location history or production party features introduced.
- Formatting/analyze/tests/build results recorded; manual verification outstanding is explicitly marked pending.

## Final report
List changed files, architecture decisions, commands and exact results, manual test instructions and observed results, blockers and limitations, and Phase 2 readiness. Do not proceed to Phase 2 automatically.
