# Build and Playtest Checklist

## Desktop smoke test
- Open the repository root in Godot 4.7.2 Stable.
- Wait for import to finish and confirm the editor shows no parse errors.
- Run the main scene.
- Confirm the hero is visible, the camera is behind the hero, and the ground/buildings render.
- Confirm WASD movement follows the camera's forward direction.
- Press F to toggle flight; Space and Shift control vertical movement while airborne.
- Press Ctrl to boost, J to punch, and K to use the radial power.
- Confirm the training target reacts to hits and respawns after health is depleted.
- Tap SCREENSHOT and confirm a PNG is saved in `user://captures/`.

## Android touch test
- Open the same project in the Android Godot editor or export a debug APK after configuring official export templates and Android build tools.
- Check all touch buttons at the device's native aspect ratio and safe areas.
- Confirm buttons release actions when the finger lifts or focus changes.
- Test flight toggle, vertical movement, boost, punch, power and screenshot with touch only.
- Retrieve the screenshot from the app's `user://captures/` folder and inspect it.

## Evidence requirements
- Attach the exact commit SHA to every test result.
- Keep CI import/runtime logs and recovery archive artifacts.
- Capture a gameplay screenshot from a real running build; do not use editor mockups as gameplay evidence.
- Record device model, OS, renderer, resolution, frame-time percentiles, memory and thermals for performance tests.
- Do not mark a test complete until the evidence is inspected.
