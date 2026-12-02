# Current Project State

## Latest verified snapshot — 2026-12-02
- Repository/branch: `repoproject282/Gameproject` / `development`; start HEAD `c538ddd52df1cbbb59b937745407b93a363187f6`; `main` unchanged.
- Godot CI at that exact SHA: import/main-scene launch PASS; gameplay self-tests 154/154 PASS; memory audit PASS. Render capture failed the 88m district-radius cap (92.29m measured).
- Android ARM64 debug APK workflow on the same SHA: export and artifact upload PASS.
- Flight telemetry: flight/boost/dive/steering all observed; 79.83m net displacement, 186.64m route distance, 5.51rad heading change and 29.08m altitude gain; route left the approved district radius.
- Next capture pass contains eight independent tests: flight, combat, boss/campaign, world, character visuals, UI/cosmetics, save recovery and controller.
- User mandates coordinated all-topic upgrade cycles and largest meaningful improvements across all domains. Noncritical polish can be deferred; build/import/runtime/data integrity remain stop-ship.
- Fold 8 basic launch/run was user-confirmed 2026-12-01. Sustained FPS, frame-time percentiles, thermals, long-session memory and interrupted-save recovery remain UNVERIFIED.


## Repository checkpoint
- Repository: https://github.com/repoproject282/Gameproject
- Branch: development; main untouched.
- Current feature-pass base: 4563b3c5a62e359bf75abe9b061364099b48d47c.
- The preceding texture/flight pass passed exact-HEAD Godot CI, runtime/self-tests, rendered traversal and recovery archive (CI 46196388614); Android ARM64 APK export passed (workflow 46196388573), artifact OriginalSuperheroGame-dev-20-arm64-4563b3c5a62e359bf75abe9b061364099b48d47c, 28,090,619 bytes, SHA-256 digest 83f4926194e01de8e143030322e5c731b9221abb6175d0f8d8a05faf102800fb.
- This controller pass adds native Godot InputMap bindings and a haptics autoload. First CI run caught misplaced right-stick/trigger InputMap declarations; those are now correctly inside [input]. Follow-up render exposed strict GDScript type inference in aim target filtering; camera node paths and explicit Vector3/float types are now corrected, with target-cone and charged-heavy regression checks added. Controller InputMap and aim/charge checks now pass; the latest run also passed Android ARM64 export and Clip A render. One isolated parry reward test hit the rage-meter cap after charged-heavy testing, so the QA setup now resets rage before asserting parry reward. Final exact-HEAD CI/APK verification is pending.

## Gameplay QA scene suite
- Six deterministic isolated scenes added for walking, running, jumping, flying, combat combos and Meridian environment traversal. Each scene instantiates the production main scene and attaches a QA-only choreography director.
- Jump action added to keyboard and touchscreen; Space is jump and E is ascend.
- CI matrix renders 1280x720/30 FPS MP4 clips and filmstrips per scene after headless validation. Latest exact-HEAD run must pass before claiming suite complete.

## Playable systems
- Original procedural comic-book hero, toon shader, inverted-hull outlines and original 1024×1024 tileable asphalt, concrete and hero-fabric albedo/normal sources.
- Meridian district blockout with roads, buildings, five landmarks, map, pulse scan and repeatable incident/reward loop.
- Ground movement, momentum-based flight, boost, braking, lift, banking, collision response, combat, rage finisher, air slam and mobile touch HUD.
- DualSense/gamepad support: left-stick movement, right-stick camera, face-button combat, L1 parry, R1 air slam, L3 flight toggle, R3 rage finisher, D-pad vertical flight/ability cycle, L2 aim/brake and R2 boost/charged heavy.
- ControllerFeedback autoload sends supported vibration pulses for combat, damage, impacts and boost. It is a no-op if no controller is connected.

## Trigger and haptics notes
- L2 normal aim/brake uses the lower InputMap deadzone; precision aim has a 0.75 deadzone.
- R2 boost uses the normal action threshold; charged heavy requires a 0.72 deadzone and release to execute.
- Standard Godot gamepad APIs do not provide DualSense adaptive-trigger resistance. Analogue L2/R2 thresholds and ordinary rumble are implemented; physical vibration and USB/Bluetooth input remain to be tested on device.

## Current verification limits
- The preceding texture/flight pass has successful exact-HEAD CI and Android ARM64 export evidence.
- This new controller pass is not complete until its own exact-HEAD CI and APK export pass.
- CI cannot validate a physical DualSense or Snapdragon performance. Phone installation, trigger feel, haptics, FPS and thermals remain device checks.
- The district is still an early procedural blockout; the hero is not yet a rigged production GLB, and the mission loop is not a complete authored story arc.

## Hero skins and cosmetic progression — implementation added
- Added six original cosmetic sets across Starter, Rare, Epic, Legendary, Mythic and Transcendent rarities.
- Persistent profile at user://hero_skin_profile.json stores ownership, equipped skin and progression counters.
- Mission completion, combat actions and flight distance progress unlock criteria; locked skins cannot be equipped.
- Hero material palette changes across primary/secondary/visor/accent regions; Epic+ tiers add emissive 3D rings and particles, Mythic adds multiple orbital rings and aura particles, Transcendent adds a halo and floating armour shards.
- Touchscreen Hero Armour Vault lists rarity, unlock/equipped status and progression; selection applies the suit in-game.
- Exact-HEAD CI, save/load regression and Android export verification pending.

## Hero skins — verified implementation (2026-11-28)
- Six original cosmetic tiers: Starter, Rare, Epic, Legendary, Mythic and Transcendent.
- Mission/combat/flight progression is retained for release builds. Debug builds, including the Android ARM64 debug APK, automatically unlock all six skins free for testing and use the isolated `user://hero_skin_profile_debug.json`; normal release ownership remains in `user://hero_skin_profile.json`.
- Mobile Hero Armour Vault opens an animated 3D SubViewport preview with separate Preview and Equip actions. It uses an isolated World3D, front-facing camera, lighting, rarity palette, animated rings, particle aura and Transcendent shards/halo.
- Live gameplay suit swaps and signature effects are captured alongside the preview menu in `scenes/tests/skins.tscn`.
- Exact-HEAD Godot validation: 55/55 checks passed; skin showcase clip and filmstrip rendered and visually inspected; Android ARM64 debug APK export and verification passed.
- Current code commit: `8b5dec449f41bbf38e45729c088a1be24f2f5d86`.


## Face-button combat and facility mission vertical slice — implementation pass
- DualSense face buttons map to Cross jump, Circle radial sweep, Square four-stage combo and Triangle heavy/charged strike. L1/R1 are dodge/parry; right-stick click activates the selected ability; mobile HUD has equivalent attack buttons.
- Meridian Response Facility is an enterable combat building with an open entrance, interior structure, consoles, objective beacon and three hostiles. Incident contracts route to different facility sectors; enter, clear hostiles, return to the objective zone to complete and earn credits.
- Mission hostiles are removed on defeat while the reusable training target remains resettable.
- Verification status will be updated only from exact-HEAD CI, clips and APK workflows.
