<p align="center">
  <img src="assets/images/fox_beacon_icon.png" alt="Fox Beacon app icon: an orange fox holding a handheld radio" width="144" />
</p>

<h1 align="center">FOX BEACON</h1>

<p align="center"><em>The fox is on the air.</em></p>
<p align="center"><strong>Amateur Radio Transmitter Hunt Controller</strong></p>
<p align="center">By W0CES &mdash; John Bowerman</p>

<p align="center">
  <a href="ALPHA_TEST_GUIDE.md">Alpha tester guide</a> &middot;
  <a href="#watch-fox-beacon-in-action">Watch demo</a> &middot;
  <a href="#screenshots">Screenshots</a> &middot;
  <a href="#features">Features</a> &middot;
  <a href="#build">Build</a> &middot;
  <a href="FOX_BEACON_BETA_CHECKLIST.md">Test checklist</a>
</p>

Fox Beacon turns an Android device and a compatible amateur radio into a configurable transmitter for fox hunts (amateur radio direction finding). It cycles selectable audible beacon patterns and station identification with configurable transmit and standby intervals. No radio? Try Demo Mode to explore the app without RF transmission.

## Watch Fox Beacon in action

<p align="center">
  <a href="https://youtube.com/shorts/f5DKcfInwyo"><img src="docs/media/fox-beacon-demo-cover.jpg" alt="Watch the Fox Beacon Android app demo on YouTube Shorts" width="260" /></a>
</p>
<p align="center"><a href="https://youtube.com/shorts/f5DKcfInwyo"><strong>Watch the 93-second narrated demo on YouTube Shorts</strong></a></p>

See hunt setup, the beacon sounds and station identification, simulated transmit and standby cycles, and DTMF shutdown with voice acknowledgment. Recorded in Demo Mode: no RF transmission was made.

## Screenshots

Fox Beacon alpha interface (0.8.11-era layout). The callsign and announcement shown are example operator settings, not app defaults.

<table>
  <tr>
    <th>Startup &amp; interface selection</th>
    <th>Hunt settings</th>
  </tr>
  <tr>
    <td align="center"><a href="docs/screenshots/startup.jpg"><img src="docs/screenshots/startup.jpg" alt="Startup screen with Fox Beacon mascot, Bluetooth pairing and Demo Mode" width="280" /></a></td>
    <td align="center"><a href="docs/screenshots/settings.jpg"><img src="docs/screenshots/settings.jpg" alt="Six collapsed settings groups and radio setup confirmation in the scrolling settings" width="280" /></a></td>
  </tr>
  <tr>
    <th>Active transmitter hunt</th>
    <th>About Fox Beacon</th>
  </tr>
  <tr>
    <td align="center"><a href="docs/screenshots/active-hunt.jpg"><img src="docs/screenshots/active-hunt.jpg" alt="Active hunt with animated fox, transmission countdown, cycle count and STOP button" width="280" /></a></td>
    <td align="center"><a href="docs/screenshots/about.jpg"><img src="docs/screenshots/about.jpg" alt="About dialog with version, hide-and-seek fox mascot and creator credit" width="280" /></a></td>
  </tr>
</table>

Select a screenshot to view it at full size.

## Current development

Version 0.8.13 (build 39) is a development build, not a public release. The BTECH UV-PRO has been successfully bench-tested with Fox Beacon. VERO/VGC VR-N76, VR-N7600 and Radioddity DB50-B are unverified compatibility candidates using the existing HTCommander Bluetooth transport. New radios need real-device RF keying and transmitted audio validation.

For invited alpha testers, see [the alpha tester guide](ALPHA_TEST_GUIDE.md) for setup, useful test cases and feedback instructions.

| Radio / interface | Status |
| --- | --- |
| BTECH UV-PRO | Bench-tested with earlier Fox Beacon builds |
| VERO/VGC VR-N76 | Existing Bluetooth Classic transport; expected compatible, awaiting Fox Beacon hardware tests |
| VERO/VGC VR-N7600 (mobile) | Existing Bluetooth Classic transport; expected compatible, awaiting hardware tests. Manufacturer-rated 8/25/50 W; use suitable low power and duty cycle. |
| Radioddity DB50-B / DB50-B Mini (mobile) | VR-N7600 platform; expected compatible, awaiting separate hardware tests. Manufacturer-rated 8/25/50 W. |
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
- Demo Mode: local audio and the same hunt controller, with isolated saved settings, simulated DTMF commands and no Bluetooth radio transmission commands. Analog audio is listed as planned, not yet supported.
- Experimental Bluetooth diagnostics and receive-only DTMF keypad-tone test; standard keys and speech-rejection bench tested on UV-PRO
- Automatic phone receive-monitor mute during hunts and DTMF testing, without changing Android volume or interrupting received PCM decoding
- Collapsible settings: station ID and sound, timers, message, voice, DTMF remote control, and hunt setup. Tap section headings or Collapse all / Expand all; collapsed cards show summaries. Layout choices are saved automatically and remembered separately for demo and radio operation. Radio setup confirmation and remote-start controls are outside the collapsible groups at the bottom of the scrolling settings, with Save/Test/Start fixed below; radio authorization is never remembered. Experimental tools are available separately via the flask icon in the app bar when idle.

## Build

Install Flutter and the Android SDK/toolchain. The existing development setup uses Flutter 3.47.9, JDK 17 and the Android SDK/NDK specified by the project. Check your installation with flutter doctor.

From the repository root:

    flutter pub get
    flutter build apk --debug

On the existing Windows development machine, run build-foxbeacon.cmd to build an APK with its version in the filename. The script currently expects Flutter at C:\src\flutter-3.47.9\bin\flutter.bat; adjust that path for another installation. The versioned output is `FoxBeacon-<version>+<build>.apk` under `build/app/outputs/flutter-apk/`. This remains a debug-mode development build; only the filename is simplified.

The internal Dart package name remains htcommander for source compatibility. Local package dependencies are in third_party/ and sherpa_stubs/.

The approved mascot launcher artwork is preserved in `tools/branding/fox_beacon_icon_source.png`. On Windows, `tools/update_fox_icons.ps1` regenerates the launcher and app icons from that source, including the adaptive Android icon.

## License and responsible use

Transmit only under the control of an appropriately licensed or legally authorized amateur radio operator. In the United States, comply with FCC Part 97; elsewhere follow the applicable licensing requirements and regulations. The operator is responsible for lawful frequency selection, power, station identification, interference avoidance and transmitter control. Fox Beacon does not verify licenses or ensure regulatory compliance. Demo Mode can be explored without a license when no RF transmission takes place. Disconnect external radio audio and VOX equipment before demo playback.

## Bench testing

Use a suitable dummy load and independently monitor the radio during development. Confirm frequency, power and radio transmit timeout before enabling a hunt. If appropriate for the hunt, disable automatic APRS position reports. Test that STOP and Bluetooth disconnect end RF transmission. See FOX_BEACON_BETA_CHECKLIST.md for acceptance checks. Unattended operation and universal radio support are not yet verified.

## Credits and licensing

<p align="center">
  <img src="assets/images/fox_beacon_big_ht_still.png" alt="Fox Beacon mascot sneaking along with an oversized handheld radio" width="200" />
</p>

Fox Beacon development: John Bowerman, W0CES.

Based on [HTCommander](https://github.com/Ylianst/HTCommander), by Ylian Saint-Hilaire and contributors. The local upstream reference checkout is c225443e745a32ba865fd189820ff8967493219b. The original Apache-2.0 license is retained in LICENSE; third-party components retain their own license notices. See also NOTICE.md.

## DTMF remote control (experimental)

Disabled by default. Enter a 4–8 digit access code, confirm radio setup and either start a normal hunt or select Arm and wait for remote start. The app decodes radio RX audio during standby, initial delay and remote pause, not during transmit or a one-cycle test.

- `*code*1#` — start/resume (the first remote start honors initial delay)
- `*code*2#` — pause; keep listening
- `*code*0#` — end and disarm; local rearming required

Hold PTT until the command is complete, then release. Send each digit within five seconds of the last. The app waits for received audio to clear before keying. A configured shutdown limit continues during remote wait and pauses. Local STOP, loss of radio readiness and scheduled shutdown disarm remote control. The code is a local setting and is sent as audible tones, not secure authentication. Do not rely on it to protect against replay. Command acknowledgment is shown on-screen and can optionally be spoken over RF.

The operator reported successful DTMF control from two radios and verified the automatic monitor mute in 0.8.1. Bench test command execution and shutdown before use at a hunt.

**Voice command acknowledgments (0.8.2):** Optional, enabled by default when DTMF is enabled. The selected voice speaks the station callsign and command result over RF. Replies are pre-generated while the hunt prepares, work with CW-only beacon ID, and wait for the channel to clear. The reply can precede the configured beacon start delay; replies do not count as completed beacon cycles. A response is skipped if it cannot begin within 15 seconds or fit before shutdown. A remote shutdown immediately prevents further beacon cycles and allows only its final reply; local STOP, scheduled shutdown and radio loss cancel all pending replies. The operator reported successful voice acknowledgment testing on the UV-PRO.
