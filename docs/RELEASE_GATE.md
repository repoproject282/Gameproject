# First Playable Android Release Gate

This project is a prototype foundation. It is ready for early feature development, but it is not yet a verified Android playable build.

## Gates before calling the first playable build ready

- [ ] Godot project opens in the Android editor or exports from a configured Android toolchain.
- [ ] A debug APK installs and launches on the target device.
- [ ] The hero, camera and environment render correctly.
- [ ] Touch movement works in portrait and landscape.
- [ ] Flight toggle, vertical movement, boost, melee and power all work by touch.
- [ ] Collision, falling, landing and respawn behavior are checked.
- [ ] SCREENSHOT saves a real gameplay PNG under user://captures/.
- [ ] At least one real gameplay screenshot is retrieved and reviewed.
- [ ] A short device gameplay recording is inspected.
- [ ] Device model, Android version, renderer and resolution are recorded.
- [ ] Sustained frame pacing, memory and thermal behavior are measured before performance claims.
- [ ] The exact tested commit has passing CI and a verified recovery archive.

## Current evidence

- Godot 4.7.2 headless import and 180-frame runtime passed on source SHA c81f0b52ad88066b5bc7810a4338c5b907239b91.
- A recovery archive for that SHA was downloaded, checksum-verified and test-extracted.
- No Android APK, on-device visual test, screenshot or device performance result has yet been verified.

Do not mark this gate complete based on desktop CI alone.
