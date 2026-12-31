# Fox Beacon Privacy Policy

Effective date: December 31, 2026

Fox Beacon (`org.foxbeacon.app`) is an amateur radio transmitter hunt controller developed by John Bowerman (W0CES). This policy describes the public Android release, version 1.0.2 and later. Earlier versions may declare additional permissions and use the system default speech voice. For privacy questions or requests, contact **foxbeacon@mackayz.com**.

## Information handled by the app

Fox Beacon does not require an account or a sign-in. The public release does not contain advertising, an app-operated analytics service, or a Fox Beacon server that receives your hunt information.

The app stores settings on your device, such as your station callsign, optional announcement, timers, sound and voice preferences, DTMF remote-control settings, and radio connection information. These settings allow the app to restore your configuration. They are stored in Android's app-private storage, which is isolated from other ordinary apps by the operating system. Android may include app data in its device backup or transfer mechanisms, depending on your device and backup settings. The DTMF control code should not be used as a password for other services.

Fox Beacon lists already-paired Bluetooth radios and uses nearby-device permissions where required. The public app does not request location, microphone or Internet permissions. It does not track or publish your GPS position. Notifications and a foreground service support screen-off hunts.

## Radio audio and speech

When you choose to transmit, Fox Beacon sends the configured beacon sounds, station ID, and optional announcement to the radio you select. Radio transmissions are not private: other stations within reception range may hear or decode them. Avoid including private information in an announcement. If enabled, DTMF remote control processes incoming radio audio to recognize commands. The DTMF code is an operating control, not a secure authentication mechanism. Fox Beacon does not upload received radio audio to a developer-operated server.

Voice announcements use your Android text-to-speech engine. Fox Beacon accepts only installed voices that the engine reports as not requiring a network connection, including when the default voice is selected. If no suitable voice is installed, download one using Android settings or use CW identification. Android manages the speech engine separately; its own behavior and privacy policy are outside Fox Beacon's control.

## Support, retention and deletion

If you voluntarily email support or submit a report on GitHub, we receive the information you choose to send. GitHub issues may be public. Support information is used to respond to your inquiry or address reported problems and retained as reasonably necessary for those purposes. Do not post a DTMF PIN or other private information in a public bug report.

You can remove locally stored app settings by clearing Fox Beacon's app storage in Android settings or uninstalling the app. Check Android backup settings separately if you want to remove backed-up data. For requests about information you have sent directly to Fox Beacon support, email foxbeacon@mackayz.com.

## Intended audience

Fox Beacon is intended for adults aged 18 and older and is not directed to children. Radio use requires appropriate authorization and compliance with applicable amateur radio rules. Demo Mode can be used without a radio.

## Changes and contact

A revised policy will be posted here if the app's privacy practices change. Contact John Bowerman (W0CES) at foxbeacon@mackayz.com with questions about this policy or the handling of your information.
