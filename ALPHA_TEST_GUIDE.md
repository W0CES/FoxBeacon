# Fox Beacon — alpha tester guide

**Version 0.8.3 (build 29)** · Project creator: John Bowerman (W0CES)

Thank you for helping test Fox Beacon, an Android controller for amateur-radio transmitter hunts. The BTECH UV-PRO is the current tested radio. Other radios are not yet supported for automatic beacon transmission; their development tools are on a separate Experimental tools page.

## Getting started

1. Install the versioned `FoxBeacon-0.8.3+29-debug.apk` supplied by the project creator. This is an alpha development APK, not a Play Store release.
2. Pair the radio in Android Bluetooth settings, then open Fox Beacon and select **Find paired radios**.
3. Enter your station callsign, choose a sound and ID mode, and set the TX and standby timers. Optionally configure the message and voice. Save preserves settings on that phone.
4. On the radio, select the test frequency, TX power and a suitable transmit timeout. Use a dummy load for bench testing and independently monitor the transmitter. Consider disabling automatic APRS position reports for a hunt.
5. Confirm radio setup, then use **Test** for one cycle or **Start** for a hunt. STOP must end the hunt. If you enable DTMF, the **Arm and wait for remote start** button is below the radio setup confirmation.

## What to test

- Pair/connect/reconnect, transmitter keying and audible tones.
- Voice ID, CW ID, both, message, volume and previews without TX.
- TX/standby timing, start delay, shutdown timer, and sensible errors for invalid timer input.
- Saved settings after quitting and reopening, and the new grouped settings page on your phone.
- DTMF remote commands during receive/standby, including a wrong code and ordinary speech. Use a second radio: `*code*1#` start/resume, `*code*2#` pause, `*code*0#` shutdown. Replace `code` with your own setting and release PTT after the command. Voice acknowledgments are optional.
- Local STOP, remote shutdown, loss of radio connection and screen-off operation. Check that no further transmissions occur after a stop or disconnect. Test screen-off runs while supervised before considering field use.
- Optional troubleshooting: the flask icon in the app bar opens Experimental tools when idle. Connect the supported radio for receive-only DTMF diagnostics; disconnect before Bluetooth discovery experiments.

## Send feedback

Report only the details you are comfortable sharing. Never include your DTMF access code, private device identifiers or sensitive locations in screenshots or logs.

```text
Fox Beacon version/build (shown in About):
Phone model:
Android version:
Radio model and firmware:
What I was testing:
Steps to reproduce:
Expected behavior:
Actual behavior:
Does it happen every time?
Was the screen on or off?
Did STOP and radio disconnect behave correctly?
Other feedback / suggestions:
```

Send the report to the project creator or open an issue in the Fox Beacon GitHub repository: https://github.com/W0CES/FoxBeacon

If you observe unintended RF transmission or loss of control, stop testing, turn off the radio if needed, and report the incident. Alpha operation is not a guarantee of unattended reliability.
