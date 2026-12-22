# Tempo design decisions

## One shared engine

A manual drive owns one session in `lib/tracking/session.dart`. The app listens to one EventChannel and reconciles state on resume without a permission request. Clearing section state never stops a trip. A separate bounded GPS validation follows an eligible wake. It cannot establish entry by itself. Only a user action starts a manual drive.

The first iOS location request has a 10-second deadline. Authorization updates refresh the Flutter snapshot, including after a timeout. Starting a drive after a timeout requires a new tap.

The native version 1 envelope carries session, sequence, source, UTC measurement and receipt milliseconds, sensor time on a monotonic scale where available, decimal degrees, clockwise heading in degrees, m/s and horizontal error in meters. On iOS the monotonic sample estimate projects Core Location sample age onto uptime. Each platform keeps up to 32 events in memory. Dart discards duplicates, checks freshness, rejects unsafe gaps and suppresses notifications for replay. A stale UI is invalidated after four seconds. The queues cannot recover lost process memory.

One shared settings model uses refreshed preferences for language, theme and alert intent. Native registration consent belongs to each OS for launch recovery. Neither preferences nor an isolate cache transports GPS. The previous database, history, controllers and screens are retained under `reference/phase1` outside the active app. Prior installs may still have old local files. No user data migration or deletion is performed.

## Measurement

`lib/domain` uses short-range meter coordinates, directed polyline projections and finite gates. Horizontal accuracy must be positive and at most 12 m. Strict matching requires lateral residual plus reported accuracy to be at most 14 m. Once a section has been entered, an interior fix can also match within 8 m of its centerline independently of the accuracy sum. An otherwise plausible interior fix can be treated as uncertain if its residual is at most 16 m and within 8 m after subtracting the reported horizontal error. Moving fixes require heading within 45 degrees. Competing projected chainages more than 30 m apart invalidate the match. Plausible interior matches on a second cataloged section also invalidate the measurement even if that section fails strict matching.

A quality interruption suppresses section average, pacing and alerts. The timer and warning hysteresis can resume on a plausible, trusted interior fix within four seconds of the last trusted match in sensor time. Repeated uncertain fixes cannot extend the window. A coarse fix can invalidate the timer if its uncertainty cannot account for any plausible position along the route. Gate interpolation requires a contiguous pair of trusted fixes. A delivery watchdog clears the displayed reading and blocks interpolation before a new sample arrives. A sequence gap or unknown stream error resets the trackers. A sensor gap longer than four seconds can only be bridged on declared unambiguous geometry, with a trusted interior fix within 120 seconds and no rejected sample in the gap. Time spent stopped counts. No acceleration advice is displayed.

`Session.init` loads the four directional sections bundled in `assets/data/catalog.json` into the live Dart engine. The file declares `partially_verified` and each direction has an explicit `measurementEnabled` flag. The Podmilj–Ločica direction toward Maribor and the Grosuplje–Višnja Gora direction toward Novo mesto have their flags off. Live GPS speed remains available on both routes. Section averages, alerts and new history records require an enabled direction. The iOS and Android approach registries have no road-section approaches. The demo exclusively reads the synthetic route JSON and GPX under `assets/demo`.

### Portal evidence

| Catalog gate | Estimated gate center (WGS84 latitude, longitude) | Evidence and remaining uncertainty |
| --- | --- | --- |
| Ločica exit toward Maribor | 46.2305546, 14.9484935 | The 16 September 2026 first verification confirms the direction and 11,906 m measured section length. The catalog places the exit using that length from Podmilj. The published record supplies no surveyed cross-section or positional uncertainty. [MIRS verification](https://www.gov.si/novice/2026-09-16-zakljucen-postopek-prve-overitve-za-odsek-na-stajerski-avtocesti/) |
| Grosuplje entry toward Novo mesto | 45.9709744, 14.6672376 | The 2 September 2026 first verification identifies iCar0003 and its direction. The catalog estimates the entry 5,300 m upstream of the mapped exit (ref. 20606). The published record supplies no entry coordinates, surveyed chainage or positional uncertainty. [MIRS verification](https://www.gov.si/novice/2026-09-03-prva-overitev-treh-od-stirih-odsekov-z-odsekovnimi-merilniki-hitrosti-tipa-icar5/) |

Enable each direction after obtaining measured directional portal coordinates or official chainage tied to surveyed road geometry and confirming the crossing and carriageway with a field GPS trace. Metrology verification, the status of police enforcement and Tempo's device readiness each require their own evidence.

## Why keep the existing platform adapters

The repository already had one Core Location producer and one Fused Location foreground service. Replacing these with geolocator plus native_geofence would still require coordinating service Stop, wake enrollment, native receipt timing and a shared session buffer. Retaining those producers avoids competing subscriptions. There is no second tracking SDK, navigation, analytics, account, purchase or server. Flutter SDK localizations, shared_preferences and Lucide are pinned in pubspec and lockfile. Preserve third-party notices and recheck the resolved native libraries and Google Play services terms before distribution.

- iOS uses bounded automotive updates, significant change monitoring and one 200 m CLMonitor condition after stable fixes. CLServiceSession is guarded on iOS 18+. Automatic validation expires after 45 seconds. Nineteen condition slots remain free. CarPlay and Live Activities are deferred.
- Android uses one location FGS and independent quiet and warning channels. Internal triggers use Play services vehicle transitions and stationary exit. A boot receiver restores permitted registrations only. Validation expires after 60 seconds. Legacy Android Auto and chime sources are parked outside build source sets.
- Manual sessions expire after six hours. No raw tracks are persisted by this implementation. The diagnostic display is debug-only. The ordinary notification path is independent of the parked speech test. A system acceptance reply does not establish that the driver heard an alert.
- Native capture can briefly operate on an eligible cold wake. Neither adapter launches a separate headless Dart engine. Cold real-time warning delivery remains unproven. Measure a running-engine background path separately before considering a headless integration.
