# Backlog

## Mandatory all-topic upgrade queue — 2026-12-02
Treat these as one coordinated upgrade cycle rather than isolated low-impact tasks:
- Flight/camera: keep the capture route inside the district without weakening distance, altitude or district-boundary gates; improve skyline-engaged traversal.
- Combat/enemies: hard-gate projected opponent readability; improve hit reactions, impact, combo transitions and enemy response.
- Characters/visuals: improve original hero/enemy silhouettes, rigging, animation, materials and LOD; do not promote the unrigged GLB.
- World/travel: upgrade the blockout city with authored modular detail and landmarks within mobile budgets; retain two-region LRU correctness.
- Campaign/bosses: develop a complete authored mission arc, boss phase variety, telegraphs, readable silhouettes and aftermath/save persistence.
- UI/cosmetics: improve touch layout, accessibility, Armour Vault, progression feedback and controller focus across Fold/tablet aspect ratios.
- Android/performance: capture sustained Fold 8 traversal/combat frame pacing, memory, thermals and battery; retain GL Compatibility until comparative evidence.
- Save/controller: test slot/backup/corruption/interruption recovery and real USB/Bluetooth DualSense feedback; don't claim adaptive triggers without native support.
- Build/recovery/QA: run eight independent capture suites in parallel with fail-fast disabled; retain exact-SHA artifacts and distinguish proxy checks from visual/device sign-off.

Noncritical presentation errors may be deferred only after each topic produces evidence. Parser/import/runtime/data-integrity/export failures remain stop-ship.


## Android APK — export verified; device test pending
- Android ARM64 preset and independent workflow are committed.
- Run 46191178499: SDK, Java 17, Godot 4.7.2 templates and project import passed; export failed because ETC2/ASTC import was disabled.
- Fixed project.godot: rendering/textures/vram_compression/import_etc2_astc=true.
- Exact-HEAD run 46191810455 passed and published a 28,054,614-byte ARM64 debug APK artifact. Physical device install/touch verification remains pending.
- Do not call APK verified until artifact exists and is inspected.

## Visual baseline
- SHA 245c7245a7d157561918053b1fb4bb2999095efa, CI 46190432233: self-test 13/13; Clip A 10.969m; toon shader and outline visible.
- Placeholder capsule is not final character art. Software CI is not Adreno performance evidence.

## Next gameplay
- Original 21-part comic-book 3D hero blockout verified: 14/14 checks, Clip A 11.029m, Android ARM64 APK exported and signature-checked.
- Procedural running and forward-flight pose animation added; exact-HEAD verification pending.
- Next: Clip B flight with explicit flight-state, altitude and horizontal travel assertions.
- Physical Android verification remains pending.


## Flight controls — first responsive pass
- Flight now has its own horizontal/vertical acceleration, velocity caps, boost scaling and air-braking when directional input is released.
- Added CI checks for altitude gain, horizontal travel, boost acceleration and air braking.
- Next: add a deterministic Clip B capture and test descend, directional steering, braking/landing and obstacle collision.


## Flight controls — descent and landing QA
- Added automated checks that descend input reduces altitude and disabling flight allows a gravity-driven return to floor contact.
- Flight movement, altitude gain, horizontal travel, boost acceleration, air braking, descent and landing now have headless QA coverage.
- Dedicated rendered Clip B and collision/obstacle handling remain pending.


## Flight controls — verified
- Responsive flight controller supports horizontal and vertical acceleration, boost-scaled speed limits and air braking on input release.
- Exact-HEAD CI run 46193860498 passed 22/22 self-test checks, including ascent (+2.001m), horizontal travel (3.100m), boost (12.000m/s), air braking (12.000 to 8.000m/s), descent (0.660m) and gravity landing.
- Exact-HEAD Android ARM64 export run 46193860488 passed; APK artifact OriginalSuperheroGame-dev-11-arm64-df14b1ee583d15f5ba2dca261aadc74bf8df33db, package com.originalstudio.superherogame, ZIP integrity and v2/v3 signatures verified.
- APK SHA-256: c3bb1d6491548c0aaf84e6084e96995a097bd731a3d78c11b7458d995de13a40.
- Dedicated rendered Clip B and obstacle-collision handling remain pending.


## Phase 2 — freeflow combat foundation
- Added four-stage escalating light-combo chaining, a high-impact heavy strike, directional dodge invulnerability, timed parry/counter stagger, airborne slam landing damage, three selectable abilities and a full-rage finisher.
- Training target now telegraphs close-range attacks, damages the hero when an attack connects, and can be interrupted by a successful parry.
- Android touch HUD and keyboard input map expose the new combat actions.
- Exact-HEAD CI and Android export evidence is required before calling this phase verified.


## DualSense/gamepad integration — software implementation pending verification
- InputMap binds standardized left/right sticks, face buttons, L1/R1, L3/R3, D-pad and analogue L2/R2 actions.
- L2 aim/precision-aim/brake thresholds; R2 boost and hold/release charged heavy attack.
- ControllerFeedback autoload uses Godot rumble API; preserves keyboard/touch.
- CI mapping tests do not validate physical DualSense hardware. USB/Bluetooth input, vibration and Android behaviour still need phone testing. Adaptive-trigger resistance is not exposed by Godot's standard API.

## Multi-scene gameplay test suite
- Added six QA-only scene wrappers for walking, running, jumping, flight, combat combos and environment traversal.
- Each scenario has a deterministic director and a visible rendered MP4/filmstrip artifact from CI.
- New jump action is available on keyboard and touch; Space no longer conflicts with flight ascend (E).
- Verify all scene assertions and inspect all six clips from the exact same HEAD before marking complete.


## Hero skins — new cosmetic progression feature
- Six rarity tiers/skin definitions, including multiple mid-tier and Mythic/Transcendent options.
- Persistent ownership/equipped selection and progression counters; unlocks from missions, combat actions and flight distance.
- Material swaps for hero visual parts; animated 3D rings/particles/shards for higher rarities.
- Touchscreen wardrobe UI and QA checks added. Verify JSON reload and all exact-HEAD workflows before marking complete.


## Further skin-system polish (future work)
- Create genuinely distinct suit silhouettes/mesh attachments for each collection set; current collection primarily varies palette, emissive effects and 3D signature VFX.
- Add dedicated animation sets, skin-specific flight trails and combat impact VFX, then extend the skin showcase scene to capture those in motion.


## Visual production scale-up
- Replace procedural blockout city shells and the capsule hero with original detailed modular building kits, rigged high-quality characters and authored animation sets.
- Add physically based material sets and comic post-process/ink treatment; preserve mobile scalability with LODs, occlusion, texture streaming and dynamic resolution.
- Profile Snapdragon 8 Elite Gen 5 on-device at multiple quality presets before setting target frame rate and thermal budgets.
