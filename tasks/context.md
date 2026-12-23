# Tempo • MPC v5
2026-12-23 (afternoon). At the founder's request every speed the app shows, stores or warns on is measured speed + 4 km/h (`speedOffsetKmh`, standstill stays 0). Catalog gained the internal test section `test-koper-markovec-planet` (Koper, 1.94 km, limit set to 50, manual start only, no wake regions). It begins down the street on purpose: the repo is public. 147 Flutter tests and analysis pass. Not driven yet.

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
