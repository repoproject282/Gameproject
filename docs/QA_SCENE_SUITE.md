# Gameplay QA Scene Suite

Each scene is an isolated, deterministic showcase that instantiates the production main game scene and adds a QA-only director. No test-only controls are enabled in normal gameplay.

| Scene | Coverage | Evidence assertion |
|---|---|---|
| `scenes/tests/walking.tscn` | Ground locomotion and directional change | Hero displacement |
| `scenes/tests/running.tscn` | Sustained forward run | Hero displacement |
| `scenes/tests/jumping.tscn` | Ground jump and airborne movement | Hero displacement |
| `scenes/tests/flying.tscn` | Take-off, climb, boost, brake and descent | Flight telemetry / displacement |
| `scenes/tests/combat_combos.tscn` | Four-hit light chain, heavy strike, dodge, parry and ability | Four combo inputs accepted |
| `scenes/tests/environment.tscn` | Meridian district traversal and landmark pulse scan | Hero displacement |
| `scenes/tests/skins.tscn` | Unlock progression, rarity palette swaps, Mythic aura and Transcendent halo/shards | Six owned skins and Transcendent equipped |

## Reproduce locally
Run Godot 4.7.2 with a scene path, for example:

```sh
godot --path . --editor --quit
godot --path . --scene res://scenes/tests/walking.tscn --write-movie walking.avi --fixed-fps 30 --resolution 1280x720 --quit-after 330
```

The CI workflow renders each scene at 1280×720/30 FPS, encodes an MP4, creates a filmstrip, and checks the director's `TEST_SCENE_RESULT` marker. CI uses software rendering; this is functional/render traversal evidence, not Snapdragon performance evidence.

The suite does not emulate a physical DualSense. Controller mappings are covered by the headless self-test; USB/Bluetooth and vibration still require an Android device.

| `scenes/tests/skins.tscn` | Opens Armour Vault, rotates 3D preview and cycles live Epic/Legendary/Mythic/Transcendent suit VFX | All six debug unlocks, preview model/effects and final Transcendent live effect; MP4 + filmstrip artifact |

- Skin showcase evidence is produced by the `skins` matrix job: `skins.mp4`, `filmstrip.png`, `render.log`, plus import log. The final clip includes the live hero and Armour Vault preview at the same time.
