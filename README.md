# Tempo

Internal Flutter app for iOS 17+ and Android 10+. Use **Demo drive** (Slovenian **Demo vožnja**) on the first screen to play a fictional GPS route offline. The demo never prompts for location or sends system alerts. End it to return to setup. If automatic testing is armed, turn it off first.

**Start drive** requests native location permission when needed. On iOS, tap **Start drive** again if the request times out. Manage an existing grant under **Settings → Location access**. Use **Stop drive** at the top of the drive screen or the Android notification. Section readings are informational. Follow posted signs, temporary restrictions and road conditions.

## Local development

Use the existing project and app identifiers. The name on both phones is Tempo. The earlier product name remains in the historical [source specification](docs/PACE_Dovoljenja_2026-12-21.md). Work locally without publishing or changing signing credentials.

On this Mac attach the sparse bundle only if TempoDev is not already mounted. Keep Android emulation off this Mac. Run builds sequentially.

```sh
hdiutil attach /Volumes/PortableSSD/AMSSolutions/Tempo/TempoDev.sparsebundle
cd /Volumes/TempoDev/Tempo
export PATH="$HOME/flutter-3.44/bin:$PATH"
export GRADLE_USER_HOME=/Volumes/TempoDev/gradle
export TMPDIR=/Volumes/TempoDev/tmp
mkdir -p "$TMPDIR"
flutter pub get
flutter analyze
flutter test --concurrency=1 --coverage
flutter build ios --debug --no-codesign
flutter build apk --debug --flavor store
(cd android && ./gradlew :app:testInternalDebugUnitTest :app:testStoreDebugUnitTest --max-workers=2)
```

Android has two flavors with the same app ID, and every Android command needs `--flavor`. `store` is the ordinary app. `internal` adds the Android Auto screen for testers and must never be published. Outputs are `build/app/outputs/flutter-apk/app-<flavor>-release.apk` and `build/app/outputs/bundle/internalRelease/app-internal-release.aab`. iOS has no flavors.

For a provisioned test phone use `flutter run -d <device-id>`, on Android with `--flavor store`. Keep the Mac connected until the debug session stops. Use an independently signed build for actual cold-start measurements. Never distribute the existing Android debug-signed configuration. Use Git to transfer source and regenerate outputs. Close tools using TempoDev and eject it before ejecting PortableSSD.

## Internal controls

- Settings switches language and theme. Alerts require a separate user action. Try speech only while parked. Focus, notification channels and calls can prevent delivery.
- Debug only. Long-press **TEMPO** for the last 200 in-memory diagnostics. Copy exports a sanitized summary to the OS clipboard. Clear removes the event log. It does not erase existing clipboard copies.
- To test a background warning, enable alerts, start a manual drive while parked and long-press **TEMPO**. Choose **DEMO · Test background warning** and switch apps or lock within 60 seconds. A fresh, non-replayed native event while hidden triggers a separate fictional replay and one labeled notification attempt. Inspect the log after returning. No measurements from this replay enter the live display.
- Automatic start is off by default. Turn it on in Settings while parked, grant precise access and then background (Always) access. If Android opens Settings, grant access and deliberately enable again. There is no guarantee after force quit, and it is not yet verified on the road.

See the [design decisions](docs/architecture.md), [device matrix](docs/device-tests.md) and [review checklist](docs/store-review.md).
