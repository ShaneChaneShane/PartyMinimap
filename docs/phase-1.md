# Phase 1 — Local technical proof of concept

**Status:** implementation and automated checks are complete. Physical-device
verification is **pending** (the user will run it), and iOS was not built or
tested. No backend, accounts, parties, location history or FCM were introduced.

## 1. Baseline inspected

- Git branch at the start of work: `feat/phase-0`; `AGENTS.md` and `docs/` were
  untracked user files. Existing template code was preserved until replaced by
  the Phase 1 implementation below.
- Flutter 3.50.4 (stable, revision `fd84ba6db8`), Dart 3.14.4, engine
  `9cd60c2018`.
- Android toolchain: SDK 36.1.0, platform 36, build-tools 36.1.0, JDK 21.0.8,
  Android Gradle Plugin 9.3.1, Kotlin 2.4.20. Flutter defaults used by this
  project: compileSdk 36, targetSdk 36, minSdk 24.
- `flutter doctor -v`: no issues.
- `flutter devices`: only Chrome and Edge were available. **No Android
  emulator or physical phone was connected**, so no device checks were run.
- Baseline `flutter analyze`: no issues. Baseline template test: passed (the
  old counter test was removed because the template UI no longer exists).
- Existing dependencies included `material_ui` (Flutter 3.50 decouples Material
  into this package); new code imports `package:material_ui/material_ui.dart`.

## 2. Implementation

### Structure

```text
lib/
  main.dart, app.dart
  core/config/app_config.dart
  core/exceptions/location_exceptions.dart
  core/services/system_settings_service.dart
  core/theme/app_theme.dart
  core/utils/{geo_offset,format}.dart
  features/alerts/{controllers,models,services,widgets}
  features/location/{controllers,models,providers,services,widgets}
  features/map/{screens,widgets}
  debug/screens/debug_screen.dart
assets/audio/party_alarm.wav
tool/generate_alarm_audio.py
test/... (7 test files plus shared fakes)
```

### Map

- `flutter_map` 8.4.0 with OpenStreetMap raster tiles
  (`https://tile.openstreetmap.org/{z}/{x}/{y}.png`), a proper
  `userAgentPackageName` (`com.example.party_minimap`) and a tappable
  “© OpenStreetMap contributors” attribution link opening the OSM copyright
  page via `url_launcher`.
- The built-in `NetworkTileProvider` caching is used, configured with a 100 MB
  cache limit. It honours HTTP cache headers and only caches tiles requested
  for the current view; there is no bulk download.
- Pan, pinch/scroll zoom, rotation disabled, recenter button, and one automatic
  recenter on the first fix of each tracking session. The camera is
  user-controlled afterwards.
- One current-device marker with source/inaccuracy colouring. No connecting
  lines or accuracy circles are drawn. Tapping the marker shows its capture
  time; detailed numeric metrics are available only in the debug panel.
- Before a fix the map opens at a neutral world view; it does not fabricate a
  GPS reading. Before the first fix it shows “Waiting for the first GPS fix…”.
  Low-accuracy readings are flagged without a party-wide data warning.

### Location and tracking lifecycle

- `LocationSample` carries latitude, longitude, horizontal accuracy, optional
  speed, the platform capture time, and the real/mock source.
- `LocationService` is the interchangeable abstraction. `RealLocationService`
  wraps geolocator; `MockLocationService` is debug-only.
- `LocationTrackingController` is a non-auto-dispose Riverpod `Notifier`.
  It owns the active subscription, serializes start/stop operations, ignores
  late events from a previous source, keeps only the latest sample plus bounded
  counters/first/last timestamps, and cleans up subscriptions/timers on stop,
  source switch and provider disposal.
- Real tracking uses the geolocator foreground location configuration:
  `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION`, `FOREGROUND_SERVICE`,
  `FOREGROUND_SERVICE_LOCATION`, `POST_NOTIFICATIONS`, `WAKE_LOCK`, `VIBRATE`
  and `INTERNET` are declared in the main Android manifest. Android settings
  use a one-second update interval, `maxUpdateAge: Duration.zero`, wake lock
  and an ongoing foreground-service notification while the stream is active.
  This is a local proof interval, not the final adaptive 5 s/20 s policy.
- The UI shows an explanation dialog **before** calling any location permission
  API. geolocator then checks location services, requests location permission
  if needed, and starts the position stream. Denied and permanently denied
  states are handled with retry and Settings actions; disabled location services
  offer the system location-settings action. No first fix is an explicit
  “waiting” state, not an error.
- iOS receives an in-use configuration
  (`NSLocationWhenInUseUsageDescription` was added to `Info.plist`) and
  `allowBackgroundLocationUpdates: false`. iOS background location and iOS
  validation are intentionally outstanding.
- No separate background-tracking plugin was added. geolocator's own foreground
  service is the only background mechanism; it is documented below.

### Persistent notification and geolocator evidence

`geolocator_android` 5.3.1 creates its foreground-service channel with
`NotificationManager.IMPORTANCE_NONE` in
`BackgroundNotification.updateChannel()`; on Android that channel hides the
plugin's own notification. The foreground service still raises the process
priority, but it does not meet the Phase 1 requirement for a visible persistent
tracking notification.

To meet that requirement without adding a background-location engine, the app
adds a separate low-importance **ongoing** notification through
`flutter_local_notifications` 22.3.3 while tracking is active. The geolocator
foreground service remains the tracking mechanism. The notification title/body
differ for real and simulated tracking. Notification permission is requested by
the local-notification plugin after location permission; denial returns `false`
and leaves tracking running with a visible warning. Stop and cleanup hide the
notification. Android notification channel, ongoing flag and permission flow
are all in `TrackingNotificationService`.

Risk to revisit on any plugin upgrade: if geolocator changes its channel to a
visible importance, the app could show two ongoing notifications. The plugin
version is pinned in the lockfile, and this should be re-checked whenever it is
upgraded.

### Debug simulation

- Debug selection is via `AppConfig.debugToolsEnabled == kDebugMode`: the debug
  app-bar action, the debug screen, mock source provider, controller controls
  and mock provider guard are all gated. The mock provider throws if read in a
  release build. Mock controls are not reachable from release UI.
- The simulator uses a stable default synthetic origin (`51.5074, -0.1278`) and
  supports changing it from the debug panel after simulated tracking is chosen.
- Controls: move north/south/east/west by 1 m; set a known offset north of the
  origin of 2, 5, 10, 30 or 100 m; reset to origin. Offsets use
  latitude-scaled longitude math (`GeoOffset`).
- `MockLocationService` emits a fresh sample immediately at start, every
  simulated second, and after each movement. Capture time is produced at
  emission time. Stopping cancels its timer. Switching real/mock calls stop on
  the old service and cancels its subscription before consuming the new
  stream; this is covered by unit tests.
- The debug panel reports source, accuracy (flagged when over 15 m), speed or
  “not reported”, capture time, position, update count, first/last sample
  times, synthetic offset and origin. Raw coordinates and the simulator are not
  available through release UI.

### Sound and vibration

- `assets/audio/party_alarm.wav` is an original, procedurally synthesized
  five-second comedic “boink-boing” sound. Provenance and regeneration steps are
  in [assets/audio/README.md](../assets/audio/README.md) and
  `tool/generate_alarm_audio.py`. No third-party audio is used.
- `LocalAlarmService` serializes every playback/stop command and stops sound and
  vibration before starting the next, preventing overlap. Sound uses
  audioplayers with Android alarm usage/sonification content and iOS ambient
  session settings so OS volume, silent and DND behaviour remain in control.
  Vibration checks `hasVibrator()` and reports unsupported hardware instead of
  throwing.
- The vibration pattern totals 5,020 ms, matching the five-second asset. Test
  Sound, Test Vibration, Test Alarm (both) and Stop are in the debug screen.
  Controls are disabled while playback is active and after a five-second UI
  reset. This validates local foreground playback only, not FCM/background
  notification delivery.
- Note: the debug panel is the only UI path to these controls in Phase 1; there
  is no production separation-alarm trigger yet.

### Android build configuration

- `android/app/build.gradle.kts` enables core library desugaring (required by
  flutter_local_notifications) and multidex, and adds
  `com.android.tools:desugar_jdk_libs:2.1.4`. SDK versions were not upgraded.
- During the first Android build, Gradle automatically installed Android SDK
  Platform 35 because a dependency required it. The project still uses Flutter's
  compileSdk/targetSdk 36; the Flutter SDK and Gradle/JDK versions were not
  changed by this work.
- A monochrome `ic_stat_tracking` vector drawable is used for notification
  icons.
- iOS `Info.plist` gained only the location when-in-use usage description.
  Notification/local-notification iOS configuration was not needed for the
  Android-first proof and was not validated.

### Dependencies

Resolved through the lockfile: flutter_riverpod 3.5.0, flutter_map 8.4.0,
latlong2 0.10.1, geolocator 14.2.0, audioplayers 6.8.1, vibration 3.3.0,
flutter_local_notifications 22.3.3, url_launcher 6.3.3. No Supabase, Firebase or
FCM packages were added. flutter_local_notifications 23.x requires compileSdk
37 in this environment, so 22.3.3 was pinned for the existing compileSdk 36.

## 3. Commands and exact results

| Command | Result |
| --- | --- |
| `flutter doctor -v` | No issues found |
| `flutter devices` | Chrome and Edge only; no Android device/emulator |
| Baseline `flutter analyze` | No issues found |
| Baseline `flutter test` | Template counter test passed (1 test) |
| `flutter pub add flutter_riverpod flutter_map latlong2 geolocator audioplayers vibration` | Resolved; lockfile updated |
| `flutter pub add permission_handler url_launcher` then remove `permission_handler` | `permission_handler` removed after notification permission was handled by flutter_local_notifications |
| `flutter pub add flutter_local_notifications` then pin `22.3.3` | Resolved; lockfile updated |
| `dart format lib test` | No changes at final run |
| `flutter analyze` | No issues found |
| `flutter test` | **37 tests passed** (7 test files) |
| `flutter build apk --debug` | **Passed** — `build/app/outputs/flutter-apk/app-debug.apk` (first cold Gradle build 452.1 s; final rebuild after the manifest change 15.7 s) |
| `flutter build apk --release` | **Passed** — `build/app/outputs/flutter-apk/app-release.apk` (47.2 MB; final rebuild 27.2 s; extra check, not required by the Phase 1 prompt) |

Build warnings were limited to plugin-level `source/target value 8` notices and
a deprecation note in geolocator_android's `LocationMapper.java`; there were no
build errors.

Test breakdown: 6 GeoOffset tests, 7 mock-service tests, 10 tracking-controller
tests, 8 alarm-service tests, 2 alarm-control widget tests, 2 tracking-panel
widget tests and 2 debug-screen widget tests.

## 4. Manual verification still required

These steps were **not run by the agent** because no Android device/emulator was
available and the user will handle device checks. They are the acceptance
evidence still outstanding.

### Setup

1. Connect the Android phone with USB debugging enabled, or start an emulator.
2. `flutter devices` should list it. Run `flutter run -d <device-id>` (or install
   `build/app/outputs/flutter-apk/app-debug.apk`).
3. Keep internet access available so OpenStreetMap tiles can load. Tiles must
   not be bulk-downloaded.

### Map and marker

1. Launch. Confirm map tiles load, the attribution is visible and tapping it
   opens the OSM copyright page.
2. Pan, pinch-zoom and tap the recenter button. Confirm the camera only
   recenters initially on the first fix, not continuously.
3. Tap the marker after a fix. Confirm capture time is shown (numeric accuracy
   and speed appear only in debug UI).

### Deliberate failure paths

1. Tap **Start tracking**. Confirm the explanation dialog appears **before** the
   Android permission dialogs. Cancel once and confirm no OS prompt appears.
2. Start again and deny location permission. Confirm the app does not crash and
   offers a retry.
3. Deny permanently (or select “Don't ask again”) and confirm
   **Open app settings** appears and opens the app’s settings page.
4. Disable system Location, then try tracking again. Confirm the
   location-services message and **Open location settings** action.
5. Deny notification permission on Android 13+. Confirm tracking still starts
   and the panel warns that the ongoing notification cannot be shown. Grant it
   on a later attempt and confirm the notification appears.

### Real tracking and background behaviour

1. Grant location permission and start real tracking. Confirm the first fix
   appears and the marker updates. Confirm no real GPS reading is fabricated
   before a fix.
2. Confirm an ongoing tracking notification is visible in the Android shade.
3. Navigate to Debug tools and back. Confirm tracking continues (the controller
   is app-level).
4. Switch to another app for 20–30 seconds, return, and confirm the debug
   update count and first/last sample times advanced while the app was away.
5. Lock the screen for 20–30 seconds, unlock, return, and repeat the check.
6. Tap **Stop tracking**. Confirm tracking stops, the ongoing notification is
   removed and no further updates arrive.
7. If the screen-lock/background check fails on the physical device, report the
   device/Android version and battery settings; this is the main acceptance risk
   for the geolocator foreground-service-only approach. Record whether the OEM
   required disabling battery optimisation.

### Debug simulation

1. Open the bug icon (debug builds only). Start simulated tracking. Confirm the
   marker is labelled **SIM** and the sample is visibly simulated.
2. Move north/south/east/west by 1 m. Confirm each tap produces a fresh sample
   and the displayed offset changes.
3. Try the 2, 5, 10, 30 and 100 m known-offset controls. Confirm they place the
   simulator north of the origin, reset east/west offset, and reset returns to
   the origin.
4. Change the synthetic origin to a valid coordinate and confirm subsequent
   samples use it. Try invalid input and confirm it is rejected.
5. Switch between real and mock sources while running. Confirm the previous
   source stops/cancels and only the new source updates the panel; notification
   text changes accordingly.
6. Build a release APK (`flutter build apk --release`) and confirm there is no
   debug icon and no mock/debug controls. (Automated tests cannot simulate the
   release compile-time flag.)

### Sound and vibration

1. In Debug tools → Alarm test, tap **Test Sound**. Confirm about five seconds
   of the bundled sound, OS volume/silent/DND behaviour, and that Stop dismisses
   it.
2. Tap **Test Vibration**. Confirm the pulse pattern on a device with a
   vibrator; on hardware without one, confirm the app reports it instead of
   crashing.
3. Tap **Test Alarm** and confirm sound and vibration start together and do not
   overlap. While active, the other test buttons should be disabled. Tap Stop
   and confirm both stop.
4. Confirm there is no FCM/background-notification behaviour expected in this
   phase.

### iOS (not expected to be complete)

No macOS/Xcode host was available. iOS was not built, not run, and background
location is not configured. Do not treat iOS as validated.

## 5. Limitations and blockers

- No Android physical/emulator validation of screen-locked/app-switched
  tracking, the actual notification, sound, or vibration. Those acceptance
  items remain open.
- No iOS validation or iOS background configuration.
- Phase 1 proves local tracking only. There is no upload, party, auth or backend;
  no location history is stored (one latest sample plus bounded counters).
- The geolocator foreground-service notification channel caveat described above
  is a pinned-version workaround, not a claim about future plugin behaviour.
- The tracker currently samples at 1 s for local proof; adaptive 5 s moving /
  20 s stationary transmission and separation evaluation belong to later phases
  and were intentionally not implemented.
- Release build/debug-tool absence should be confirmed after building release;
  the code uses compile-time debug guards and provider guards.

## 6. Phase 2 readiness

The location service abstraction, app-level tracking controller, map UI, debug
simulator and error-state handling are ready to be reused by Phase 2. Phase 2
was **not** started. No Supabase project, credentials, migrations, auth or party
code exist. Outstanding manual Phase 1 checks (especially lock-screen/background
tracking) should pass before Phase 2 work relies on this tracking foundation.
