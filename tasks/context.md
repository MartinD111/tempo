# Tempo • MPC v5
2026-12-24 (evening). At the founder's request everything below is merged into main and pushed, before the road test. Build 1.0.0 (6) is on the founder's iPhone. Open wish: the Dynamic Island should also appear on an automatic start. iOS refuses that from the background. The documented ways are a `LiveActivityIntent` (Task 5, a Shortcuts automation, still to be tried on the phone) or an APNs push-to-start, which needs a small server. Earlier the plan ruled the server out; that is the founder's decision.

2026-12-24 (afternoon, later). The Koper test works in both directions: `test-koper-ferrarska-nazaj` covers the north-eastbound carriageway of Ferrarska ulica, 505 m between the same two roundabouts, limit 50, OSM geometry, automatic start, wake regions 2000 m and 800 m around its entry. The carriageways are 10 to 14 m apart, so a car standing at a crossing used to match both and lost its measurement. The engine now keeps the last course while the car stands. This applies to every section. Turning back at the south-west roundabout measures both directions in one drive. Turning back between about 300 m and 800 m past the exit gets no automatic start, because the drive has ended and the phone never left the wake region. Simulated only; not driven yet.

2026-12-24 (afternoon). On `feature/ios-average-popup`, based on `feature/android-auto-internal`, the iOS card pops up once when the section average passes the limit, and the Dynamic Island shows the distance while approaching. See docs/architecture.md, "Car displays". 191 Flutter tests, 30 Swift tests on macOS, analysis and an unsigned iOS release build pass. Nothing was seen on a phone. Android is not started; the idea there is an Android 16 Live Update. An automatic drive still gets no card on iOS until the app is opened.

2026-12-24 (later). At the founder's request `test-koper-ferrarska` replaces the Koper test section: Ferrarska ulica southwestbound, 505 m, from just past the pedestrian crossing after the north-east roundabout to 22 m before the south-west one, limit 50 from the OSM sign tag, with automatic start (the founder requires it: that is the point of the test), wake regions 2000 m and 800 m around the entry. Geometry is OSM. Simulated drives pass; not driven yet.

2026-12-24. Car displays, Phases 1 to 3, are built on three local branches, each based on the previous one: `feature/car-snapshot`, `feature/ios-live-activity`, `feature/android-auto-internal`. Not pushed, not merged; main stays at fa4cfcf until the founder confirms the road test. Section measurement, the automatic stop and the catalog are unchanged. Design: docs/architecture.md, "Car displays".

Android commands now need `--flavor store` or `--flavor internal`. The Phase 4 entitlement text is in docs/carplay-entitlement-request.md for the founder to submit; no CarPlay app code was written. Tested on the Mac only: Flutter, Swift and Kotlin tests, analysis and release builds of both flavors and iOS. Nothing was seen on a phone or in a car.

Next: the founder's checks under "Car displays" in docs/device-tests.md, then Task 5 according to the result, then the merge.

2026-12-23 (evening). Martin reports that automatic start works on Android; iOS is still unverified. His Ankaran drive did not stop after the section. Two causes were found: the exit needed stricter GPS than the section itself, so the result was often dropped, and the automatic end depended on that result. Manual drives had no automatic end at all. Now both kinds end 15 s after a completed section, or 300 m past the exit when the exit was not measured. A manual drive still does not end if its section was never entered. After 30 min without a usable fix an automatic drive ends too. History always recorded manual drives; a test now covers it.

The test section is renamed to `test-ankaran-soncni-park-center` (Sončni park – center, same gates, exit 40 m before the roundabout), and its road west of the roundabout is corrected. The ring shows the average and current speed sits below it. 156 Flutter tests and analysis pass. Not driven yet. Car displays are planned in docs/superpowers/plans/2026-12-23-carplay-android-auto.md and wait for founder approval.

2026-12-23 (later). Added internal test section `test-ankaran-bolnica-center` (1.22 km, Ankaran bolnica stop to 40 m before the centre roundabout, one way, limit 50 assumed). It has wake regions, so automatic start applies to it: near radius 900 m around the entry, far 800 m at the Koper-side junction. A phone already inside a region when the drive begins gets no wake there. A drive started after the entry now names the section it is on. 149 Flutter tests, analysis, Kotlin tests and the release APK pass; Swift tests not rerun. Not driven yet.

2026-12-23 (afternoon). At the founder's request every speed the app shows, stores or warns on is measured speed + 2.5 km/h (`speedOffsetKmh`, standstill stays 0), shown with `roundKmh`: tenths up to .5 round down, .6 and up round up. The founder is tuning these against the road. Catalog gained the internal test section `test-koper-markovec-planet` (Koper, 1.94 km, limit set to 50, manual start only, no wake regions). It begins down the street on purpose: the repo is public. 147 Flutter tests and analysis pass. Not driven yet.

2026-12-23. Merged feature/auto-start-sections into main and pushed at the founder's request, so Martin can pull it. Plan docs/superpowers/plans/2026-12-23-auto-start-sections.md.

Automatic start is implemented on both platforms, off by default, in every build. Catalog approach regions wake native capture, one shared Flutter engine runs without a screen, and Dart decides whether the wake becomes a drive. Podmilj – Ločica is enabled. Grosuplje – Višnja Gora toward Novo mesto stays off until both portals have evidence.

The whole-branch review ran and its seven important findings are fixed: the timer lost on the first imperfect fix out of a tunnel, jammed portal crossings, the 60-minute wait, iOS registrations through Low Power Mode, Android retry after location is switched off, the 3-minute limit without a usable fix, and a waiting wake no longer taking over the app.

Verified on the Mac: 145 Flutter tests, analysis clean, 9 Kotlin tests, 11 Swift tests on macOS, iOS test target compiled, release APK and unsigned iOS release build. A signed build 1.0.0 (3) installs and launches on the founder's iPhone 15. No automatic start has been verified on any phone, and nothing on Android.

Next: the parked device checks and road passes in docs/device-tests.md, then the A2 portals.

## Earlier, 2026-12-21
2026-12-21. Worktree /Volumes/TempoDev/Tempo on external APFS, branch main. Upstream main a271e4f cloned via SSH and pulled before edits. Merged feature/internal-drive by fast-forward after the owner requested publication to GitHub and delivery to the paired iPhone. Flutter 3.44.9 / Dart 3.12.2, Xcode 26.6. Use the external build environment in README. Do not install an Android emulator on this Mac.

The internal slice is implemented. Setup offers GPS diagnostics and offline Demo drive. Live section results remain disabled. The previous shell and history modules were preserved outside the active app in reference/phase1. Legacy car integrations are inactive. No prior data was migrated.

Verification at 09aa08e — 51 Flutter tests passed, including mocked channel and background-warning tests. LCOV 1,024/1,244 lines overall, 264/264 in lib/domain. Flutter analysis clean. Two Kotlin unit tests passed, release Kotlin and manifests compiled. Debug APK built for min 29, compile 37, target 36. Unsigned iOS debug build passed, final minimum 17 and SL/EN resources checked. Swift checks passed for debug and release. Three native tests ran on macOS, excluding the iOS-only authorization assertion.

Simulator app built with a verified ad hoc signature. The attempted live smoke test reached launch but produced no evidence file before shutdown under memory pressure. The probe now fails without a fresh paused stream event and confirmed stop. This revised probe has been analyzed and has not run. Both temporary simulator and Android emulator data sets were removed.

Pre-merge checks passed again for the 51 Flutter tests and analysis. A separate local integration run with simulated OS channels exercised disclosure, manual start, conversion from 20 m/s to 72 km/h on screen and stop.

The iOS release build 1.0.0 (1) was signed offline with an existing development identity and wildcard profile. The signature passed strict verification. Installation over Wi-Fi was confirmed on an iPhone 15. No account or signing configuration changed. The first launch attempt was blocked by the lock screen.

Next priority — verify the manual background path and notification latency using docs/device-tests.md. Check blockers before continuing.
