# First Playable Vertical Slice — Task Backlog

Scope is limited to one integrated, playable Android slice: one accepted rigged hero GLB, one authored city block with accessible rooftops, one functional enemy, a Fold 8 touch HUD that adapts to folded and unfolded layouts, and one verified Android APK artifact.

## 1. Rigged hero GLB
- [ ] Inspect existing character GLBs and their provenance/licences; identify the best candidate without replacing the playable character prematurely.
- [ ] Confirm the selected asset contains a usable humanoid skeleton and skinned mesh in Godot 4.8.
- [ ] Validate required bones, rest pose, skin weights and deformation at shoulders, elbows, wrists, hips and knees.
- [ ] Validate a minimal locomotion/combat pose set or clearly record the absence of compatible animations.
- [ ] Produce and integrate exactly one accepted hero `.glb`; retain source/licence records.
- [ ] Capture neutral, front/side/back and deformation review evidence; mark visual approval separately from technical import.

## 2. One city block with rooftops
- [ ] Select one compact existing block and define its ground-level footprint and rooftop traversal route.
- [ ] Replace or refine only the assets needed for coherent facades, street detail and readable architectural silhouettes.
- [ ] Add accessible rooftop surfaces, safe collision, rooftop access/landing areas and at least one recognisable landmark.
- [ ] Verify ground traversal, rooftop traversal, flight approach and collision in runtime.
- [ ] Capture ground-level and rooftop gameplay evidence; record remaining placeholders.

## 3. One functional enemy
- [ ] Select one existing enemy implementation and verify its scene/script dependencies.
- [ ] Implement or confirm detection, pursuit, one telegraphed attack, damage reception, hit reaction, defeat and cleanup.
- [ ] Connect the enemy to the hero's actual combat/hit-detection path.
- [ ] Verify a complete encounter in runtime, including player damage and enemy defeat; capture evidence.

## 4. Z Fold 8 touch HUD — folded and unfolded
- [ ] Audit existing touch controls and layout code; map required movement, camera, flight and combat inputs.
- [ ] Implement responsive folded and unfolded layouts using actual available viewport/aspect information.
- [ ] Prevent overlap, clipping, unreachable controls and accidental input conflicts in both layouts.
- [ ] Verify touch input reaches the real gameplay actions in both layouts.
- [ ] Capture both layouts and record device/runtime verification separately from editor simulation.

## 5. Verified Android APK artifact
- [ ] Confirm the Android ARM64 export uses package `com.originalstudio.superherogame` and the intended `Android ARM64` preset.
- [ ] Run project import/parse and relevant vertical-slice smoke tests on the exact source commit.
- [ ] Export an ARM64 APK and verify file existence, non-zero size, package ID and ABI.
- [ ] Record artifact URL/ID, source commit and SHA-256.
- [ ] Install and launch on the Samsung Galaxy Z Fold 8 when device access is available; otherwise label installation/device runtime unverified.
- [ ] Record folded/unfolded HUD checks and a short playable encounter on device before calling the slice device-verified.
