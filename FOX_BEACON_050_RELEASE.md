# Fox Beacon 0.5.0 branded beta preview

- Approved logo board and transparent hide-and-seek mascot are preserved in `brand-source`.
- `tool/prepare_fox_brand.ps1` extracts the approved design-board logo and icon, retains mascot transparency, and generates required launcher icon densities plus Android adaptive resources.
- The connection screen displays the logo, the title bar uses the fox icon, and the About dialog uses the mascot, actual package version, and HTCommander license attribution.
- 0.4.2 remains the known-good baseline APK; no TX engine, timing, sound, station ID, settings or background service behavior was intentionally changed for this release.
- AAPT2 resource compilation and image inspection passed. Build the full APK with Flutter 3.47.9 and confirm appearance, rotation, small-screen scrolling, existing settings and RF behavior using the beta checklist.

Build in normal Command Prompt:

```cmd
cd /d "C:\Users\cedri\Documents\Codex\2026-12-22\new-chat-3\work\FoxBeacon"
C:\src\flutter-3.47.9\bin\flutter.bat build apk --debug
```

APK: `build\app\outputs\flutter-apk\app-debug.apk`. The new icon should appear on Android's launcher after installing the update; if the launcher caches the prior icon, restart the launcher/phone or remove and re-add the home-screen shortcut (no app uninstall required).

For automatic versioned APK filenames, run `build-foxbeacon.cmd` instead of the direct Flutter command. It reads the version and build number from pubspec.yaml and copies the newly built APK to `build\app\outputs\flutter-apk\FoxBeacon-<version>+<build>-debug.apk`. The standard app-debug.apk is also retained.
