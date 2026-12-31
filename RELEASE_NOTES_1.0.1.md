# Fox Beacon 1.0.1 (build 41) — Google Play readiness

This maintenance update adds a privacy policy to the first-run license notice and About screen. The policy is bundled with the application for offline reading, and the latest online copy is intended to be hosted on GitHub Pages. No login or internet connection is needed to read the bundled policy.

- Public support contact: foxbeacon@mackayz.com.
- Google Play intended audience: adults aged 18 and older.
- English remains the UI language; localization is planned for a later release.
- Radio compatibility, transmit timing, DTMF commands, beacon sounds, and existing saved settings are unchanged.
- Public builds keep in-house developer tools disabled.

## Before distribution

Verify that the online policy is at `https://w0ces.github.io/FoxBeacon/privacy.html` and can be opened without signing in. Build and test the public APK with `build-foxbeacon-release.cmd`. Use `build-foxbeacon-play.cmd` for the signed, versioned Android App Bundle (AAB) for Google Play. Confirm the release build signature, privacy-policy access before initial acknowledgment and in About, and regression-test a hunt and STOP on supported radio hardware. Do not publish the release until testing and policy declarations are complete.
