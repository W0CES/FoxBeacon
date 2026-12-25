# Fox Beacon 0.4.0 - screen-off preview

The 0.3.1 tested APK is preserved beside the project. Build with Flutter 3.47.9 as before. New: Android connectedDevice foreground service for screen-off operation, partial wake lock, ongoing hunt notification with STOP, one-second status updates, 15-second heartbeat watchdog, non-restarting service, cancellation on app removal or radio disconnect, five-second local-only tone preview. The app requests notifications before starting a screen-off hunt; users can disable that option to use foreground-only mode. The wake lock is released when the hunt ends. The radio transport remains the same as the tested application.

## Dummy-load test
1. Connect the UV-PRO and verify that Preview siren plays on the phone without PTT. Check every sound, especially Random.
2. Enable Continue with screen off and allow notifications. Arm and start the usual 30/30 hunt. Observe at least three complete cycles (with the phone locked) using a separate receiver. Check actual audio and station ID.
3. Stop from the notification during TX. Confirm immediate RF unkey and that several subsequent cycles do not start. Repeat during standby. Verify notification removal.
4. Repeat STOP from the app, delayed start, scheduled shutdown, Bluetooth loss, and swipe-away in recents. Reconnect manually after any emergency disconnect; no automatic restart. Check that denied notification permission blocks screen-off start.
5. Turn screen-off mode off and verify that the foreground-only mode stops on locking the screen.

Set independent radio transmit timeout and use low power and dummy load for tests. A software cancel or a closed Bluetooth socket cannot guarantee immediate RF unkey in every radio/OS failure. Do not treat this preview as proven unattended operation. The service is tied to the existing Flutter activity/engine, not a headless transmitter; OS termination stops the session. Manufacturer battery policies may affect timing. Android/Kotlin build and actual phone/RF tests remain pending. The branding board and mascot are still pending; temporary icon retained.
