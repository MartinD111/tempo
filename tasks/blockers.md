# Open
- No verified catalog of road geometry, limits or enforcement status. Both live measurement and real approach registration remain disabled.
- Runner has no development team configured for standard Xcode signing. Offline signing with an existing wildcard profile worked for local testing. Do not change credentials or create profiles automatically.
- Neither device has verified live native delivery. The temporary iOS 26.5 simulator reached the launch image without reporting a sample. It was removed due to Mac memory and swap pressure. Android emulator testing is out of scope on this Mac by user request.
- Warm background delivery, cold launch, warnings, speech, permission recovery, proximity, battery consumption and 24/72-hour idle reliability require hardware evidence. No headless Dart engine is registered. Cold native capture alone does not establish timely warnings.
- AGP 9.0.1 warns that API 37 exceeds its tested 36.1 and issues Kotlin compatibility and deprecation warnings. Current builds pass. Check a toolchain upgrade separately. The existing debug signing configuration is not for release.
