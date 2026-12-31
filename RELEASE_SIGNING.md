# Signing the first Fox Beacon public release

Use a dedicated, owner-controlled release signing key. Do not publish a debug-signed APK. Keep the application ID org.foxbeacon.app stable.

## One-time setup on Windows

1. In Command Prompt, create a key outside the Git repository (substitute your installed JDK path if needed):

   ```bat
   "C:\Program Files\Eclipse Adoptium\jdk-17.0.21.10002-hotspot\bin\keytool.exe" -genkeypair -v -keystore "%USERPROFILE%\FoxBeacon-release.jks" -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias foxbeacon
   ```

   Enter your own strong passwords when prompted; do not post them in chat or on GitHub. Keep the key, alias and passwords securely backed up. Do not recreate or overwrite an existing release key.

2. From the project root, open `notepad android\key.properties`. Create the file containing these four properties, replacing the passwords and username with your actual values (forward slashes are intentional):

   ```properties
   storePassword=YOUR_STORE_PASSWORD
   keyPassword=YOUR_KEY_PASSWORD
   keyAlias=foxbeacon
   storeFile=C:/Users/YOUR_WINDOWS_USERNAME/FoxBeacon-release.jks
   ```

   Java properties require escaping literal backslashes in passwords. Keep this file private; it is ignored by Git. Confirm the file is named key.properties, not key.properties.txt.

3. Run `build-foxbeacon-release.cmd`. Expected version 1.0.0 filename: `build/app/outputs/flutter-apk/FoxBeacon-1.0.0+40.apk`. Gradle is configured to require the release signing configuration and no longer falls back to the debug key.
4. Verify signing with Android SDK build-tools apksigner, for example:

   ```bat
   "%LOCALAPPDATA%\Android\Sdk\build-tools\36.0.0\apksigner.bat" verify --verbose --print-certs "build\app\outputs\flutter-apk\FoxBeacon-1.0.0+40.apk"
   ```

   Confirm verification succeeds and the signer is the intended Fox Beacon key, not Android Debug. Save the SHA-256 fingerprint privately for future comparison.
5. Install and test the **exact signed APK** on the UV-PRO and VR-N76 before publishing. Test Demo Mode too. The existing debug-installed app normally cannot be upgraded with the new key: record saved settings first, stop all hunts, uninstall the debug app, and install the release APK. Uninstallation removes saved settings.
6. Publish only the verified APK and release notes after confirming the final checklist. Never upload the keystore or key.properties.

For future Google Play distribution, plan Play App Signing and key continuity before uploading an AAB. See https://docs.flutter.dev/deployment/android and https://developer.android.com/google/play/app-updates.

## In-house builds

`build-foxbeacon.cmd` continues to build a debug-signed APK explicitly labeled `FoxBeacon-inhouse-<version>+<build>.apk`, with developer diagnostics enabled. Do not distribute these as a public release. Use a separate test device if possible because the public and debug signing keys differ. Public builds use `FOX_DEVELOPER_TOOLS=false` (also the default).
