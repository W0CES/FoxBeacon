# Fox Beacon 1.0.0 — First release

Build 40. December 30, 2026. First public release.

The fox is on the air! Fox Beacon is a standalone Android amateur radio transmitter hunt controller by John Bowerman (W0CES). No central server, subscription or additional controller is needed for normal hunts.

## Supported radios
- BTECH UV-PRO
- VGC/VERO VR-N76

Both were confirmed by the project owner to have passed RF tone/voice ID, STOP and disconnect tests. The owner has reported successful operation of the signed release APK. Independent unattended reliability is not guaranteed. Restore the default Bluetooth model name if a renamed device does not appear.

## Included
- Nine selectable beacon sound patterns, including random mix.
- Voice and/or CW station ID, optional custom spoken announcement, installed voice selection, speech rate and pitch.
- Configurable transmission, standby, start delay and shutdown timers; clear number validation.
- Compact collapsible saved settings; local radio setup confirmation; hunt status screen, timers, animated fox and STOP.
- Optional DTMF start/pause/resume/shutdown and spoken acknowledgments; receive-monitor mute.
- Optional screen-off hunts with foreground notification and independent radio TX timeout recommended.
- Demo Mode with isolated settings and simulated operation without a radio.
- Responsible-use notice and project credits.

## Future support
VR-N7600, Radioddity DB50-B, TIDRADIO TD-H3 Plus and TD-H9, Kenwood TH-D75A and analog/USB audio interfaces are not supported in this release. Developer diagnostics are available only in in-house builds, not the public UI. Future multi-fox and contest features remain separate roadmap ideas.

## Install and verify
Use the release-signed APK only. See RELEASE_SIGNING.md and the getting started guide. Upgrading from a debug-signed test build requires uninstalling it first; record settings before doing so. Follow local amateur radio requirements, confirm radio frequency, power and transmit timeout, and disable automatic APRS position reports if desired. Supervise initial operation and verify STOP.

## Download and verification

- APK: FoxBeacon-1.0.0+40.apk (75,695,756 bytes)
- Android 7.0 or newer (API 24); arm64-v8a, armeabi-v7a and x86_64
- Application ID: org.foxbeacon.app
- APK SHA-256: `91ede53c4cb2feb175829eea315a0a355c1500c08956fdb7b9757200374dc9d3`
- Release signing certificate SHA-256: `67724bf20afae6a54d832f8e4b5fdd7ccc709261af94af36d303b0ff433813a3`

Obtainium users can add the repository URL https://github.com/W0CES/FoxBeacon to install and track new releases. Report issues using the GitHub issue tracker.
