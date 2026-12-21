# Tempo design decisions

## One shared engine

A manual drive owns one session in `lib/tracking/session.dart`. The app listens to one EventChannel and reconciles state on resume without a permission request. Clearing section state never stops a trip. A separate bounded GPS validation follows an eligible wake. It cannot establish entry by itself. Only a user action starts a manual drive.

The native version 1 envelope carries session, sequence, source, UTC measurement and receipt milliseconds, sensor time on a monotonic scale where available, decimal degrees, clockwise heading in degrees, m/s and horizontal error in meters. On iOS the monotonic sample estimate projects Core Location sample age onto uptime. Each platform keeps up to 32 events in memory. Dart discards duplicates, checks freshness, rejects unsafe gaps and suppresses notifications for replay. A stale UI is invalidated after four seconds. The queues cannot recover lost process memory.

One shared settings model uses refreshed preferences for language, theme and alert intent. Native registration consent belongs to each OS for launch recovery. Neither preferences nor an isolate cache transports GPS. The previous database, history, controllers and screens are retained under `reference/phase1` outside the active app. Prior installs may still have old local files. No user data migration or deletion is performed.

## Measurement

`lib/domain` uses short-range meter coordinates, directed polyline projections and finite gates. Accuracy must be positive and at most 12 m. Projection residual plus reported uncertainty must fit a 14 m corridor. Moving fixes require heading within 45 degrees. These thresholds need field validation, especially on closely spaced parallel roads. A gap over four seconds suppresses estimates. Only a declared unambiguous segment may bridge an interior gap up to 120 seconds. Neither gate may be interpolated across such a gap. Time spent stopped counts. Hysteresis clears below the warning band. No acceleration advice is displayed.

Live engines receive an empty list. `assets/data/catalog.json` declares this status. Old Slovenian JSON and GPX files are excluded from the build. Before enabling a direction verify source, date, limits by vehicle, geometry, intermediate exits and temporary changes. Then wire the reviewed catalog into the live constructor and native approach registries together. The demo exclusively reads the synthetic route JSON and GPX under `assets/demo`. The GPX includes equivalent waypoints and a track.

## Why keep the existing platform adapters

The repository already had one Core Location producer and one Fused Location foreground service. Replacing these with geolocator plus native_geofence would still require coordinating service Stop, wake enrollment, native receipt timing and a shared session buffer. Retaining those producers avoids competing subscriptions. There is no second tracking SDK, navigation, analytics, account, purchase or server. Flutter SDK localizations, shared_preferences and Lucide are pinned in pubspec and lockfile. Preserve third-party notices and recheck the resolved native libraries and Google Play services terms before distribution.

- iOS uses bounded automotive updates, significant change monitoring and one 200 m CLMonitor condition after stable fixes. CLServiceSession is guarded on iOS 18+. Automatic validation expires after 45 seconds. Nineteen condition slots remain free. CarPlay and Live Activities are deferred.
- Android uses one location FGS and independent quiet and warning channels. Internal triggers use Play services vehicle transitions and stationary exit. A boot receiver restores permitted registrations only. Validation expires after 60 seconds. Legacy Android Auto and chime sources are parked outside build source sets.
- Manual sessions expire after six hours. No raw tracks are persisted by this implementation. The diagnostic display is debug-only. The ordinary notification path is independent of the parked speech test. A system acceptance reply does not establish that the driver heard an alert.
- Native capture can briefly operate on an eligible cold wake. Neither adapter launches a separate headless Dart engine. Cold real-time warning delivery remains unproven. Measure a running-engine background path separately before considering a headless integration.
