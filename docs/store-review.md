# Internal review checklist

This build is a prototype. Do not submit while the road catalog is unverified. No store listing, pricing, developer accounts or signing assets were changed.

- Review note for today's behavior — Start drive tests precise GPS speed while another app is open or the screen is locked. Stop in Tempo or use the Android notification. Demo drive uses a fictional route without location access. No account is needed. There are no verified live sections.
- Internal builds only — the automatic experiment checks brief wake-ups with explicit permission. Disable in Settings. It cannot certify a section or promise recovery after termination. Remove experimental keys and controls from any public artifact and check the final plist and merged release manifest.
- Google Play — check current requirements for precise location, location foreground service, background access if shipped, activity recognition and target SDK. Demonstrate disclosure before the prompt, settings return, foreground notification and Stop on the submitted build. Validate signed AAB and 16 KB library support. Test without Play services.
- Apple — verify signing, entitlements, localized usage descriptions, background justification, privacy manifest reasons, SDK signatures and real behavior with Focus and lock. Do not claim CarPlay or Live Activities.
- Before a paid Slovenia release — verify data provenance, applicable local rules, territory boundaries, pricing and contracts. Publish a privacy policy and link it in the app. Audit actual release traffic, speech engine and retention before making a data collection declaration. Recheck store rules on submission day. Never promise fine avoidance.
