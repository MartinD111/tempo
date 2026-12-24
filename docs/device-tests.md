# Field validation

No physical results are claimed. Use a passenger to collect observations. Simulate all speeding. Do not edit the production catalog to make a demonstration work.

| Test group | Versions | Owner / state |
| --- | --- | --- |
| iPhone | 17, 18, 26, 27 | Mac / untested on hardware |
| iPad without reliable location | 17+ | Demo and accessibility pending |
| Pixel | Android 10/11, 12/13, 14/15, 16, 17 | Android host / pending |
| Samsung | Android 13 through 17 | Android host / pending |
| Xiaomi | Android 13 through 17, aggressive power saving | Android host / pending |
| No Play services | Android 10+ | Confirm unsupported state and demo |

For each row compare debug with a locally signed release. Automatic start is in every build and off by default. Record actual sample cadence. Never infer alert delivery from permissions, an enabled switch, service status or later replay.

1. Clean install. Try Demo before any prompt. Deny precise location, grant once, downgrade accuracy, revoke during a drive, return from Settings, then opt out. Confirm no loops, no history and no orphan service. Deny alerts separately.
2. While parked start a manual drive. Lock, switch to Maps, play Spotify, initiate a call, connect Bluetooth, test Focus and disabled channels. Test speech separately. Use the README background probe to time a labeled local notification. Stop from the app and Android notification separately.
3. Exercise motion, significant changes, 200 m exit and eligible approach regions separately. Check after 24 and 72 hours idle without opening the app first. Compare a warm engine, OS termination, user termination, Android Force Stop, reboot, iOS first unlock, airplane mode and low power. Confirm that reboot does not start a drive.
4. Replay `assets/demo/drive.gpx` through the Dart tests. Use the same waypoints in Xcode and on the Android test host. The live catalog stays empty, so OS simulation verifies capture only. Check wrong direction, parallel roads, missed entry, early exit, consecutive sections, congestion and tunnels against an independent timestamp reference.
5. Log mode, hardware, OS, build, idle duration, trigger time, first usable fix latency, signed entry error, missed events, false wakes, notification delay, speech outcome and battery percentage per hour versus a control run. No coordinates or identifiers. A missing entry or exit must never give a final average.

## Automatic start: not yet verified on any phone

A passenger operates the phone. Never speed for a test. Record no coordinates.

**First, parked (Android and iPhone)**

- Cold start, background and return, saved history. A manual drive with the screen locked. On Android also rotation, back and reopen, permission prompts.
- Turn on Settings → Automatic start. The disclosure comes before any system prompt. Declining leaves manual drives working.
- Remove Always or Precise location (and on iOS Background App Refresh). Settings says why it is paused; restoring it re-arms without opting in again.
- After a reboot and first unlock the triggers come back without opening the app (Android), or on the next wake (iOS).
- On the iPhone turn Low Power Mode on and off again, and Location Services off and on, without opening Tempo in between. The next approach still wakes it.
- On Android, with activity recognition denied, switch location off and on without opening Tempo. Within about 15 minutes the regions are registered again.
- Let a wake happen indoors or in a garage. GPS stops after about 3 minutes.
- While a wake is waiting, Settings and the manual start stay usable.
- On the iPhone run the `RunnerTests` target.

**Then on the road, per section and platform**

Three passes each, app closed for over an hour and phone locked.

| Section | Platform | Pass | Wake reason | First usable fix before portal (s / m) | Alert heard | Average shown | Ended by itself |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A1 Podmilj – Ločica | | | | | | | |
| A1 Logatec – Vrhnika | | | | | | | |
| A2 Brod – Vodice | | | | | | | |

Also: a jam through a portal, a locked iPhone through a tunnel (compare the average with an independent clock), the opposite direction, joining at the last on-ramp, a trip with no section, after reboot, Low Power Mode, and one full day of battery use. Watch city driving near Ljubljana: each significant movement within 16 km of an entrance can start a short GPS check.

Accept when the drive starts before the portal in at least 11 of 12 passes per platform and never in the opposite direction. On late wakes change only the region radii in `assets/data/catalog.json`, then repeat. Until then the app and store text must not promise reliability.

## Car displays: nothing seen in a car yet

Checked on the Mac only: the life cycle in Swift tests, the card layouts as rendered images, and the builds. A passenger operates the phone. Never exceed the limit for a test.

### iPhone Live Activity (iOS 26 for CarPlay)

A manual drive starts the card, because the app is open. An automatic drive starts in the background, where iOS normally refuses a card; it gets one only once the app is opened.

1. Parked: start a drive and lock the phone. The card is on the Lock Screen. Stop in the app and it disappears.
2. Remove the card by swiping. The drive continues and the card stays away until the next drive.
3. Lose GPS during a drive, for example in a garage. Within about 5 s the current speed becomes "—" and the text says that GPS is unreliable. The large number changes to the trip average, with its label, as on the phone. Switching Location Services off ends the drive and removes the card.
4. Force quit Tempo during a drive. Within 15 s the card says "Ni svežih podatkov". Reopening Tempo removes it.
5. Turn off Settings → Tempo → Live Activities. A drive works as before.
6. CarPlay Simulator, then the car: average, limit and current speed match the phone, and the text is readable at arm's length.
7. Drive a section with the phone locked. The final average stays for about 60 s after the drive ends.

8. Dynamic Island, with alerts on and another app open: while approaching, the island shows the distance and the limit. When the section average passes the limit it opens once with a sound and closes by itself. A high current speed alone must not open it. Use a section with a low limit in the Simulator or on a closed road, never by speeding.
9. Note whether the ordinary "Observe the limit" notification covers the open island, and how long the island stays open.
10. Mute alerts: the island must not open.

| Check | iOS | Where (Simulator / car) | Result |
| --- | --- | --- | --- |
| Distance in the island while approaching | | | |
| Island opens once when the average passes the limit | | | |
| Notification and open island together | | | |
| Manual drive, phone locked | | | |
| Values match the phone | | | |
| Old values never look current | | | |
| Card gone after the drive | | | |

### Android Auto (internal flavor)

The car service has not run in a car or on the desktop head unit (DHU). "Unknown sources" does not cover it: a car needs an install through Play Internal App Sharing or an internal test track. The DHU works with a phone connected by cable and needs neither.

1. Install the internal build. An installed Tempo signed with another key has to be removed first, which deletes its history.
2. DHU first: `flutter build apk --release --flavor internal`, install it, then run the head unit from the Android SDK with `./desktop-head-unit --usb`.
3. Open Tempo in the car without a drive: four rows, "Ni aktivne vožnje".
4. Start a drive on the phone while parked, lock it and drive for 20 minutes including a section. No template error may appear and Tempo must not close.
5. Lose GPS: the current speed becomes "—".
6. Unplug the phone during a drive. The drive continues on the phone. Plug it in again and the view returns.
7. End the drive. The result stays for about a minute without a current speed.

| Check | Phone, Android | Where (DHU / car) | Result |
| --- | --- | --- | --- |
| 20 min with a section, no template error | | | |
| Values match the phone | | | |
| Unplugging leaves the drive running | | | |

### Card without opening the app (experiment, Task 5)

Decides whether automatic drives can have a card. The action exists only in a build made with:

```sh
FLUTTER_XCODE_TEMPO_SWIFT_FLAGS=TEMPO_CAR_TEST flutter build ios --release
```

1. Install that build and open Tempo once. Then leave it; do not force quit.
2. Shortcuts → Automation → + → CarPlay → Connects → Run Immediately → New Blank Automation → add the Tempo action "Tempo: preizkus kartice CarPlay".
3. Lock the phone, wait a minute and connect CarPlay. Do not touch the phone.
4. A card should appear and count to 8/8 over about 16 s, then say "Tempo je pripravljen". Each line ends in "ozadje" (background) or "odprta" (open).
5. Repeat after a restart and first unlock, and once more after force quitting Tempo.
6. With automatic start on, drive into a section without touching the phone. The same card should turn into the drive.

| Question | Yes / no | Note |
| --- | --- | --- |
| Did the card appear without a tap? | | |
| Did iOS ask for confirmation? | | |
| Did it count to 8/8 with "ozadje"? | | |
| Did it show in CarPlay? | | |
| After a restart? After a force quit? | | |
| Did it become the automatic drive? | | |

## Isolated iOS simulator probe

This is a test-only target on a disposable device. Grant only simulated while-in-use location. It rejects hardware and does not request permissions. For live testing use the normal app. Use an external simulator set and remove it after testing.

```sh
flutter build ios --simulator --debug --dart-define=TEMPO_SIMULATOR_TEST=true -t integration_test/ios_location.dart
simulator() { xcrun simctl --set /Volumes/TempoDev/Simulators "$@"; }
id=$(simulator create 'Tempo External' com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro com.apple.CoreSimulator.SimRuntime.iOS-26-5)
simulator boot "$id"
simulator bootstatus "$id" -b
app=si.sekcijsko.sekcijskoMerjenje
simulator install "$id" build/ios/iphonesimulator/Runner.app
simulator privacy "$id" grant location "$app"
simulator location "$id" start --speed=20 --interval=1 0,-150.0026979648 0,-149.9743693342
simulator launch "$id" "$app"
result="$(simulator get_app_container "$id" "$app" data)/tmp/tempo-smoke.txt"
for attempt in {1..60}; do grep -qs READY "$result" && break; sleep 1; done
if grep -qs READY "$result"; then
  simulator launch "$id" com.apple.Preferences
  for attempt in {1..45}; do grep -qE 'PASS|FAIL' "$result" && break; sleep 1; done
fi
cat "$result"
grep -q '^PASS ' "$result" || echo 'Probe failed or incomplete'
simulator shutdown "$id"
simulator delete "$id"
flutter build ios --debug --no-codesign -t lib/main.dart
```

On an iOS test Mac with a compatible device, use `xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner -destination 'platform=iOS,id=<device-id>'`. The current Mac is dedicated to iOS device testing. On the Android host use `flutter run --release -d <device-id>` and test Android 17 separately.
