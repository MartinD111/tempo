# Lessons
- Never let the end of a drive depend only on a successful measurement. Use the position as a second signal.
- "Unknown sources" in Android Auto does not cover Car App Library apps. Check platform limits in primary docs before estimating.
- Open /Volumes/TempoDev/Tempo only after attaching the external APFS bundle. Use Git for transfers. The exFAT folder is a container, not the worktree.
- Android SDK 37 on this host uses the package name platforms;android-37.0. No Android emulator on this Mac. Use the external Gradle home, one worker and bounded heap.
- Even an external iOS simulator can consume several GiB of internal swap. Avoid concurrent builds, prefer a provisioned iPhone and monitor internal free space. Wait for READY before backgrounding a smoke target.
- Keep the original Flutter and native toolchains intact. Guard permission callbacks until foreground resume. Never infer service health from granted access or count a backlog as timely delivery.
- A compatible development wildcard profile can cover a paired test phone even without an exact bundle ID match. Verify the signed app, installation and launch independently. A locked phone can accept the install and still reject launch.
