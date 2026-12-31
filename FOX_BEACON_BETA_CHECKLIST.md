# Fox Beacon beta acceptance checklist

Baseline: 0.4.2 confirmed working by the owner on a BTECH UV-PRO. Preserve the installed working APK before trying subsequent builds. This checklist is for real-device validation rather than a claim that all scenarios have already been tested.

## Test environment
- Device / Android version:
- Radio / firmware:
- Test receiver or RF indicator:
- Radio power / transmit timeout:
- Starting phone / radio battery (%):
- App version:

Use appropriate power and a dummy load for bench work. Independently supervise the radio. If actual RF does not stop as expected, stop the test and use the radio's controls to unkey/power off. A software STOP is not a substitute for the radio's timeout.

## Basic checks
- [ ] Fresh install: blank callsign, generic announcement hint, no automatic TX.
- [ ] Bluetooth permission allowed/denied; paired UV-PRO discovered; connect/disconnect/reconnect.
- [ ] Save settings, close and relaunch: all values retained, but hunt is not armed.
- [ ] Try empty, decimal, negative, and out-of-range values for each timing field. Clear error, no TX, no invalid save.
- [ ] Preview all nine tone selections: no PTT; clear phone audio.
- [ ] One-cycle test for Voice, CW, and Voice + CW. Complete callsign audible at end; no clipped announcement. Too-long ID refuses to transmit.

## Timing and stop checks
- [ ] At 15 s TX / 15 s standby, observe 10 physical RF cycles; independently measure key-up, unkey and next key-up. Note actual durations and variation.
- [ ] Repeat at 30/30. Verify UI standby begins after radio unkeys, not audio-buffer completion.
- [ ] Delayed start, scheduled shutdown, and 0 = continuous. Check STOP during delayed start, RF TX and standby.
- [ ] With screen-off mode enabled, lock phone for at least 10 cycles; notification shows status. Tap notification STOP during transmission and standby. Confirm unkey and no further cycles.
- [ ] With screen-off mode disabled, lock the screen: no subsequent cycles.
- [ ] Bluetooth loss / radio power-off, remove app from recents, revoke notifications; no automatic restart. Reconnect manually after emergency disconnect.

## Supervised reliability and battery log
Run a supervised bench session of 30–60 minutes and record actual phone and radio battery indication at 0, 15, 30, 45 and 60 minutes. Compare screen-on and screen-off sessions under the same hardware and timing settings. Record temperature, any missed cycles, audio interruptions, stop behavior and battery settings. Do not leave the radio unattended during this beta test.

| Minutes | Phone battery | Radio battery | Completed cycles | Notes |
|---:|---:|---:|---:|---|
| 0 | | | | |
| 15 | | | | |
| 30 | | | | |
| 45 | | | | |
| 60 | | | | |

## Beta handoff
- [ ] Final approved launcher icon and mascot integrated; no upstream HTCommander launcher branding visible.
- [ ] About page clearly identifies Fox Beacon version, usage and the HTCommander Apache-2.0 transport attribution.
- [ ] Exact APK builds successfully and opens on at least two Android phone models; test reports recorded.
- [ ] Review unused permissions/dependencies and license notices before public release. Confirm privacy disclosures and Google Play requirements separately at release-candidate stage.
- [ ] No crashes, unintended RF cycles, or incomplete station ID in acceptance tests.

The app remains an experimental Bluetooth-controller implementation. Android may end a process, and the background service is bound to the existing Flutter engine; do not claim guaranteed unattended operation or universal radio compatibility.

## DTMF remote control (0.8.0 experimental)

- [ ] With DTMF disabled, normal TX/standby remains unchanged.
- [ ] Enter a new code and save; verify invalid or empty code cannot arm remote control.
- [ ] Confirm radio setup and select Arm and wait for remote start. No RF until valid start.
- [ ] Wrong code, normal speech, partial command, and expired sequence: no RF start.
- [ ] Correct start sequence: begins only after PTT release and configured start delay.
- [ ] During standby, pause; verify no RF for multiple normal cycles. Resume with start command.
- [ ] During paused or waiting state, local STOP and remote shutdown both disarm; further DTMF start has no effect.
- [ ] During remote pause/wait, configured shutdown still expires; no restart.
- [ ] During a long receive burst or partially entered DTMF frame, no scheduled RF starts.
- [ ] Disconnect radio while listening; reconnect does not rearm. Repeat with notifications/service disabled during a screen-off hunt.

## Receive-monitor mute (0.8.1)

- [ ] Leave Android media volume audible; verify no received audio plays on the phone during a hunt, remote wait/pause, or receive diagnostic.
- [ ] Use two control radios to start, pause, resume, and disarm; confirm DTMF decoding and transmitted tones/voice remain correct.
- [ ] Stop or disconnect; verify the previous monitor behavior is restored and Android volume is unchanged. Confirm voice/siren previews still work.

## Voice command acknowledgments (0.8.2)

- [ ] Enable DTMF, leave voice acknowledgments enabled, save and arm. Verify all three messages include the configured callsign and chosen voice.
- [ ] Keep the sending radio keyed after a valid frame: no reply until released and clear; if held for 15 seconds the reply is skipped.
- [ ] Start with a delay, pause and resume: verify replies do not count as beacon cycles, the configured first beacon delay is preserved, and pause returns to DTMF listening.
- [ ] Shutdown: no further beacon cycles or accepted start commands, even while waiting to send the final reply; disarm after unkey or skip.
- [ ] Disable acknowledgments and confirm legacy silent DTMF operation. Verify CW-only beacon ID can still use voice replies when enabled.
- [ ] Wrong code, local STOP, disconnect, timer expiry: no new reply. Cancel a reply in progress using STOP.
- [ ] Repeat with the screen off; confirm voice/siren level and monitor mute remain unchanged.

## Grouped settings and experimental tools (0.8.3)

- [ ] Verify all saved settings survive an APK update, categories are easy to scroll, and Save/Test/Start remain visible on small phones.
- [ ] Verify CW-only, voice-only and both ID modes show the correct message and voice options; voice controls remain available for CW-only when DTMF voice acknowledgment is enabled.
- [ ] Confirm radio setup, arm remote start below the confirmation, send commands and check normal timing and shutdown behavior.
- [ ] Flask icon opens the experimental tools page while idle; opening it from settings clears the radio setup confirmation. It must not open during preparation, a hunt, preview, or TX.
- [ ] When disconnected, BLE/accessory tests are available and DTMF receive test is disabled. Once a compatible radio with ready audio is connected, DTMF test is available and Bluetooth discovery tests require disconnecting first.

## Demo Mode (0.8.4)

- [ ] Enter with Bluetooth off and no radio paired; no connection or notification permission required.
- [ ] Try CW and voice IDs, previews, one complete test, timed cycles and STOP during playback.
- [ ] Try remote wait, incorrect code, valid resume/pause/shutdown, and optional spoken acknowledgments.
- [ ] Verify no radio commands, no underlying radio connection, and distinct demo and live saved settings.
- [ ] Verify backgrounding/screen lock stops demo playback, and exit/re-entry works.
- [ ] Regression test real UV-PRO connection and hunt with DTMF and screen-off operation.

## License and responsible use (0.8.5)

- [ ] Fresh install or first upgrade to this version: no radio or demo screen before notice acknowledgment; the full notice scrolls on a small phone.
- [ ] After acknowledging, restart the app: no repeat notice; full text remains in About.
- [ ] Demo Mode remains usable without radio authorization; real radio Test, Start and remote arm require the updated unchecked-by-default radio confirmation.

## Refreshed branding (0.8.6)

- [ ] Home screen and app drawer use the approved fox holding the enlarged HT, including circular or squircle launcher masks.
- [ ] App title bar and About icon match the launcher; the startup screen shows "The fox is on the air." and the existing W0CES credit.
- [ ] The static startup mascot and animated hunt mascot are unchanged. Hunt notification remains recognizable as a monochrome fox silhouette.

## Collapsible settings (0.8.7)

- [ ] Tap individual headings; controls disappear, summaries appear, and entered values survive collapse and expansion.
- [ ] Collapse all / Expand all affects the visible sections. CW-only and voice-enabled conditional groups remain correct.
- [ ] Layout survives a completed hunt, reconnect and relaunch, and is independent in Demo Mode.
- [ ] Invalid timer input or DTMF code opens the proper section and shows an error; invalid callsign does so when attempting a hunt.
- [ ] Collapsing a preview section stops local preview playback. Save/Test/Start remain visible, and radio authorization is still required.

## Radio confirmation and saved layout (0.8.8)

- [ ] Collapse all groups; the separate radio confirmation remains accessible above the launch buttons on a normal portrait phone. Test, Start and remote arm are disabled until checked.
- [ ] Enable DTMF and collapse Hunt setup; remote arm remains accessible outside the section.
- [ ] Reopen the app or reconnect without pressing Save after changing the collapsed layout; verify the exact mix of sections is restored, independently of Demo Mode.
- [ ] Verify confirmation is unchecked after stopping or reconnecting; never restored from saved settings. Check that small screens / keyboard-open layouts remain scrollable.

## Startup branding (0.8.9)

- [ ] Verify FOX BEACON, the tagline, Amateur Radio Transmitter Hunt Controller, the static mascot and By W0CES display clearly on the startup screen.

## Compact radio confirmation (0.8.10)

- [ ] Confirm the pinned confirmation card takes less space while remaining easy to tap; the full row toggles the checkbox and the frequency, power, ID and authorization reminder remains readable.
- [ ] Check unchecked-by-default behavior and disabled Test/Start/remote arm until confirmed.

## Scrollable radio confirmation (0.8.11)

- [ ] On all screen sizes, scroll to the bottom to reach the separate compact confirmation and remote-start button when enabled; neither stays pinned while scrolling. Save/Test/Start stay fixed.
- [ ] Collapse all groups and verify confirmation remains independently accessible and not collapsed. Test, Start and remote arm still require authorization.


## VERO/VGC VR-N76, VR-N7600 and Radioddity DB50-B compatibility

- [ ] Android pairing, vendor audio service discovery and normal radio connection.
- [ ] Supervised dummy-load Test: key-up, tone and voice/CW ID heard on a separate receiver, complete unkey.
- [ ] STOP during TX, disconnect and no unexpected restart.
- [ ] RX PCM, DTMF control and voice acknowledgments; repeat timing, screen-off and saved-settings checks.
- [ ] For the VR-N7600 and DB50-B, check low-power settings, power supply, dummy-load rating and temperature during supervised repeated transmissions.
- [ ] Record the exact radio model, firmware and phone/Android version; validate each model separately.

## Public 1.0.0 release acceptance (build 40)

- [ ] Verify exact APK release signer (not Android Debug), application ID and version; preserve private signing key.
- [ ] Install exact signed APK on Android. Verify public startup/About lists only UV-PRO and VR-N76 as supported; other models are future support only.
- [ ] Confirm supported paired models appear, unsupported model names do not, and no developer flask icon or experimental screen is available in public navigation.
- [ ] Verify separate in-house debug build still has diagnostics and broader compatible picker; do not publish that APK.
- [ ] On both UV-PRO and VR-N76, repeat RF tones, voice/CW ID, TX/standby timing, STOP, disconnect and screen-off operation using independent monitoring. Prior tests passed per owner; this is a fresh regression test.
- [ ] Verify Demo Mode and DTMF remote control. Check saved settings, local confirmation and no unintended RF.
- [ ] Review release notes and permissions; publish only after owner signs off.
