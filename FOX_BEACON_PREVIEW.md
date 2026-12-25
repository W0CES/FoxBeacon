# Fox Beacon 0.3.0 — standalone Android preview

A derivative of the Apache-2.0 HTCommander project by Ylian Saint-Hilaire. The original source and working FoxTX bench builds remain untouched in the adjacent HTCommander and APK folders. The new Android application ID is `org.foxbeacon.app`.

## Build (Windows Command Prompt)

```cmd
cd /d "C:\Users\cedri\Documents\Codex\2026-12-22\new-chat-3\work\FoxBeacon"
C:\src\flutter-3.47.9\bin\flutter.bat build apk --debug
```

APK: `build\app\outputs\flutter-apk\app-debug.apk`.

Uses the previous working toolchain: Java 17, Gradle 9.3.1, AGP 9.1.1, Android API 37 and the locally patched plugins. Normal Flutter build performs pub resolution; the source includes the locked dependency versions.

## Bench test checklist

1. Close/disconnect the old bench app and pair the radio through Android settings.
2. Attach a suitable dummy load and set low power on the radio. Select the intended simplex channel manually.
3. Open Fox Beacon, find the paired radio, select it, and wait for Radio ready. If audio is not ready, tap Audio.
4. Set a valid callsign, voice/CW, sound and timing; arm and choose Test for one cycle.
5. Verify audio, ID and unkeying using a separate receiver. Try Start, STOP, disconnect, delayed start and scheduled shutdown. Check that the app stops on background/lock and cannot restart without arming.
6. Verify saved settings by disconnecting/reconnecting and restarting.

The screen stays on while the activity is visible. The preview deliberately stops on foreground loss; screen-off/background operation is not yet implemented. Set an independent radio TX timeout. A completed audio cycle is not independent proof of RF. No automatic frequency changes or automatic hunt restart.

The launcher fox icon is provisional. HTCommander-related source modules and plugins remain bundled to preserve the proven radio stack; the home UI does not launch their features. A leaner dependency list, branding artwork, background service and actual radio testing are future work. The new entry point and panel passed Dart static analysis (style info only) and the waveform smoke test passed all sound patterns and voice/CW checks. Android APK build and hardware checks are pending.
