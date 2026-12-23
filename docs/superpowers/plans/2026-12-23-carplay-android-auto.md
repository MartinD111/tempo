# CarPlay and Android Auto: Implementation Plan

**Plan ID:** 20261223-car-displays · **Risk:** HIGH (Info.plist, manifest, signing, new targets) · **Founder approval:** required before Task 1 · **Branches:** one per phase, named below

**Goal:** While a drive runs, the car screen shows the section, its average, the limit and the current speed. The phone stays in the pocket.

**Approved 2026-12-23** for Phases 1 to 3, with Phase 4 limited to the entitlement text and Phase 5 left out. The road test (Phase 0) is still open, so nothing merges into main until the founder confirms it. The company has a Google Play Console account and an Apple Developer account.

**Principle:** Dart measures, the car only displays. No section logic in Swift or Kotlin. A car display that fails must never stop or change a drive.

## What the platforms allow (checked 2026-12-23)

| Route | Works for | Limits that shape the design |
| --- | --- | --- |
| Live Activity in CarPlay | iOS 26+, no CarPlay entitlement | Needs the `small` activity family. View only. **Normally starts only while the app is in the foreground**; a `LiveActivityIntent` is the exception. Ends after 8 h. |
| CarPlay app, "driving task" | iOS 16+, Apple must grant the entitlement | **Data may refresh at most every 10 s**, "no real-time engine data". Depth of 2 templates, 3 from iOS 26.4. |
| Android Auto, internal | Car App Library | **"Unknown sources" does not cover Car App Library apps.** A real car needs an install through Play Internal App Sharing or an internal test track. The desktop head unit (DHU) works without Play. |
| Android Auto, public | Play review | Tempo fits no category. POI is for finding places, IoT for connected devices, Navigation needs turn-by-turn directions. |

These correct our earlier estimate on two points: Android Auto testing in a car goes through Play Console, and a Live Activity does not appear by itself on an automatic start.

Sources: [CarPlay App Programming Guide, 2026-10-13](https://developer.apple.com/carplay/documentation/CarPlay-App-Programming-Guide.pdf) · [Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities) · [LiveActivityIntent](https://developer.apple.com/documentation/appintents/liveactivityintent) · [Testing apps for cars](https://developer.android.com/training/cars/testing) · [Car app categories](https://developer.android.com/training/cars/apps/library/configure-manifest) · [PaneTemplate](https://developer.android.com/reference/androidx/car/app/model/PaneTemplate)

## Order

| Phase | Result | Waits on |
| --- | --- | --- |
| 0 | Measuring and the automatic stop confirmed on the road | Test drives |
| 1 | One car snapshot from Dart | Phase 0 |
| 2 | iPhone Live Activity | Phase 1, an iPhone on iOS 26 |
| 3 | Android Auto for internal testers | Phase 1, Tempo app record in Play Console |
| 4 | Full CarPlay app | Apple's entitlement |
| 5 | Decision on public Android Auto | Phase 3 |

Request the entitlement (Task 7) as soon as the plan is approved. It costs nothing and its waiting time is unknown.

## Phase 1: Car snapshot · `feature/car-snapshot`

**Task 1. Snapshot model.** Create `lib/tracking/car_snapshot.dart` and `test/car_snapshot_test.dart`.

- A pure function maps `SectionReading`, trip average, current speed and language to `CarSnapshot`: `phase` (`waiting`, `approaching`, `measuring`, `over`, `completed`, `noSignal`), `sectionName`, `limitKmh`, `averageKmh`, `currentKmh`, `remainingMeters`.
- Speeds are whole numbers from `roundKmh`, so the car and the phone always agree. Unknown values stay null and show as `—`, never as 0.
- Average is the main value and current speed the second one, as on the phone.
- Tests: one per phase, missing GPS, standstill, limit exactly reached, both languages.

**Task 2. Channel.** Create `lib/tracking/car_port.dart`; wire it in `lib/main.dart` as a `Session` listener.

- Use the existing channel name `si.sekcijsko.app/car_bridge` with one method `update` and one method `end`.
- Send on a phase change at once, otherwise at most once per second and only when a shown value changed.
- Send `end` when a drive ends for any reason. Swallow and log a missing native side.
- Tests: throttling, immediate phase change, `end` after stop, automatic end and dispose, and a throwing channel that leaves the drive running.

## Phase 2: Live Activity · `feature/ios-live-activity`

**Task 3. Widget extension.** Add target `TempoLiveActivity` (`ios/TempoLiveActivity/`), set `NSSupportsLiveActivities` in `ios/Runner/Info.plist`, and share `TempoActivityAttributes.swift` between both targets.

- Layouts: `small` for CarPlay and Apple Watch, Lock Screen, Dynamic Island. Add `.supplementalActivityFamilies([.small])` behind `if #available(iOS 18, *)`; the app keeps its iOS 17 minimum.
- `small` shows the average large, the limit sign, then current speed. Over the limit changes colour and text, not colour alone.
- Signing: the extension needs its own bundle ID under the app's. Check first that the existing wildcard profile covers it. Do not create profiles automatically.

**Task 4. Lifecycle.** Create `ios/Runner/Native/TempoLiveActivity.swift`, attached in `AppDelegate.startEngine()`.

- Start on a manual drive, which always begins in the foreground. Update from `car_bridge`. End on `end`, leaving the final average visible for 60 s.
- Set `staleDate` 15 s ahead on every update, so a dead app never shows an old speed as current.
- On launch end every activity left over from an earlier process.

**Task 5. Automatic drives: test before building.** An automatic start happens in the background, where `Activity.request` is normally refused.

- Try a `LiveActivityIntent` run by a Shortcuts automation "When CarPlay connects". It would show "Tempo is ready" and turn into the drive. Confirm on a real iPhone that it runs without a tap and that later background updates arrive.
- If it works, add a short setup guide in Settings. If it does not, automatic drives keep today's notifications, and Settings says that the car view needs a manual start.
- Push-to-start is out: it needs a server, and Tempo works entirely on the phone.

**Done when** a manual drive shows the average in CarPlay (Simulator, then a car) with the phone locked, values match the phone, and the view disappears after the drive.

## Phase 3: Android Auto, internal · `feature/android-auto-internal`

**Task 6. Car service.** Add `androidx.car.app:app` and `app-projected` 1.8.0 (stable since 2026-12-16). Move the car files from `android/app/src/parked/` into a new `internal` product flavor, so the public build contains no car service.

- Flavors change build commands and APK paths. Update README and CI in the same commit.
- Declare `SekcijskoCarAppService`, `automotive_app_desc` and `minCarApiLevel` only in that flavor. Use category IOT for testing only.
- Rewrite `DriveCarScreen`. The parked version puts speeds in the title and row titles. Each change then counts as a new template, and the host closes the app after five. Keep the title, row count and row titles fixed and put values in the row text.
- Refresh at most every 2 s, and at once when the phase changes.
- Replace `ALLOW_ALL_HOSTS_VALIDATOR` with the official host allowlist outside debug builds.
- The car screen shows a drive but does not start one: Android starts a manual drive only with the app visible.
- Test the screen with `app-testing`, then on the DHU, then in a car through Internal App Sharing.

**Before the car test:** a Tempo app record in Play Console, to be confirmed by the founder. A release key is not needed for that test: [Internal App Sharing](https://support.google.com/googleplay/android-developer/answer/9844679) accepts any key and re-signs the build. A test track or public release does need one. The build uses the debug key today. The key is the founder's decision and must be backed up.

**Done when** a 20-minute drive with a section runs in the car without a template error.

## Phase 4: CarPlay app · `feature/carplay-app`

**Task 7. Entitlement.** The founder requests `com.apple.developer.carplay-driving-task` at developer.apple.com/carplay. Describe the task as knowing the section, its limit and the average while driving. State the 10-second refresh and that no real-time speed is shown.

**Task 8. App, only after approval.** Rebuild `ios/Runner/CarPlay/` on the Phase 1 snapshot. The files are in the project but in no build target.

- One `CPInformationTemplate`: section, average, limit, remaining distance. **No current speed.** Refresh every 10 s; section start and end count as events, not periodic refresh.
- Add the CarPlay scene to `Info.plist`. It must call `startEngine()`, because CarPlay can launch Tempo without the phone screen.
- CarPlay notifications are allowed for driving task apps from iOS 18.4. Use them only for section start and exceeding the limit.
- Once the entitlement is in a build, the Tempo icon appears for every CarPlay user. Merge only when ready for the public.

If Apple declines, the Live Activity remains the iPhone solution.

## Phase 5: Public Android Auto

Do not submit under a category that does not fit. After Phase 3, choose between keeping it internal and showing drive alerts through ordinary notifications. A real navigation app would be a different product.

## Risks

| Risk | Response |
| --- | --- |
| The car view distracts | Few values, no animation, no interaction needed while driving |
| An old value looks current | `staleDate` on iOS, `noSignal` on both, test with location switched off |
| Car code breaks a drive | One-way channel, errors swallowed and logged, regression test in Task 2 |
| Average is wrong in weak GPS | Phase 0 first. A larger screen does not fix a measurement |

## Verification for every phase

`flutter test`, `flutter analyze`, Kotlin unit tests, `RunnerTests`, release builds for both platforms, then the matching row in `docs/device-tests.md`. Nothing counts as working in a car before it has been seen in one.
