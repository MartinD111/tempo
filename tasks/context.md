# Tempo • MPC v5
2026-12-21. Worktree /Volumes/TempoDev/Tempo on external APFS, branch feature/internal-drive. Upstream main a271e4f cloned via SSH and pulled before edits. No push, merge, distribution or signing credential change. Flutter 3.44.9 / Dart 3.12.2, Xcode 26.6. Use the external build environment in README. Do not install an Android emulator on this Mac.

The internal slice is implemented. Setup offers GPS diagnostics and offline Demo drive. Live section results remain disabled. The previous shell and history modules were preserved outside the active app in reference/phase1. Legacy car integrations are inactive. No prior data was migrated.

Verification at 09aa08e — 51 Flutter tests passed, including mocked channel and background-warning tests. LCOV 1,024/1,244 lines overall, 264/264 in lib/domain. Flutter analysis clean. Two Kotlin unit tests passed, release Kotlin and manifests compiled. Debug APK built for min 29, compile 37, target 36. Unsigned iOS debug build passed, final minimum 17 and SL/EN resources checked. Swift checks passed for debug and release. Three native tests ran on macOS, excluding the iOS-only authorization assertion.

Simulator app built with a verified ad hoc signature. The attempted live smoke test reached launch but produced no evidence file before shutdown under memory pressure. The probe now fails without a fresh paused stream event and confirmed stop. This revised probe has been analyzed and has not run. Both temporary simulator and Android emulator data sets were removed.

Next priority — provision Tempo for a physical iPhone under a confirmed team, then verify the manual background path and notification latency using docs/device-tests.md. Check blockers before continuing.
