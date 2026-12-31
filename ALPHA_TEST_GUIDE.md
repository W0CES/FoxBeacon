# Fox Beacon — alpha tester guide

**Version 0.8.13 (build 39)** · Project creator: John Bowerman (W0CES)

Thank you for helping test Fox Beacon, an Android controller for amateur-radio transmitter hunts. The BTECH UV-PRO is the current tested radio. The VERO/VGC VR-N76, VR-N7600 and Radioddity DB50-B use the existing HTCommander Bluetooth transport and are candidates for normal beacon operation, pending hardware verification. Other radio transports remain experimental; their development tools are on a separate Experimental tools page.

## Getting started

1. Install the verified release-signed `FoxBeacon-1.0.0+40.apk` supplied by the project creator. If replacing a debug-signed build, save your settings manually before uninstalling it.
2. Read and acknowledge the license and responsible-use notice when opening Fox Beacon for the first time. No license is required for Demo Mode with no RF transmission. For Bluetooth operation, pair the radio in Android Bluetooth settings and select **Find paired radios**.
3. Enter your station callsign, choose a sound and ID mode, and set the TX and standby timers. Optionally configure the message and voice. Save preserves settings on that phone.
4. On the radio, select the test frequency, TX power and a suitable transmit timeout. Use a dummy load for bench testing and independently monitor the transmitter. Consider disabling automatic APRS position reports for a hunt.
5. Confirm radio setup and operating authorization in the separate, non-collapsible box at the bottom of the scrolling settings, then use **Test** for one cycle or **Start** for a hunt. STOP must end the hunt. If you enable DTMF, the **Arm and wait for remote start** button is below the radio setup confirmation.

## What to test

### Without a radio (Demo Mode)

On the startup screen, choose **Demo Mode (no radio required)**. Disconnect radio audio cables, Bluetooth radio audio endpoints and external VOX equipment; Android may route local playback to an external device. Use ordinary phone audio at a comfortable volume.

- Demo Mode starts with the example callsign N0CALL and saves settings separately from the real radio configuration.
- Try siren and voice previews, CW, voice and combined IDs, timer validation, single-cycle **Test**, continuous **Start**, start delay, shutdown and STOP. The same beacon waveform plays locally; no radio commands are issued.
- Enable DTMF, choose an access code, optionally enable voice acknowledgments, and select **Simulate remote start**. Enter a complete command (e.g. `*1234*1#` if your demo code is 1234) in the simulated DTMF field and press Send. Try pause, resume, wrong code and shutdown; commands are unavailable during playback. This tests the command parser and hunt behavior, not RF reception or tone decoding.
- Keep the app in the foreground. Screen-off behavior, actual RF audio/PTT, disconnect behavior and DTMF reception require a real supported radio.
- Stop a running hunt before selecting **Exit demo**. Verify that returning to Bluetooth mode does not change your actual saved settings.

### With a UV-PRO or VR-N76

- Pair/connect/reconnect, transmitter keying and audible tones.
- Voice ID, CW ID, both, message, volume and previews without TX.
- TX/standby timing, start delay, shutdown timer, and sensible errors for invalid timer input.
- Saved settings after quitting and reopening. Collapse individual settings sections or use Collapse all / Expand all; verify entered values remain intact, layout choices are remembered automatically (even without pressing Save), and invalid timers, callsigns or DTMF access codes reopen their relevant section.
- DTMF remote commands during receive/standby, including a wrong code and ordinary speech. Use a second radio: `*code*1#` start/resume, `*code*2#` pause, `*code*0#` shutdown. Replace `code` with your own setting and release PTT after the command. Voice acknowledgments are optional.
- Local STOP, remote shutdown, loss of radio connection and screen-off operation. Check that no further transmissions occur after a stop or disconnect. Test screen-off runs while supervised before considering field use.

If your supported radio is not listed, restore its factory Bluetooth name and pair it again. A matching service or Radio ready status is not a substitute for testing actual RF operation. Report firmware version, phone model and results.

Other radio models and experimental diagnostics are reserved for in-house compatibility work.

## Send feedback

Report only the details you are comfortable sharing. Never include your DTMF access code, private device identifiers or sensitive locations in screenshots or logs.

```text
Fox Beacon version/build (shown in About):
Phone model:
Android version:
Interface (Demo Mode or Bluetooth):
Radio model and firmware (if applicable):
What I was testing:
Steps to reproduce:
Expected behavior:
Actual behavior:
Does it happen every time?
Was the screen on or off?
Did STOP and radio disconnect behave correctly?
Other feedback / suggestions:
```

Send the report to [foxbeacon@mackayz.com](mailto:foxbeacon@mackayz.com) for private support, or open a public issue in the [Fox Beacon GitHub repository](https://github.com/W0CES/FoxBeacon/issues).

If you observe unintended RF transmission or loss of control, stop testing, turn off the radio if needed, and report the incident. Operation is not a guarantee of unattended reliability.
