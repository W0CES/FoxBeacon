# Fox Beacon 1.0.2 (build 42)

Privacy and offline-operation update for the public Android release.

- No Internet, precise or approximate location, microphone, or Bluetooth advertising permission in the release manifest.
- Removes the unused Firebase messaging and core SDK dependencies.
- Installed offline Android text-to-speech voices only; the default resolves to an installed offline voice in the system default language. If none is available, select an offline voice or use CW.
- The in-house debug build keeps its diagnostic permissions.
- Updated bundled and published privacy policy. Bluetooth radio operation and hunt settings are otherwise unchanged.

Validation: both release artifacts were built and signatures verified against the previous APK. The packaged permissions were checked; the operator confirmed offline UV-PRO operation, voice/CW ID, DTMF acknowledgments, screen-off operation and STOP/disconnect. VGC/VERO VR-N76 was tested on the original release; repeat hardware testing on 1.0.2 when available.
