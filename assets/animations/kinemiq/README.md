# KinemIQ CC0 Combat Animations

## Curated pack layout
Extract the user-provided `Invincible_Combat_Animation_Starter.zip` into this folder, preserving its layout:
```
source_pack/
  KinemIQ_Mannequin.glb
  GLB/
    Punch_jab_left_2.glb
    Punch_cross_right_2.glb
    Punch_hook_right_2.glb
    Hit_to_the_head.glb
    Hit_to_the_chest.glb
    Hit_knockback.glb
    Dodge_roll.glb
    Jump_take_off.glb
    Jump_in_the_air.glb
    Jump_landing.glb
    Run_jog_forwards.glb
    Run_sprint.glb
```
Do not rename files until the import probe has confirmed resources and animation names.

## Import probe
Run:
`godot --headless --path . --script res://qa/kinemiq_import_probe.gd`
The probe instantiates imported scenes and prints skeleton/AnimationPlayer details and a sample of track paths. It verifies scene loadability only; it does NOT retarget or merge tracks. Inspect track paths and bone naming before integration.

## Sequencer
The modular combo driver is `scripts/combat_animation_combo.gd`. Assign its AnimationPlayer path and use clip names confirmed by the probe. Combo timings are a generic placeholder; tune after reviewing actual animation playback.

## Runtime caveat
The project pack binaries are user-uploaded and not committed. No import probe or game render has run in this workspace. Once assets are available in the project, inspect the mannequin playback first; only then retarget to a production character.
