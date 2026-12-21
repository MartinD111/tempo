# 20261221-internal-drive
Phase 1 • Internal drive. Local feature/internal-drive. High risk for permission changes. User requested local implementation of the platform integration and permission configuration. No distribution or account changes.
1. Objective — one safe manual session and deterministic Demo Drive on the same Dart core.
2. Scope — Flutter UI, engine, platform adapters, fixtures, tests and review notes. Preserve branding and existing app identifiers.
3. Steps — audit current behavior, test crossings, integrate session and warning state, gate experimental triggers, verify platform builds.
4. Risk — late or stale fixes invalidate results. Keep the catalog empty and experiments internal until validated.
5. Verification — formatting, analysis, domain and widget tests, native checks, merged manifests, APK, unsigned iOS and device matrix.
