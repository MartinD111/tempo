# Automatic Start at Slovenian Average-Speed Sections: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** With the phone locked and Tempo closed, a drive starts by itself before each of the four Slovenian average-speed sections, on iOS and Android, and ends by itself afterwards.

**Architecture:** The OS wakes Tempo through circular regions placed up to 11 km upstream of each entry portal. Native code starts GPS at once and boots one process-wide Flutter engine without a screen. Dart alone decides whether to keep waiting, start the drive or give up, using the existing `SectionEngine`. The UI later attaches to that same engine, so there is one session, one set of alerts and one history record.

**Tech Stack:** Flutter 3.44.9 / Dart 3.12.2, Swift (CLMonitor, significant-change service), Kotlin (Play services Geofencing, Activity Transitions, location FGS). No new dependencies.

**Spec:** the founder's request of 2026-12-23, plus `docs/architecture.md` and `docs/PACE_Dovoljenja_2026-12-21.md`.

**Plan ID:** 20261223-auto-start-sections · **Risk:** HIGH (background location, manifests, Info.plist) · **Founder approval:** required · **Branch:** `feature/auto-start-sections`

## Why it does not start today

1. The trigger code is compiled only into debug builds: `#if DEBUG` in `TempoWake.swift` and `TempoNativeEngine.swift`, `android/app/src/debug/.../Automatic.kt`, and `internal = kDebugMode` in `session.dart`. The release build on the test iPhone contains none of it.
2. No section is registered as a trigger. `approaches` is `emptyList()` on Android, and iOS only registers the last parking spot.
3. After a wake the session dies in 45 s (iOS) or 60 s (Android). A useful wake comes 2 to 5 minutes before the portal.
4. A cold background launch has no running Dart engine, so nothing measures or alerts.
5. A temporary loss of eligibility (for example Background App Refresh off) permanently clears the user's opt-in on iOS.

## Portal evidence (researched 2026-12-23)

| Section | Entry | Exit | State |
| --- | --- | --- | --- |
| A1 Logatec–Vrhnika | 45.9122597, 14.2602761 | 45.9615161, 14.3055470 | Good. Both camera nodes sit on gantries visible in the GURS orthophoto. |
| A2 Brod–Vodice | 46.1183527, 14.4771490 | 46.1778187, 14.4858359 | Good. Both on visible gantries. |
| A1 Podmilj–Ločica | 46.1833498, 14.8384112 | **46.230524, 14.948514** (gantry) | **Resolved.** A gantry spans the carriageway 11,902 m from the Podmilj camera. MIRS certifies 11,906 m. The catalog gate is about 4 m away: keep it. |
| A2 Grosuplje–Višnja Gora | not published | not published | **Both catalog gates are wrong or unproven, see below.** |

**A2 detail.** The catalog exit uses camera 20606. That is the mobile police housing from October 2024, not a section portal, and the entry was derived from it. No public source (DARS, police, MIRS, OSM) gives the real positions. The 2024 orthophoto predates the installation. Constraints:

- MIRS calls it an open section "z izvozom". The catalog version contains no junction at all.
- MIRS lists only the driving and overtaking lanes as covered. The catalog entry point has a hard shoulder.
- DARS gives 5.3 km and 100 km/h. In OSM the 100 zone starts at 45.970150, 14.665131.

Best fit, not proof: entry between **45.971883, 14.669434** and about 640 m further on, exit 5.3 km later, from **45.959537, 14.731714** (just after the Višnja Gora exit) onward. A less likely alternative is the existing gantry before the Grosuplje-vzhod exit at 45.968983, 14.653015. Auto-start works for either, because its target is the earliest candidate. The average stays off until Task 11.

Sources: [MIRS, 3 sections](https://www.gov.si/novice/2026-09-03-prva-overitev-treh-od-stirih-odsekov-z-odsekovnimi-merilniki-hitrosti-tipa-icar5/), [MIRS, 11,906 m](https://www.gov.si/novice/2026-09-16-zakljucen-postopek-prve-overitve-za-odsek-na-stajerski-avtocesti/), [2024 housings](https://n1info.si/novice/slovenija/na-avtocesti-novi-lokaciji-kjer-bosta-lahko-na-voznike-prezala-radarja/), OSM relations 21369841, 21369889, 21369983, GURS DOF025.

## Wake regions (computed along the OSM carriageway)

| Section | Target / heading | `far` centre, radius | `near` centre, radius | Lead at 130 km/h (far / near) |
| --- | --- | --- | --- | --- |
| a1-podmilj-locica-mb | 46.183350, 14.838411 / 85 | 46.16397, 14.75533, 4000 | 46.17602, 14.82311, 2500 | 309 s / 112 s |
| a1-logatec-vrhnika-lj | 45.912260, 14.260276 / 25 | 45.85403, 14.28110, 4000 | 45.89926, 14.25576, 2500 | 319 s / 112 s |
| a2-brod-vodice-kr | 46.118353, 14.477149 / 40 | 46.06720, 14.45737, 2500 | 46.10597, 14.47006, 2500 | 236 s / 112 s |
| a2-grosuplje-visnja-gora-nm | 45.968983, 14.653015 / 92 | 46.00105, 14.58209, 4000 | 45.97010, 14.63377, 2500 | 310 s / 111 s |

Google documents 2 to 3 minutes average geofence latency in the background and up to 6 after long rest, so `far` covers the average and not the worst case. `near` covers local on-ramps. Eight regions plus the parking region use 9 of the 20 iOS slots.

## Global Constraints

- Work in `/Volumes/TempoDev/Tempo` with `~/flutter-3.44/bin/flutter`. No Android emulator on this Mac.
- `assets/data/catalog.json` is the only source of coordinates. Native code reads the bundled asset. No coordinates in Swift or Kotlin.
- Decisions and formulas live in Dart only. Native code owns wake, GPS, time limits and notifications.
- Automatic mode is opt-in, off by default, and never needed for manual drives.
- No raw tracks stored, no coordinates in logs, no network calls.
- Never promise a start after iOS force quit or Android Force Stop.
- Existing manual, demo and history behavior stays unchanged.

## Native contract (used by Tasks 4 to 8)

| Item | Meaning |
| --- | --- |
| `snapshot.mode` | `idle`, `validating`, `manual`, `automatic` |
| `snapshot.running` | true for `manual` and `automatic` |
| `snapshot.optedIn` / `automatic` | user's choice / triggers currently registered |
| `promoteAutomatic(String title) → bool` | `validating` → `automatic`, same sessionId and sequence, 90 min limit, title shown in the Android notification |
| `endAutomatic(String reason) → bool` | ends `validating` or `automatic` only, keeps opt-in. Reason `user` also blocks wakes for 10 min |
| `validating` limit | 20 min, or 30 s with no Dart listener |

## Review Focus

1. The driver taps Stop during an automatic drive: only this drive ends, automatic mode stays on (Task 4).
2. Low Power Mode or a temporary permission loss: triggers pause, opt-in survives and re-arms (Tasks 4, 8).
3. The driver joins from an on-ramp inside `near`: no new region event arrives, so the gate must keep waiting on slow local roads (Task 2).
4. Opening the app mid-drive: same session continues, one alert, one history record (Tasks 5, 7).
5. Tunnels on Podmilj–Ločica: inaccurate fixes must not cancel the measurement (Task 3).

---

### Task 0: Baseline

- [ ] **Step 1:** `main` has uncommitted trip-average work (5 modified and 2 new files). Ask the founder to commit it or approve committing it. Do not stash or discard it.
- [ ] **Step 2:** Create the branch. Run `flutter test --no-pub` (95 passed on 2026-12-23) and `flutter analyze --no-pub`.

### Task 1: Approach data in the catalog, Ločica enabled

**Files:** Modify `assets/data/catalog.json`, `lib/domain/section_catalog.dart`, `lib/domain/road_section.dart`, `docs/architecture.md`, `tasks/blockers.md`. Test `test/session_test.dart`.

**Produces:** `ApproachTarget({required String sectionId, required GeoPoint entry, required double headingDeg})` and `RoadSection.approach` (`ApproachTarget?`). JSON per section:
`"approach":{"target":[46.18335,14.838411],"headingDeg":85,"regions":[{"id":"far","center":[46.16397,14.75533],"radiusMeters":4000},{"id":"near","center":[46.17602,14.82311],"radiusMeters":2500}]}`

- [ ] **Step 1:** Extend the catalog test, then see it fail:
```dart
const paused = {'a2-grosuplje-visnja-gora-nm'};
for (final s in sections) {
  expect(s.approach, isNotNull);
  expect(s.approach!.sectionId, s.id);
}
```
Also assert on the decoded JSON that each section has exactly `far` and `near`, that radii are at least 2500, and that `near` contains the target.
- [ ] **Step 2:** Add the table values, parse them (`approach` optional in the parser), and set `measurementEnabled: true` for `a1-podmilj-locica-mb`. Tests pass.
- [ ] **Step 3:** Update the evidence table and blockers: Ločica corroborated by orthophoto, field pass pending. For A2, record that 20606 is a police housing and both gates are open.
- [ ] **Step 4:** Commit `feat(catalog): add approach regions and enable Podmilj–Ločica`.

### Task 2: ApproachGate

**Files:** Create `lib/domain/approach_gate.dart` (`part of 'section_engine.dart'`). Test `test/domain/approach_gate_test.dart`.

**Produces:**
```dart
enum ApproachDecision { keep, start, abandon }
typedef ApproachResult = ({ApproachDecision decision, String? sectionId, String reason});
final class ApproachGate {
  ApproachGate(List<ApproachTarget> targets);
  ApproachResult add(PositionFix fix);
}
```
Rules, in order, using sensor time. Fixes with accuracy over 50 m return `keep` and change nothing.
1. Nearest target over 15 km away → `abandon('far')`.
2. Target within 700 m, speed at least 8 m/s, heading within 45° → `start`.
3. Any target within 4 km → `keep`, unless speed stayed below 8 m/s for 300 s → `abandon('stopped')`.
4. Otherwise `keep` until 120 s of trusted fixes exist, then only while the distance to some target fell by at least 300 m in the last 120 s, else `abandon('away')`.

- [ ] **Step 1:** Write failing tests, one per name:
  - `starts 700 m before the entry when driving toward it`
  - `opposite direction at the portal never starts`
  - `waits on slow local roads within 4 km, then starts after the on-ramp` (12 m/s for 6 min, then the approach)
  - `abandons on the first trusted fix 20 km away`
  - `abandons after 120 s of driving away outside 4 km`
  - `parked for 300 s within 4 km abandons`
  - `an inaccurate fix neither starts nor abandons`
  - `all four catalog approaches start before the target` (synthetic fixes driven toward each target on its heading)
- [ ] **Step 2:** Implement, tests pass, commit `feat(domain): decide when an approach becomes a drive`.

### Task 3: Keep the measurement through tunnels

`_Tracker` allows a 120 s gap and drops the timer if any inaccurate fix arrives during it. The Trojane tunnel is 2,909 m, which is 131 s at 80 km/h. Entry and exit times still come from trusted fixes, so a longer gap does not distort the average.

**Files:** Modify `lib/domain/section_engine.dart`. Test `test/domain/section_engine_test.dart`.

- [ ] **Step 1:** Failing tests on a section with `hasTunnels: true, unambiguous: true`: `inaccurate fixes inside a tunnel keep the original entry time`, `a 200 s tunnel gap resumes`, `a 301 s gap cancels`, `a coarse fix that cannot be on the route cancels`. Add `sections without tunnels keep the 120 s rule`.
- [ ] **Step 2:** For such sections use a 300 s limit, and let accuracy-only interruptions that pass `_canFollow` bridge up to it. Everything else keeps the current rules, including the ban on interpolating a gate across a gap.
- [ ] **Step 3:** Tests pass, commit `fix(engine): bridge tunnel gaps on closed tunnel sections`.

### Task 4: Automatic drive in Session

**Files:** Modify `lib/tracking/session.dart`, `lib/tracking/tracking_port.dart`, `test/fake_tracking_port.dart`, `lib/features/drive/drive_screen.dart`. Test `test/auto_drive_test.dart`.

**Consumes:** `ApproachGate`, `RoadSection.approach`, the native contract.
**Produces:** `TrackingPort.promoteAutomatic(String title)`, `TrackingPort.endAutomatic(String reason)`, `Access.mode`, `Session.automaticDrive` (bool).

Behavior:
- `validating`: feed live and recovered fixes to the gate and to the engine. `start` → `promoteAutomatic(section.name)`. `abandon` → `endAutomatic(reason)`.
- On promotion send one alert, kind `autoStart`: SL `Tempo spremlja odsek <name>. Omejitev <limit> km/h.` / EN `Tempo is tracking <name>. Limit <limit> km/h.`
- `automatic`: end 60 s after `completed`, or after 300 s with no approaching, measuring or warning reading. For a section with measurement off, end 1 km past its exit or after 15 min.
- `stop()` during `validating` or `automatic` calls `endAutomatic('user')`, never `setAutomaticMonitoring(false)`.
- `_sync()` no longer clears opt-in when permission is missing or the build is release. Remove `internal` from automatic paths. Diagnostics keep it.

- [ ] **Step 1:** Failing tests:
```dart
expect(port.promoted, ['Logatec – Vrhnika']);
expect(port.alerts.where((k) => k == 'autoStart'), hasLength(1));
expect(s.history.records, hasLength(1));      // full pass, then self-end
expect(port.ended, ['completed']);
```
Also: `stop during an automatic drive keeps opt-in`, `losing Always keeps opt-in and shows Issue.background`, `replayed fixes can promote but send no late alert`, `the paused A2 section starts a drive without an average`, `a manual drive is never ended by the gate`.
- [ ] **Step 2:** Implement, change the Stop label for automatic drives to `Končaj vožnjo` / `Stop drive`, run the suite, commit `feat(session): start and end drives automatically`.

### Task 5: Android, one engine that outlives the screen

**Files:** Create `core/TempoEngine.kt`, `core/TempoChannels.kt`. Modify `MainActivity.kt`.

**Produces:** `TempoEngine.obtain(context: Context): FlutterEngine` (application context, default entrypoint, stored in `FlutterEngineCache` as `tempo`) and `TempoChannels.host: ActivityHost?` for calls that need a visible activity.

- [ ] **Step 1:** Move both channels from `MainActivity` into `TempoChannels`. With no host, permission and settings calls return `false`. `snapshot`, `recover`, `notify`, `stopManualDrive`, `promoteAutomatic` and `endAutomatic` work without one.
- [ ] **Step 2:** `MainActivity.provideFlutterEngine` returns `TempoEngine.obtain(context)`. The activity sets and clears `host` and no longer owns the sink.
- [ ] **Step 3:** Build a debug and a release APK in turn. On a phone check manual drive, rotation, back and reopen, and permission prompts. Commit `refactor(android): share one Flutter engine with the service`.

### Task 6: Android, triggers in every build

**Files:** Move `src/debug/.../Automatic.kt` to `src/main`. Delete `src/manual/.../Automatic.kt` and its `sourceSets` lines. Create `core/Approaches.kt`. Modify both manifests, `TempoLocationService.kt`, `SessionQueue.kt`, `strings.xml` (both languages). Test `ApproachesTest.kt`, `SessionQueueTest.kt`.

**Produces:** `Approaches.parse(json: String): List<Region>` with `Region(id: String, lat: Double, lon: Double, radius: Float)`, id `<sectionId>/far` or `/near`, read from the Flutter asset.

- [ ] **Step 1: Prove the risky assumption first.** On a real Android 14+ phone, start the location FGS from a geofence broadcast with the app closed and "Allow all the time" granted. Google exempts geofence events from the background-start ban but adds conditions for location services. If it fails, stop and report.
- [ ] **Step 2:** Failing unit tests: 8 regions parsed, unique ids, malformed JSON gives an empty list, `promote()` keeps sessionId and sequence.
- [ ] **Step 3:** Move the receiver and the background-location, activity-recognition and boot permissions to the main manifest. Register the 8 `ENTER` regions next to vehicle entry and parking exit. Keep the initial trigger at 0 and set responsiveness to 0.
- [ ] **Step 4:** On wake call `TempoEngine.obtain(app)` right after the service starts. Apply the contract limits. `onTaskRemoved` ends only manual drives. Re-arm after every session, reboot, app update and `GEOFENCE_NOT_AVAILABLE`.
- [ ] **Step 5:** Run `./gradlew :app:testDebugUnitTest`, inspect the merged release manifest, commit `feat(android): wake at section approaches in all builds`.

### Task 7: iOS, one engine that outlives the screen

**Files:** Modify `AppDelegate.swift`, `SceneDelegate.swift`, `Info.plist` (remove `UISceneStoryboardFile`).

**Produces:** `AppDelegate.startEngine()`, idempotent. It runs one `FlutterEngine(name: "tempo")`, registers plugins and calls `TempoNativeEngine.shared.attach`.

- [ ] **Step 1:** Drop `FlutterImplicitEngineDelegate`. In `scene(_:willConnectTo:options:)` call `startEngine()`, create the window with `FlutterViewController(engine:nibName:bundle:)`, then call `super`.
- [ ] **Step 2:** On the iPhone check a cold start, background and return, a manual drive with the screen locked, and saved history. Commit `refactor(ios): share one Flutter engine across scenes and background launches`.

### Task 8: iOS, triggers in every build

**Files:** Modify `TempoWake.swift`, `TempoNativeEngine.swift`, both `InfoPlist.strings`, `Info.plist`. Create `Native/TempoApproaches.swift` and add it to the Runner target. Test `RunnerTests.swift`.

**Produces:** `TempoApproaches.parse(_ data: Data) -> [Region]` with the same ids as Android, and `TempoApproaches.isNear(_ c: CLLocationCoordinate2D, within meters: Double) -> Bool`.

- [ ] **Step 1:** Failing tests: 8 regions parsed, `isNear` true at Domžale and false at Maribor for 16 km, promotion keeps sessionId and sequence.
- [ ] **Step 2:** Remove the `#if DEBUG` gates around wake code. At launch recreate the monitor, remove stale ids and add missing regions with `assuming: .unsatisfied`. `.satisfied` on a region wakes with reason `approach`.
- [ ] **Step 3:** On wake start location updates first, then call `startEngine()`. Ignore significant-change events farther than 16 km from every target, so long trips elsewhere do not turn on GPS.
- [ ] **Step 4:** Split intent from state: `optedIn` changes only through `setAutomaticMonitoring`. Lost permission, Background App Refresh or a monitor error only disarms. Re-arm on authorization change, activation and launch.
- [ ] **Step 5:** Run the tests on the iPhone, install a release build, commit `feat(ios): wake at section approaches in all builds`.

### Task 9: Settings, disclosure and legal text

**Files:** Modify `lib/features/settings/settings.dart`, `lib/features/onboarding/onboarding_screen.dart`, `lib/features/legal/legal_documents.dart`, `docs/legal/*.txt`, `web/legal/*.html`, `docs/store-review.md`. Test `test/widget_test.dart`.

- [ ] **Step 1:** Failing widget tests: the switch shows outside debug, disclosure comes before any prompt, and declining leaves manual mode working.
- [ ] **Step 2:** Name it `Samodejni zagon` / `Automatic start`. Disclosure: SL `Tempo uporablja lokacijo v ozadju, tudi ko je aplikacija zaprta ali je ne uporabljaš, da pred odsekom sekcijskega merjenja samodejno začne vožnjo. Lokacija ostane na telefonu. Izklopiš lahko kadarkoli.` EN `Tempo uses location in the background, even when the app is closed or not in use, to start a drive automatically before an average-speed section. Location stays on your phone. You can turn this off at any time.` Use the same meaning in the iOS Always string.
- [ ] **Step 3:** Show the reason when paused: missing Always, imprecise location, or Background App Refresh off, with a settings button.
- [ ] **Step 4:** Note in `store-review.md`: Google Play needs the background-location declaration, a video of about 30 s and the in-app disclosure. Apple needs a review note explaining Always. Commit `feat(settings): offer automatic start with disclosure`.

### Task 10: Field validation

A passenger operates the phone. Never speed for a test.

- [ ] **Step 1:** For each section and platform, do three passes: app closed for over an hour, phone locked. Log wake reason, seconds and metres before the portal at first usable fix, alert delivered, average, self-end. No coordinates.
- [ ] **Step 2:** Also test the opposite direction, joining at the last on-ramp, another trip with no section, after reboot and first unlock, Low Power Mode, and one full day of battery use.
- [ ] **Step 3:** Accept when the drive starts before the portal in at least 11 of 12 passes per platform and never in the opposite direction. On late wakes tune only the radii in the catalog, then repeat.
- [ ] **Step 4:** Record results in `docs/device-tests.md`. Until then the UI and store text must not promise reliability.

### Task 11: A2 portals (blocked on evidence)

**Needed:** the position of both portals toward Novo mesto, from a passenger photo with location taken under each portal (two passes), or chainage from DARS or MIRS.

- [ ] **Step 1:** Rebuild the polyline from OSM ways 369885888, 150858031, 71956127, 71956091, 150811531, 344539717, 369885892, 164790524, 343509785, 343509786, 344543029, 1205880189, 1205880190, 73533373, 344543033, 164790654, 84483989. Place both gates and check that the road distance is 5,250 to 5,350 m.
- [ ] **Step 2:** Move the approach target to the confirmed entry and recompute both regions.
- [ ] **Step 3:** Set `measurementEnabled: true`, empty the `paused` set in the test, run the suite, make one field pass, commit `feat(catalog): enable Grosuplje–Višnja Gora with confirmed portals`.

## Order and final checks

Tasks 1 to 4 are Dart only and come first. Then 5 → 6 and 7 → 8, which are independent of each other. Then 9 and 10. Task 11 can happen whenever the evidence arrives.

Before merge: full `flutter test --no-pub`, `flutter analyze --no-pub`, Kotlin and Swift tests, both release builds, `git diff --check`, security review of permissions, updated `tasks/context.md`.
