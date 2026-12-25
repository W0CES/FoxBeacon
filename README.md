# Fox Beacon

An Android amateur-radio fox-hunt transmitter controller by John Bowerman (W0CES). Fox Beacon cycles selectable audible beacon patterns and station identification with configurable transmit and standby intervals.

## Current development

Version 0.7.4 (build 25) is a development build, not a public release. The BTECH UV-PRO has been successfully bench-tested with Fox Beacon. New radio transports are experimental until both RF keying and transmitted audio have been verified.

| Radio / interface | Status |
| --- | --- |
| BTECH UV-PRO | Bench-tested with earlier Fox Beacon builds |
| TIDRADIO TD-H3 Plus | Experimental Bluetooth diagnostics; no verified automatic RF audio and PTT |
| TIDRADIO TD-H9 | Experimental discovery; transmit support unverified |
| Kenwood TH-D75A | Planned investigation |
| Analog audio / VOX, wired or USB audio interfaces (including BTECH APRS-K1 and APRS-K1 PRO) | Proposed; not yet validated |

## Features

- Selectable tone patterns, including random mix
- CW and/or synthesized voice station identification and optional announcement
- Adjustable transmit, standby, initial delay and shutdown timers
- Local saved settings and voice preview
- Hunt status, countdown and stop control
- Experimental Bluetooth diagnostics and receive-only DTMF keypad-tone test (no remote control yet)

## Build

Install Flutter and the Android SDK/toolchain. The existing development setup uses Flutter 3.47.9, JDK 17 and the Android SDK/NDK specified by the project. Check your installation with flutter doctor.

From the repository root:

    flutter pub get
    flutter build apk --debug

On the existing Windows development machine, run build-foxbeacon.cmd to build an APK with its version in the filename. The script currently expects Flutter at C:\src\flutter-3.47.9\bin\flutter.bat; adjust that path for another installation. The output is under build/app/outputs/flutter-apk/.

The internal Dart package name remains htcommander for source compatibility. Local package dependencies are in third_party/ and sherpa_stubs/.

## Bench testing

Use a suitable dummy load and independently monitor the radio during development. Confirm frequency, power and radio transmit timeout before enabling a hunt. If appropriate for the hunt, disable automatic APRS position reports. Test that STOP and Bluetooth disconnect end RF transmission. See FOX_BEACON_BETA_CHECKLIST.md for acceptance checks. Unattended operation and universal radio support are not yet verified.

## Credits and licensing

Fox Beacon development: John Bowerman, W0CES.

Based on [HTCommander](https://github.com/Ylianst/HTCommander), by Ylian Saint-Hilaire and contributors. The local upstream reference checkout is c225443e745a32ba865fd189820ff8967493219b. The original Apache-2.0 license is retained in LICENSE; third-party components retain their own license notices. See also NOTICE.md.
