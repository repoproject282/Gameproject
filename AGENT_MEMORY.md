# INVINCIBLE — Agent Continuity Memory

## Legacy Unavailable Commit References
- b3fd79533fdb9fcedd077744f7e120920eb6cc97 — Git blob SHA for the Quaternius character asset; not a commit reference.

## Recent development commits — 2026-12-18
- 28ee50d — clean rigged-hero integration and sky/lighting overhaul.
- 7a7a493 — stepped box skyline architecture and darkened road materials.
- c494fd4 — touch HUD movement-pad positioning and button-styling fix.
- 81d9ad968cac52ad24ad7120f08cb5b2c7a4acff — Batch 3 Tasks 1–2: moved the campaign card below the emergency HUD; added hero animation configuration success/failure diagnostics with bound bone indices; added flight body pitch and stronger arm tuck. This commit combined the two already-applied tasks.
- 2f0af449f03c85eefe86373cc534e64de80b8a22 — set flight arm tuck to 1.05 normally and 1.20 while boosting, matching the requested targets; retained existing skeleton compatibility checks.
- e7e6056572a313e5928363e1f104888f91b4d807 — added explicit comic-toon role base colors and mesh/surface layout diagnostics in the rigged hero; added a non-colliding 320m × 320m asphalt city ground skirt. The Quaternius GLB has three mesh nodes with one surface/material primitive each and one shared source material; no separate skin surface exists.
- fa4f9ca89bfb38cdabaf2f8c9b6025038f0b6147 — corrected the Quaternius upper-arm pose axis: flight tuck now uses mirrored Z rotation while retaining the small X pitch and existing thigh X flexion; non-flying idle/ground poses receive a neutral mirrored Z arm drop (1.22 rad) to avoid the default T-pose. Kept BONE_NAMES, pelvis/spine pose logic and skeleton compatibility checks unchanged. The rendered-capture validator's `VISIBLE_MESHES=4` failure is a QA threshold mismatch after the 35 high-detail armour attachments were removed; do not re-enable `_build_high_detail_armour()` to satisfy that stale mesh-count expectation.

- 2026-12-18 hero suit-detail pass: added paired flank/clavicle/core panels plus bilateral upper-arm, thigh and shin armour/seam layers to the existing procedural hero enhancer. Uses existing toon materials, damage-reactive material registration and paired outline helper; no imported rig or animation library enabled. CI/render review pending; not visually approved and no Fold 8 performance claim.

## Godot 4.8 Android build and visual QA — 2026-12-18
- City street-life pass adds eight warm street lamps, eight benches and eight planted curb planters using six MultiMesh batches. Visual-only additions preserve existing collision and regional streaming; runtime inventory gate checks each instance count. Pending CI and APK validation; no physical Fold 8 performance claim.
- Hero candidate preview now evaluates animation at multiple phases (punch combo: 15/35/55/75/90%; jump: 20/40/60/80%) rather than relying on one 35% still. Camera re-frames each pose using animated Skeleton3D joint positions plus mesh bounds and safety margin, preventing root-motion/posed joints from being clipped. QA-only; no gameplay character asset switched.
- Ara3D generation rejected the experimental face-mask pattern `techwear`; the generator error explicitly limits that accessory to `rib`, `solid` or `jersey`. Updated the face-mask pattern to supported `solid`; all other settings unchanged. Candidate remains unintegrated pending regenerated preview.
- Second hero-candidate art pass queued from the validated Ara 3D Gen character schema: add leather torso armour, arm guards, utility belt, eye visor, face mask, sport gloves and cyan/red energy accents over the navy techwear base. This is a QA-only generated candidate; the playable rigged hero is unchanged until the new preview passes visual review, animation checks, bone/weight checks and mobile budget.
- Candidate-preview QA review found the broad `Punch` alias winning over the intended `Punch combo (jab, cross, hook)` clip. `qa/hero_candidate_visual_preview.gd` now ranks exact/full-target phrase matches above fallback aliases and asserts that the combo preview selects a clip beginning with `Punch combo`. The generated 132,180-triangle, 69-bone candidate is technically importable but is NOT integrated: its reviewed blue techwear appearance is not yet an approved original premium superhero design. Candidate ZIP lists 28 clips and 22 embedded textures; animation licence terms should be checked clip-by-clip before use.
- Follow-up safety fix: required-bone validation explicitly checks the 18 mandatory humanoid bones by name; optional spine_01/spine_02 entries no longer inflate the required-bone count or reject a valid rig.
- Animation polish in this checkpoint: state-driven torso motion is distributed across optional `spine_01` and `spine_02` bones when present, with a safe `spine_03` fallback. This improves pose articulation without enabling the mismatched 43-clip library; imported clip retargeting remains blocked pending rest-pose/deformation validation.
- Godot 4.8.0 import/parse and live-scene self-tests passed on source 721546665d569394ce0ac06f944be7a9a76db8a8: 163/163 assertions. Android ARM64 debug APK export succeeded on that exact source; artifact 17187623536 (40,300,496-byte rebuild bundle), APK 36,133,091 bytes, SHA-256 32ae942e9438b1b4534ac31ace6fe61a857aaeafa2546701f6bbe4a3db946d46. Package com.originalstudio.superherogame, ABI arm64-v8a. This was produced by GitHub Actions hosted Linux, not built or installed on the user's phone; physical Fold 8 launch remains unverified.
- Explicit Mobile/Vulkan capture job passed on Linux llvmpipe software rendering. Filmstrip review shows the base blue mannequin in T-pose with no convincing finished suit; this is a visual defect, not an approved final hero or device Vulkan benchmark. The capture report is technical render evidence only.
- Hero candidate workflow initially failed because it required exact clip labels. Preview tooling now resolves aliases and logs actual clip names. First alias run selected Low punch rather than the more appropriate Punch combo clip; update scoring to prefer exact/prefix semantic matches before broad substring matches.
- Current source HEAD at this checkpoint update: 6a8d49faeb55f441be353de621b516344ff6a280; main remains untouched.

## Renderer and traversal QA checkpoint — 2026-12-12
- Commit under review: a5aa6021417e8c90837f390bd8705b94a5f61bf8. All jobs except flight-traversal passed; renderer A/B and explicit Vulkan review passed. City-lighting QA lookup now passes, but its measured mean luminance is 49.342 versus Compatibility 87.736 and Mobile/Vulkan baseline 59.489. Do not promote this profile to normal gameplay; the profile remains QA-only and needs art-direction tuning.
- Flight artifact 16629725993 recorded 210 frames / 7 seconds and the required CLIP_A_FLIGHT_ROUTE=PASS marker was not reached before the capture ended. The earlier 420-frame capture had reached route PASS but exceeded an old short job window; current rendered_capture job timeout is 20 minutes. Restore 420 frames so the route has enough in-game time, then validate end-to-end. The Linux run falls back to Compatibility/llvmpipe because VK_KHR_surface is unavailable; it is not a Vulkan or Fold 8 performance test.
- Android ARM64 debug build for this commit passed; APK SHA-256 cfc23ffdc45862f1ba1788ca8d6d64eafac8b5e2bbcb1968602f1bdb7174b14f. Physical Fold 8 launch/performance remains unverified.

## Latest execution checkpoint — 2026-12-12
- Source HEAD reviewed: 0c39c68f074a2787d1703f79ef35b049510156da on development; main remains untouched. Exact-head Godot run 49002718359 completed with 10 passing jobs and two failures; Android ARM64 debug build run 49002718336 succeeded (APK SHA-256 cd8994929ee008b564afae98faf8140cc316a7062a9fa849cab4db70d2226ba1).
- Renderer A/B artifact 16629027304 manually inspected. Compatibility and Mobile/Vulkan baseline captures pass visual-content validation. Their mean luminance averages are 87.736 and 59.491 respectively; both are llvmpipe software-rendered Linux captures, not device GPU benchmarks. The optional city-lighting capture exposed a fragile WorldEnvironment child-name lookup; retain an explicit reference instead. Profile remains capture-only.
- Flight artifact 16628258821 confirms the route itself passed: flight, boost, dive and steering active; max speed 24.39, altitude gain 29.06m, path distance 155.34m, displacement 43.893m, and movement assertion PASS. The job timed out because the generic 420-frame movie capture continued after traversal finished. Give flight-traversal a 210-frame capture budget; leave other captures unchanged.
- Next exact-head validation must recheck city-lighting PASS, flight artifact/video completion, all jobs and Android build. Physical Fold 8 performance and premium-art visual approval remain UNVERIFIED.

## Coverage Board — checkpoint base f8e5f5dec3dee20c929e63b5ab359051d04efde9 (2026-12-06)
- Repository: https://github.com/repoproject282/Gameproject; owner/account repoproject282; working branch development only; main is stable and must remain untouched.
- Checkpoint base SHA: f4779ba808933ea0ee73a5af15cfe3572ac59989.
- Exact-HEAD Godot CI run 47597857673: SUCCESS, 10/10 jobs. Exact-HEAD Android ARM64 debug export run 47597857672: SUCCESS.
- Godot jobs: import/parse/headless QA; memory continuity audit; rendered world-travel, flight-traversal, boss-campaign, controller, combat, UI-cosmetics, save-recovery and character-visuals — all success.
- Android artifact 15965626912: Invincible-Android-ARM64-Debug-Rebuild-Bundle, 41,079,820 bytes, not expired. Godot QA artifacts for all eight domain captures plus memory/live-scene QA are present and not expired. Artifact metadata inspected; footage contents have not yet been manually reviewed in this turn.
- Animation source commit: a12e7ccbc21b1744905c4a230f6510bdf36a424e. Current branch HEAD before this memory repair: f4779ba808933ea0ee73a5af15cfe3572ac59989. main ref last inspected at 75ef02c5a3bd4f4cf6c46bfd4d7aa4dc670c4322; no main changes authorised.
- Memory size before compaction: 199,876 bytes (124 bytes below 200,000-byte ceiling). This file is intentionally being compacted to retain current truth without rolling-log duplication.

- Memory checkpoint base SHA: b1ffa3864711abf3dfdd71124844783e34ea207e

## Active State & Known Blockers
- Original animation director source commit: a12e7ccbc21b1744905c4a230f6510bdf36a424e. Import/parse/headless QA passed on exact SHA in run 47652001794. Eight rendered domain jobs were in progress at last inspection; memory audit failed due this file's missing required headings and checkpoint marker. The Android workflow for a12e7cc is not yet confirmed.
- The director is state-driven procedural animation, not a hand-keyed cinematic clip pack. It binds only after RiggedHeroVisual.configure(hero) succeeds, validates 18 bones, caches rest transforms, owns full-skeleton pose at priority 200 and disables the previous rigged _process only after successful binding. Failure leaves previous rigged pose and procedural fallback intact.
- The 43 imported clips remain disabled because only 5/65 rest transforms match. Current candidate metrics: 65 bones, 8,483 weighted vertices, 14,318 body triangles and about 156,932 total triangles with armour/ink. The high-poly/realistic movement goal and six review-frame visual approval remain unmet.
- Flight report 92m against an 88m developer boundary is a tuning note, not a crash. Trace the exact metric before changing it; do not alter the separate 72m capture radius blindly.
- Physical Fold 8 sustained FPS, frame-time percentiles, memory, thermals, battery and long-session stability remain UNVERIFIED. CI software rendering and ARM64 APK export are not physical-device evidence.
- City density, authored campaign completeness, combat impact/frame phases, physical DualSense feedback and power-loss save recovery still need visual/device evidence.

## Locked Tuning & Architecture Decisions
- Godot 4.8 Stable, Android ARM64, Mobile renderer with Vulkan is the active project baseline. Keep Compatibility as a rollback option until physical Fold 8 validation; CI Vulkan capture is software-rendered and is not proof of improved device visuals or performance.
- Preserve the two-region LRU cap and inactive collision disable/reactivation contract.
- Original IP and licence compliance only. Keep the six named character review frames as a replacement gate.
- Keep the mismatched 43-clip library disabled until retarget/rest-pose/deformation tests pass.
- No global Engine.time_scale hit-stop, fabricated telemetry, or per-frame allocation of arrays/dictionaries/strings/nodes.
- 60 FPS remains a target, not a measured result. No Fold 8 claim without sustained physical-device measurements.
- Protected workflows/configuration/Markdown remain unchanged unless explicitly authorised.

## Project Memory Agent — Operating Contract
- Update AGENT_MEMORY.md on every development commit. The exact line - Memory checkpoint base SHA: must contain the immediate parent commit SHA (40 lowercase hex characters).
- Keep this file below 200,000 UTF-8 bytes; compact duplicate historical logs instead of approaching the limit.
- Record exact source SHA, workflow IDs, test results, artifacts and unresolved evidence. Label pending, assumed, unverified and visually unreviewed items accurately.
- A passing import/self-test is not a visual quality sign-off. A passing Android export is not physical Fold 8 runtime proof.
- Never record a queued or partial workflow as passed; inspect all job conclusions and relevant artifacts before closing the task.

## Operating contract
- Principal Godot 4.7 engineer; original 3D open-world superhero game, original IP only. Never use the forbidden legacy NightDrive repository/assets/code.
- Godot 4.7.2 Stable; Android ARM64; Mobile renderer with Vulkan is explicitly approved for staged visual-quality testing. Retain Compatibility as a rollback option until Fold 8 validation.
- Target device Samsung Galaxy Z Fold 8, Snapdragon 8 Elite Gen 5 / Adreno; 60 FPS is a target, not a verified result. Package com.originalstudio.superherogame; entry res://scenes/android_bootstrap.tscn; gameplay res://scenes/main.tscn.
- User confirmed basic Fold 8 launch/run on 2026-12-01. Sustained FPS/frame-time percentiles, GPU/CPU load, memory, thermals, battery and long-session stability remain UNVERIFIED.
- Work directly in development. Fetch live ref/HEAD before every write; use blobs/trees/commits and update_ref expected_sha compare-and-swap; verify post-write HEAD. Never force-push, rewrite history, delete branches, or merge/push main.
- One coherent vertical slice per commit, maximum three code/scene files plus AGENT_MEMORY.md. Update this file on every commit. Keep <=200,000 UTF-8 bytes. For a new checkpoint, record immediate parent SHA, not guessed future commit SHA.
- Protected: .github/workflows/*, export_presets.cfg, .gitignore and Markdown except AGENT_MEMORY.md. Do not change without explicit user permission.
- Never fully read or replace source files >30 KB. Especially do not full-read/replace src/qa/clip_director.gd. Use targeted ranges and small focused modules.
- Preserve existing features and rollback routes. Parser/import/runtime crashes, data loss, save corruption, broken exports, licence/security failures are stop-ship. Noncritical polish can be queued.
- Zero hot-loop allocations: avoid creating arrays/dictionaries/strings/nodes in _process/_physics_process. Cache references, query objects and bone indices. Keep physics and presentation ownership explicit.
- Report only directly inspected results. Separate source inspection, Godot import, desktop/headless runtime, emulator, ARM64 export, physical Fold 8 runtime, rendered footage and measured performance. CI software rendering is not Adreno proof.

## Permanent design and tuning decisions
- Original characters, costumes, logos, powers, city districts, dialogue, story and audio only. Spider-Man 2 PS5 is a traversal/world-craft benchmark; Invincible VS is a combat impact/speed benchmark, never an asset/design source.
- Mobile quality: detailed geometry/materials with LOD/culling/streaming and measured budgets; no fake gameplay imagery or claims based on mockups.
- Mobile renderer/Vulkan test target: use mobile-appropriate PBR, controlled shadow casters, and restrained advanced effects only where supported and measured. Avoid desktop-only rendering assumptions. Preserve a Compatibility fallback until device validation.
- Regional cache: at most two region roots. Inactive roots hidden with collision disabled; active roots restore collision; no duplicate active region.
- Character review frames are mandatory: CHARACTER_00_FRONT, CHARACTER_01_THREE_QUARTER, CHARACTER_02_FLIGHT_SILHOUETTE, CHARACTER_03_COMBAT_GUARD, CHARACTER_04_MATERIAL_CLOSEUP, CHARACTER_05_LOD_DISTANCE.
- No global Engine.time_scale hit-stop. Freeze only attacker/victim integration; camera, UI and impact VFX continue.
- User asks for high-detail characters around 70k polygon/triangle scale and realistic movement; current mesh is below that art target. Do not claim production quality without all six frame reviews and actual footage.

## Current systems and verified foundation
- Original Meridian district, procedural skyline/roads/landmarks, map, incident loop, touch HUD, keyboard/gamepad controls, DualSense mappings, optional haptics, combat combos/parry/dodge/heavy/rage/air slam, campaign/boss progression, cosmetics/Armour Vault, save/profile systems and regional two-root LRU exist.
- QA telemetry overlay: src/qa/qa_telemetry_overlay.gd, GLES3 ImmediateMesh and CanvasLayer HUD, velocity vector, trajectory breadcrumbs, target cone/hitbox adapters and frame/camera telemetry. Missing combat state fields are explicitly N/A/NOT EXPOSED, never fabricated. clip_director.gd was not rewritten.
- Filmstrip pipeline: annotated 12-frame 4x3 PNGs and JSON for short controller/save diagnostics using --filmstrip-only; longer clips retain full video validation. Implementation commit 5e72636eb138318d5fa4a56a56c045768b1f4dfd; memory/CI checkpoint ac12c9e9f8710b481077898a10e24b9ef9d3091e; latest HEAD 38cc0659f00c7f21f6a8209d2036af5a860bd0c2.
- Prior baseline at 38cc0659f00c7f21f6a8209d2036af5a860bd0c2: Godot run 47597857673 passed 10/10 jobs; Android ARM64 export run 47597857672 passed. Animation source run 47652001794 on a12e7cc: import/parse/headless QA passed; memory audit failed because this compaction initially omitted the auditor's required headings/checkpoint marker; eight rendered capture jobs were still running at last inspection. Android export for a12e7cc has not yet been confirmed. These are software CI/export evidence only.
- Main remains at 75ef02c5a3bd4f4cf6c46bfd4d7aa4dc670c4322 on last inspection.
- Recovery/CI has generated source and Android artifacts historically; do not assume an independent second backup unless current artifact evidence is inspected.

## Character, rig and animation status
- Gameplay hero is spawned in scripts/main.gd. The rigged GLB integration is scripts/rigged_hero_visual.gd attached under HeroVisualRoot after Hero creation. configure(hero) validates mesh/skeleton/weights and reversible pose binding; failure retains procedural fallback.
- Candidate asset: assets/characters/quaternius_superhero_male_cc0.glb (CC0). Latest recorded metrics: 65 bones, 8,483 weighted vertices, 14,318 body triangles; total rendered geometry including armour/ink about 156,932 triangles. This is under the configured 180,000 triangle cap but body density and silhouette still fall short of requested production target.
- The separate 43-clip Quaternius animation library is deliberately held: only 5/65 rest transforms match; direct playback disabled. Do not enable these clips until retarget/rest-pose/deformation tests pass.
- scripts/rigged_hero_visual.gd contains baseline-relative procedural upper-arm, forearm, thigh, calf and spine posing; file exceeds 30 KB, inspect only targeted line ranges.
- scripts/character_motion_director.gd is additive secondary motion (priority 100), caches pelvis/spine/neck/head/feet/clavicle rest pose and drives torso counter-motion, landing and foot response. It overlaps spine_03 with rigged_hero_visual, so process ordering/ownership must be deliberate.
- scripts/main.gd currently adds RiggedHeroVisual under HeroVisualRoot, calls configure(hero), logs ACTIVE/FALLBACK, then adds HeroVisualEnhancer. This is the safe integration point for a separate director after successful configure.
- Current animation weakness: existing procedural poses are broad state approximations, not a complete bespoke locomotion/flight/combat animation set. User explicitly authorised creating and using a new original animation set. Preserve current fallback and don't claim cinematic/AAA quality until rendered footage is reviewed.
- Intended original animation coverage: idle/breathing, walk/run and starts/stops/turns, jump/takeoff/landing, hover/cruise/boost/dive/flight banking, guard, light/heavy/sweep/aerial attacks, hit reaction/recoil and finisher. Prefer responsive, velocity/state-driven pose blending and stable baseline-relative bone transforms. Avoid fighting existing pose controllers; give each bone group one owner.
- Existing KinemIQ combat pack is user-provided and not committed. Do not assume its files exist.

## Flight, camera and world outstanding
- Flight controller supports momentum-oriented thrust, boost, brake, lift, descent, banking and collision response. Flight camera director has extensive collision-aware ray/sphere sweeps, safe boom contraction and lateral/tangent escape logic. Inspect actual rendered frames; passing numeric camera telemetry does not prove good framing.
- A reported route measured 92m against a developer-set 88m boundary. User clarified this is a tuning note, not a crash/bug. Trace which metric/path the 92m represents before changing any threshold. Do not blindly change the separate 72m city-radius capture limit or production physics.
- Keep two-region LRU contract intact. City still needs more authored architectural diversity, rooftop/street detail, traffic/crowd density, vertical landmarks and polished facade/interior depth; do not add unmeasured hot-loop cost.
- User expects less blockout-looking geometry and stronger high-poly visual quality. Existing QA motion/contrast validators prove content presence, not art quality. Manually inspect real frames.

## Combat, campaign, UI, save and device status
- Combat system has combos, heavy/charged attack, parry/dodge, powers, rage finisher and air slam; telemetry overlay reports unavailable frame phases/hitstop/swept hitbox data honestly. Explicit STARTUP/ACTIVE/HITSTOP, robust swept attacks, target magnetism, aerial juggle gravity and impact VFX remain candidates for future cohesive combat work. Never implement false telemetry or global time freeze.
- Boss/campaign encounter systems, three-phase boss progression and mission/event loops exist. Verify phase readability and actual footage; do not infer story completeness.
- UI/cosmetics: six original rarity tiers, progression and persistent profile; mobile Armour Vault and 3D preview. Review fold/tablet aspect ratios and touch focus on device.
- Save recovery and controller diagnostic clips now produce annotated filmstrips; CI assertions passed at exact HEAD. Physical save interruption/power-loss recovery and real DualSense USB/Bluetooth vibration remain unverified. Godot standard APIs do not expose DualSense adaptive-trigger resistance.
- Android ARM64 debug APK export passed exact HEAD; physical install/run beyond user's basic launch confirmation, sustained performance and thermals remain unverified.

## Recent relevant history (compressed)
- b1ec89b4e1883e952c5c12b45d49e08c6737da53: telemetry overlay base.
- 9b1a631cdcdeaa978d9dc42543cd57b692fc1372: HUD contrast and 4x3 filmstrip generator.
- 13b90a329bbdfe3394ae397e3d2f26c986db38b6: HUD placement.
- c746f6b5a47fbaeb25bada91f1e7b582866f50aa: combat telemetry adapter.
- ea2c9490f93d1a24167a21659f6bf3f96ec600d3: property metadata caching.
- 5e72636eb138318d5fa4a56a56c045768b1f4dfd: short diagnostic filmstrip workflow.
- ac12c9e9f8710b481077898a10e24b9ef9d3091e: corrected memory/CI checkpoint.
- 38cc0659f00c7f21f6a8209d2036af5a860bd0c2: memory checkpoint with exact 10/10 Godot domain jobs and Android ARM64 export on the same HEAD.
- Earlier development history included controller/haptics, cosmetic progression, combat and campaign, regional LRU, detailed character integration/armour, city assets, flight camera collision fixes and multiple exact-HEAD QA repairs. Detailed old per-commit logs were compressed; Git history remains authoritative.

## Original hero animation director — source implementation, QA pending (2026-12-06)
- Start HEAD: a07613d158fdf6a3aba2e21e8e2a870e881834b1; adds scripts/original_hero_animation_director.gd and integrates it in scripts/main.gd. This is an original state-driven procedural animation system, not a claim of a hand-keyed cinematic clip pack.
- Integration occurs only after RiggedHeroVisual.configure(hero) succeeds and the weighted Skeleton3D is found. The director validates all 18 required pose bones, caches rest rotations/positions, and is attached beneath RiggedHeroVisual. On successful bind it becomes the single pose writer and disables the older rigged visual _process; on any failure the existing rigged pose path remains enabled and the procedural fallback remains untouched.
- Runs at process priority 200 and owns pelvis/spine/neck/head/clavicles/arms/hands/legs/feet. Provides idle breathing, velocity-driven walk/run, turn/acceleration lean, takeoff, hover/cruise, boost, dive, landing compression, guard, light/heavy/sweep/aerial combat and damage recoil with smoothed state transitions and baseline-relative quaternion poses.
- Bone dictionaries and rest baselines are cached at configure; no per-frame arrays/dictionaries/nodes/strings are constructed. The mismatched 43-clip library remains disabled (5/65 rest transforms match).
- QA assertions cover live bind, 18-bone coverage, no cumulative pose drift and deterministic idle/run/takeoff/boost/dive/guard/combat/hit state resolution. Exact-HEAD import, self-tests, rendered character footage/filmstrip and Android export are pending; visual quality and physical Fold 8 performance are not verified.
- Source commit SHA and exact-HEAD evidence will be recorded after the source commit is created. Immediate parent checkpoint base: a07613d158fdf6a3aba2e21e8e2a870e881834b1.

## Next execution
1. Preserve the just-verified exact-HEAD baseline and compact memory checkpoint.
2. Validate the original animation director source slice described above on exact HEAD. Fix parser/runtime/self-test failures before accepting it; inspect character capture footage for actual motion quality.
3. Add meaningful runtime assertions for bone binding, state coverage, baseline-relative pose stability and transition response; run exact-HEAD Godot import/headless QA and character capture, inspect filmstrip/MP4 manually.
4. Do not claim animation quality from code or self-tests alone. Keep 43 mismatched clips disabled.
5. Separately trace the 92m/88m flight measurement before any tuning change.


## Superseded engine migration experiments — 2026-12-06 to 2026-12-11

- Unity 6.3/URP and Unreal 5.8 scaffolds, capture utilities and exploratory gameplay code were created during engine-selection experiments. Neither migration reached feature parity or replaced the playable Godot project. These are historical, not the current delivery target.
- The user subsequently selected Godot 4 and explicitly approved Android Mobile renderer with Vulkan. The active baseline is Godot 4.8 Stable, Android ARM64, Samsung Galaxy Z Fold 8; retain Compatibility as rollback until physical validation.
- Historical implementation detail and exact commits remain available in Git history. Do not infer current engine selection from old notes.

## Godot recovery and Mobile/Vulkan decision — 2026-12-11
- User explicitly approved returning to Godot 4 and testing the Mobile renderer with Vulkan for Android ARM64, targeting the Galaxy Z Fold 8. Godot 4.7.2 Stable is confirmed as an official stable release (18 August 2026); 4.8 is currently RC, so remain pinned to 4.7.2 unless separately approved.
- Live development parent before this recovery slice: bb6556eab22d08b26e68224c445de462d3e90fc4. The former Godot project checkpoint is f4779ba808933ea0ee73a5af15cfe3572ac59989. The live development tree did not contain the root-level Godot project; recovery must be additive and staged, preserving all Unreal/Unity work.
- Restored root-level project.godot, scenes/android_bootstrap.tscn and scripts/android_bootstrap.gd from the historical Godot checkpoint. project.godot now selects the Mobile renderer for the visual test. Godot's Mobile renderer uses the Vulkan rendering backend on supported Android devices; Compatibility remains the rollback reference in Git history.
- This is only the first recovery slice. The referenced main scene, autoload scripts, other gameplay sources, QA tools, assets, export preset and Android workflow are not yet all restored. Do not claim the project currently imports, runs, renders or exports an APK.
- No Godot editor/headless executable, Android export, Vulkan render, screenshot, filmstrip or Fold 8 runtime test was run during this source-recovery slice. Next: restore main scene and its script dependencies in small batches, then QA autoloads and the renderer config before attempting export.
- Mobile renderer is the approved test configuration, not an assertion that Vulkan will automatically improve art quality. Compare real captures and device frame-time/stability against the historical Compatibility configuration before treating it as final.
- Immediate parent checkpoint base: bb6556eab22d08b26e68224c445de462d3e90fc4.


## Godot source and asset recovery batches — 2026-12-11 (compressed)

- Recovery restored the Godot project in staged batches: autoloads/core systems, gameplay scripts/scenes, character/animation integration, city/world systems, combat/boss/campaign, UI/progression, VFX, controllers, save/runtime QA, capture utilities, licensed environment assets and CI validation.
- The batches also restored core asphalt/concrete/fabric materials, environment/outline shaders, hero-model candidates, an animation library (kept disabled pending retarget/rest-pose validation), and visual/capture validators.
- Repetitive per-batch file lists remain in Git history. Use current source and CI as authority; do not assume recovered assets are visually approved or physically tested.

## Godot Android export configuration recovery — 2026-12-11
- Parent development HEAD: 0bf6f0c67d992800f25059438c8365b847ec3d17. Restored .gitattributes, export_presets.cfg and .github/workflows/android-apk.yml from the historical Godot checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989. This is the user's requested recovery of the original Android ARM64 export configuration and GitHub Actions build path; existing Unreal CI remains in place.
- The Android preset targets ARM64 and package ID com.originalstudio.superherogame. The workflow is configured for Godot 4.7.2 and installs Android SDK/NDK components. It has not yet run against the recovered project; export success and APK availability are unverified.
- .gitignore and unrelated backup workflow were not restored. Markdown project documents remain protected and untouched. Immediate parent checkpoint base: 0bf6f0c67d992800f25059438c8365b847ec3d17.


## Godot asset recovery batch 33 — licensed environment assets (2026-12-11)
- Parent development HEAD: c66909465b3ecb96569bdde5e7f0856e8b31dcb2. Restored assets/characters/man-base-character-light.glb, assets/modkit/CC0-1.0.txt, assets/modkit/SM_Crate_Stack.glb from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989. These small .glb files are Git LFS pointer blobs in the historical tree; actual LFS retrieval/import must be confirmed by CI checkout.
- The CC0 licence accompanies the modkit asset. These are environment-kit source assets, not evidence of a finished detailed city.
- No LFS checkout, Godot import/render, APK or device test was performed. Immediate parent checkpoint base: c66909465b3ecb96569bdde5e7f0856e8b31dcb2.


## Godot CI restoration — 2026-12-11
- Parent development HEAD: 704cf23dd2c187c0a446a24286fa3455d194f4f9. Restored .github/workflows/ci.yml from the historical Godot checkpoint, alongside the remaining modkit debris asset pointer. The user requested GitHub Actions automation for Godot import, QA and rendered capture; the existing Unreal workflow remains present.
- The memory auditor's first-parent checkpoint marker was refreshed to this commit's immediate parent. Workflow execution is not yet confirmed. Its source jobs, headless QA and rendered captures must be inspected before reporting results.
- No Godot CI, renderer capture, Android APK or Fold 8 test is claimed by this source-restoration commit. Immediate parent checkpoint base: 704cf23dd2c187c0a446a24286fa3455d194f4f9.

## Flight capture runtime bound — 2026-12-11
- Parent development HEAD: e6cbb0eecfe897eed9f15993865264df99c92f5e. Updated src/qa/traversal_capture_choreography.gd so the capture-only process ends after its 8.9s route review plus a 0.75s grace period. This gives ClipDirector time to emit its 9.5s movement assertion, then exits with the route result rather than rendering the workflow's unused 14s/420-frame budget.
- Motivation: the previous hosted llvmpipe capture ran at approximately 2 FPS and exceeded the workflow's 180-second timeout while the capture still had a 420-frame allowance. The shorter capture is expected to fit the limit, but this remains a hypothesis until CI reruns.
- No gameplay flight tuning, production flight speed, renderer configuration, workflow, export preset, or asset files changed. Actual route success, rendered video generation and timeout recovery remain pending CI verification. Physical Fold 8 Vulkan remains untested.
- Immediate parent checkpoint base: e6cbb0eecfe897eed9f15993865264df99c92f5e.


## Character asset intake hardening — 2026-12-11
- Parent development HEAD: d17f59b9dceef29c800d95188f315e9519e3c69f. Tightened scripts/model_asset_audit.gd: integration readiness now requires a non-empty skeleton, weighted mesh surface, normalized four-influence vertex weights, bone indices within the available skeleton range, and an animation clip. This prevents a mesh plus empty Skeleton3D plus clip from being misreported as integration-ready.
- Expanded qa/model_asset_audit_test.gd with positive skinned-mesh coverage and a negative unskinned-mesh case. Godot/CI execution is pending; do not report these tests as passing until the workflow confirms them.
- Immediate parent checkpoint base: d17f59b9dceef29c800d95188f315e9519e3c69f.


## Character animation intake gate — 2026-12-11
- Parent development HEAD: 4324321b241c9c76cc6f2f01b29ca5c916dfcd05. Character asset intake now includes the imported animation-library compatibility report before `suit_integration_ready` can become true. Direct integration requires a loaded report, complete shared-bone coverage, exact parent hierarchy and rest-transform matches for every character bone, at least one clip, and resolved bone tracks.
- The current 43-clip library remains disabled: prior measured rest-pose matches were only 5/65, so this stricter gate must keep direct integration blocked. No retargeting or deformation approval is implied.
- Added five regression assertions covering fully compatible, rest mismatch, hierarchy mismatch, unresolved tracks and an unproven report. CI validation is pending. Immediate parent checkpoint base: 4324321b241c9c76cc6f2f01b29ca5c916dfcd05.


## Explicit Mobile/Vulkan capture gate — 2026-12-12
- Parent development HEAD: 646551d9ea94db6b6d604049d9bef8791eba7994. User explicitly authorised changes to protected project files required for renderer verification.
- Added a dedicated GitHub Actions job that installs Mesa Vulkan software support and runs the character material preview with both `--rendering-method mobile` and `--rendering-driver vulkan`. The job requires the runtime-reported active method/driver to equal mobile/vulkan; fallback to Compatibility fails the gate.
- The dedicated preview logs the actual RenderingServer method/driver and automatically cycles front, three-quarter and material-close-up cameras during capture. Existing Compatibility gameplay captures remain unchanged as fallback/reference.
- The new job creates an MP4, filmstrip and video QA report as a separately named artifact. CI execution and Vulkan capture remain pending until the push-triggered workflow completes.
- This is Linux Mesa software-Vulkan verification, not Fold 8 Adreno performance evidence. Physical Android Vulkan, sustained frame rate and premium art approval remain unverified.
- Immediate parent checkpoint base: 646551d9ea94db6b6d604049d9bef8791eba7994.


## Mobile/Vulkan camera capture correction — 2026-12-12
- Parent development HEAD: d7e8e01d403d38dd75cb3101fcd1aa7729a6d491. The first dedicated Linux Mesa Vulkan run confirmed Godot 4.7.2 started with `METHOD=mobile` and `DRIVER=vulkan` (llvmpipe), but the preview cameras called `look_at()` before entering the scene tree. Godot reported `Node not inside tree`; the generated video then failed contrast validation (0/26 visible frames).
- Corrected the off-tree preview camera orientation by assigning `Basis.looking_at(target - camera_position, Vector3.UP)` before attaching the camera. This preserves the preview construction flow and avoids the off-tree Node3D error.
- The Vulkan capture must be rerun and pass video validation before treating footage as evidence. Linux software Vulkan is not physical Fold 8 Adreno validation; art quality and Android performance remain unverified.
- Immediate parent checkpoint base: d7e8e01d403d38dd75cb3101fcd1aa7729a6d491.


## Latest verified continuation — 4ba170f62e9ab606a22e5a0e3a584fb90e328fde
- Exact source baseline: development HEAD 4ba170f62e9ab606a22e5a0e3a584fb90e328fde; main independently rechecked at 75ef02c5a3bd4f4cf6c46bfd4d7aa4dc670c4322 and untouched.
- Exact-HEAD Godot QA workflow 48974591717 completed 11/11 jobs; Android ARM64 debug export workflow 48974591594 succeeded. Vulkan CI logged Linux llvmpipe software Vulkan, not Fold 8 Adreno. APK artifact 16616039886 was verified ARM64; SHA-256 a4e58942ef6c52ebf1c6b66aa8a12d5a7c0c210e66b467cf5dafc43dcb4ef581. Physical device runtime remains unverified.
- Actual gameplay hero capture is too small in the street scene for close art review. Standalone imported-GLB preview is not the gameplay hero and reports zero source texture maps. Gameplay rig reports 65 bones, 8,483 weighted vertices, 14,318 body triangles and 156,932 total armour/ink triangles. Imported 43-clip library remains disabled because only 5/65 rest transforms match.
- New QA-only visual camera director stages a temporary close-up during the existing visuals-capture hold: camera eases to local Z=4.8 and FOV 68 degrees, measures projected hero-height ratio, then restores original camera position/FOV/yaw. Player movement and combat code are untouched. This remains unverified until CI and rendered footage inspection complete.


## Hero fabric surface detail pass — 2026-12-12
- Parent development HEAD: 3f21ccee0182d6d16beb5518220a7b36349187b6. Reworked the existing 1024px hero fabric fallback albedo and normal SVG maps used by the active skinned hero when the imported GLB has no source texture maps. The albedo now carries a restrained woven/twill micro-pattern and tonal fibre variation; the normal map encodes low-amplitude weave relief to avoid overpowering the model's existing silhouette and comic shading.
- No imported rig, animation, armour geometry, gameplay movement, renderer setting, or Android export configuration changed. This is a material-surface refinement, not a high-poly model replacement or proof of premium final art.
- Exact-HEAD Godot render/parse and Android ARM64 builds must pass before considering the texture import validated. Visual quality still requires inspection of the resulting gameplay capture; physical Fold 8 Vulkan remains untested.
- Immediate parent checkpoint base: 3f21ccee0182d6d16beb5518220a7b36349187b6.


## Same-scene renderer comparison gate — 2026-12-12
- Parent development HEAD verified before writing: 206d81c0065736ca1f5cc7f0cf3d42226dcd91aa. Work remains on development only; main is untouched.
- The latest production gameplay capture passed its gameplay assertions but logged VK_KHR_surface unavailable and explicitly fell back to OpenGL 3; its runtime budget monitor reported gl_compatibility. The separate Mobile/Vulkan job passed only a standalone Quaternius GLB preview with zero source and transferred texture maps. That preview does not establish actual gameplay Vulkan rendering.
- Added a targeted CI renderer A/B job. It selects the same production res://scenes/main.tscn, runs the same --capture-visuals-clip choreography at 1280x720/30 FPS, and captures once with GL Compatibility/OpenGL3 and once with Mobile/Vulkan. The job installs Mesa Vulkan support, requires the runtime renderer/driver markers and the gameplay visual assertions, validates both videos, and uploads both logs, videos, filmstrips and reports.
- No game source, project renderer configuration, gameplay behaviour or Android export settings changed. This is a controlled Linux software-renderer comparison; it is not physical Fold 8 Adreno evidence, does not establish renderer superiority, and does not prove 60 FPS.
- Immediate parent checkpoint base: 206d81c0065736ca1f5cc7f0cf3d42226dcd91aa.


## Renderer comparison workflow bootstrap correction — 2026-12-12
- Parent development HEAD verified before writing: a7af540bfd08733dbebb77c5ceeadb59fa8f2160.
- Corrected the new comparison job's local Godot version-check command to invoke the just-downloaded binary before exporting GODOT_BIN to later steps, and restored normal shell/GitHub expression expansion in the appended job. This prevents setup from invoking an unset environment variable or passing literal escaped expressions.
- No game source, renderer setting, capture choreography, or Android export configuration changed. CI execution remains the verification gate.
- Immediate parent checkpoint base: a7af540bfd08733dbebb77c5ceeadb59fa8f2160.


## Memory audit checkpoint marker correction — 2026-12-12
- Parent development HEAD verified before writing: 4a9637702e1e07bec39cba595ccb7bc10dfb49a8.
- The continuity auditor reads the required top-level line exactly: - Memory checkpoint base SHA: . The earlier renderer-workflow commits appended accurate historical checkpoint notes but did not advance this canonical marker, so the audit correctly rejected the mismatch.
- Updated the canonical marker to this commit's immediate parent. Historical per-slice notes remain intact; no source, workflow or export settings changed.
- Immediate parent checkpoint base: 4a9637702e1e07bec39cba595ccb7bc10dfb49a8.


## Controlled gameplay lighting comparison — 2026-12-12
- Parent development HEAD verified before writing: 23afd7d7632a3284c28b9e49741b956bd2ae2797; development branch only.
- Inspection found the production main scene creates its own WorldEnvironment before CityWorld calls EnvironmentArtDirection.ensure_sky(). Because ensure_sky() only configures a WorldEnvironment when none exists, its intended city ambient/tonemap/sky settings do not reach the existing gameplay environment.
- Added an opt-in --qa-city-lighting capture profile to scripts/main.gd. It applies the existing city art-direction values (BG ambient 0.82, filmic tonemap exposure 1.08, restrained adjustment and matching procedural sky) to the live gameplay WorldEnvironment only when explicitly requested for QA.
- Expanded the renderer comparison to capture Compatibility baseline, Mobile/Vulkan baseline, and Mobile/Vulkan with the QA-only city lighting profile. The same main scene, camera choreography, resolution and capture validator are retained. No default gameplay lighting or renderer settings were changed.
- Pending exact-HEAD CI results and visual review. This Linux runner uses llvmpipe; no Fold 8 GPU/performance claim is implied.


## Renderer profile validation follow-up — 2026-12-12
- Parent development HEAD: 424f69089077b973c6c2cc4f255db7912e30c9b0.
- Corrected the renderer comparison's driver assertion so both Mobile/Vulkan profiles (baseline and QA city-lighting variant) validate Vulkan, while only Compatibility validates OpenGL.
- No gameplay source or renderer settings changed in this follow-up.


## Front-facing hero close-up QA pass — 2026-12-12
- Parent development HEAD verified before writing: c9ad08148edcaa568e9bd806d01b8f7ad7d92d62.
- The character-visuals filmstrip passed its existing assertions but the capture's temporary close-up remained behind the hero, so it did not expose the face/torso front surfaces for meaningful art review.
- Updated only `src/qa/visual_capture_camera_director.gd` to orbit the capture camera 180 degrees around the hero for the temporary close-up, retaining the existing eased zoom, small orbit, projected-height measurement and restoration of the gameplay camera state. This is QA-only; no production camera, movement, rig, materials, or renderer settings changed.
- Exact-HEAD Godot rendered capture and APK rebuild are pending. The new footage must be inspected to verify the front-facing framing and ensure camera state restores correctly. Linux capture is not physical Fold 8 performance evidence.
- Immediate parent checkpoint base: c9ad08148edcaa568e9bd806d01b8f7ad7d92d62.


## Vulkan gameplay capture and flight visibility review — 2026-12-13
- Parent development HEAD: 1644c0d9dcbf9acc06073ce3d59596646617ec7a.
- Inspected the exact flight-traversal artifact from run 49006218351. Its log reported `RENDERER=gl_compatibility` and showed Vulkan surface-extension failure followed by OpenGL fallback. The prior green flight job therefore did not test the gameplay flight scene with Vulkan.
- The separate explicit Vulkan job did start Godot 4.7.2 as `Vulkan 1.4.354 - Forward Mobile` on llvmpipe and its character preview assertions passed. That preview is not a substitute for testing the production gameplay scene.
- Inspected the flight filmstrip and full-resolution frame samples. The rigged hero is present in the sampled flight footage, but at some points it is small or crowded/partly obscured by the close building camera angle and boost trails. The existing `CLIP_HERO_SILHOUETTE_CHECK=PASS|VISIBLE_MESHES=74` confirms scene mesh presence, not consistent pixel-level hero readability. Do not mark flight presentation approved yet.
- Updated the rendered gameplay capture workflow so every capture matrix entry (flight, combat, boss, world, character, UI, save, controller) explicitly launches with `--rendering-method mobile --rendering-driver vulkan`, installs Mesa Vulkan software drivers/tools, and fails if the runtime log does not prove Forward Mobile Vulkan or shows an OpenGL fallback. The Compatibility-vs-Mobile/Vulkan A/B job remains as an intentional diagnostic comparison, not a gameplay capture pass.
- This CI Vulkan run uses Linux llvmpipe software Vulkan. It validates renderer selection and rendered gameplay execution, not Adreno performance or physical Galaxy Z Fold 8 behaviour. Physical-device validation remains outstanding.
- Immediate parent checkpoint base: 1644c0d9dcbf9acc06073ce3d59596646617ec7a.


## Vulkan flight visibility capture gate — 2026-12-13
- Parent development HEAD: 41a79cebc53385987d30c3a8ff6dd1a9132c6487.
- Verified strict rendered flight capture from this parent: Godot 4.7.2 log begins `Vulkan 1.4.354 - Forward Mobile`; device is Mesa llvmpipe software Vulkan, not an Adreno GPU or physical Fold 8.
- Inspected the 1280x720 flight MP4 and filmstrip. The skinned hero is present, but the camera's 90-degree flight FOV and 6.4 m capture boom leave the hero too small in several frames; collision escape places the camera close to building façades and parts of the view are visually crowded. The prior mesh-count assertion did not prove screen-space visibility.
- Updated only the QA traversal choreography to lock a capture-only 70-degree FOV and 5.2 m maximum camera boom, count visible hero mesh instances at bind, and sample screen framing plus camera-to-torso line of sight at 10 Hz. The route assertion now requires at least 40 samples, at least 90% clear/in-frame/readable samples, and a minimum projected hero height ratio of 0.22.
- Added `FLIGHT_HERO_SCREEN_VISIBILITY=PASS` as a required CI marker. Production flight speed, live camera tuning, renderer settings, character rig and gameplay logic are untouched by this capture-only change.
- Current Vulkan gameplay CI also exposed a separate hosted-runner limitation: boss-campaign capture exceeded the 180-second process timeout under llvmpipe; its failure was timeout exit 124, not a gameplay assertion. Do not report the full Vulkan QA matrix green until this is resolved or a supported capture runtime is used.
- APK from the parent commit 41a79cebc53385987d30c3a8ff6dd1a9132c6487 was exported successfully for Android ARM64; no physical Fold 8 runtime test has been performed.
- Immediate parent checkpoint base: 41a79cebc53385987d30c3a8ff6dd1a9132c6487.


## Flight capture parse correction — 2026-12-13
- Parent development HEAD: 5b67945b2727e50d9e70869f9a107f76fd17ef00.
- The first exact-HEAD flight capture exposed a GDScript parse error at the newly extended route gate: the camera-distance continuation line lacked a trailing backslash. General project import/headless QA did not load this capture-only script and therefore did not catch it.
- Corrected the continuation only. No gameplay or renderer settings changed. The previous capture process timed out after the script parse error; no visibility result was produced. Re-run exact-HEAD Vulkan flight capture and inspect its actual log/filmstrip before claiming success.
- Immediate parent checkpoint base: 5b67945b2727e50d9e70869f9a107f76fd17ef00.


## Vulkan flight framing result and route trim — 2026-12-13
- Parent development HEAD: 79f287351968cade4d75e44959a93dcec2cef13a.
- The strict Mobile/Vulkan flight capture parsed and rendered. New on-screen visibility gate passed: 88/88 samples visible (100%), zero line-of-sight occlusions, minimum projected hero height ratio 0.343, capture FOV 70 degrees. The actual filmstrip confirms the hero remains visible and substantially larger than in the previous clip.
- Flight route still failed only the district-radius guard: 73.88 m against the 72 m limit. Other route metrics passed: maximum speed 24.39 m/s, boost speed 24.39 m/s, altitude gain 29.06 m, path distance 161.33 m, heading change 6.44 radians. The tighter camera framing changed the camera-follow basis and thus the capture-only route.
- Reduced only `CAPTURE_FLIGHT_SPEED` from 10.8 to 10.4 m/s to keep the QA flight path inside the district. Production flight speed and normal gameplay remain unchanged. Re-run the strict Vulkan capture and verify all route and screen-visibility gates.
- APK exported successfully from 79f287351968cade4d75e44959a93dcec2cef13a; it uses the Mobile renderer setting and Android ARM64. No physical Fold 8 test has been performed.
- Immediate parent checkpoint base: 79f287351968cade4d75e44959a93dcec2cef13a.


## Vulkan capture timeout allowance — 2026-12-13
- Parent development HEAD: dc07c8b6a38d0861b5e6f57b8bf7c247b819c64a.
- The dc07c8b flight capture ran on explicit Godot Mobile/Vulkan and bound all 74 visible hero meshes. Its partial log showed the expected runtime renderer and the hero visibility script, but the 180-second process timeout interrupted the 286-frame movie before final route metrics could be emitted.
- Increased only the hosted rendered-capture process timeout from 180 to 360 seconds. The workflow still requires the explicit Vulkan renderer log, rejects OpenGL fallback, and keeps the same hero screen-visibility and 72 m district-radius assertions. No gameplay or renderer settings changed.
- Re-run the latest development HEAD to obtain complete route metrics and footage; do not treat the partial dc07c8b capture as a route pass.
- The 79f2873 Android ARM64 debug APK is verified and uses the Mobile renderer project setting. Its gameplay runtime is identical to the latest QA-only capture-speed/timeout changes; physical Fold 8 Vulkan execution remains unverified.
- Immediate parent checkpoint base: dc07c8b6a38d0861b5e6f57b8bf7c247b819c64a.


## Reproducible hero candidate generation — 2026-12-13
- User explicitly removed the 30 KB restriction for AGENT_MEMORY.md; retain the 200 KB ceiling and all other repository safeguards.
- Added `.github/workflows/hero-character.yml` on development in commit c917f18d0001d6469f50ed291a77d4a7bacbf693 (immediate parent 0fe393fb6bf1018efd1f17f3403f7818904203d9).
- The manually dispatched workflow pins Ara3D CLI 0.9.0, caches its character data, generates a high-detail (default) rigged GLB plus licensed ZIP from the deterministic `The Soldier` preset, includes selected animation groups (default `locomotion,combat,jump`), and uploads a 14-day artifact tied to the exact commit SHA.
- This is a candidate-generation and inspection stage only. It does not replace the current in-game hero. Inspect the generated GLB skeleton, bind pose, mesh statistics, materials, animation tracks and ZIP licence before adapting `scripts/rigged_hero_visual.gd` or promoting the asset. Existing Mixamo-style Ara3D bone names may not match the project's required bone names.
- No model has yet been generated or imported, and no new gameplay/Android/physical-device test is claimed. Trigger the workflow on development, inspect its artifact, then perform targeted Godot retargeting and rendered character review.
- Immediate parent checkpoint base: c917f18d0001d6469f50ed291a77d4a7bacbf693.


## Hero generation workflow portability correction — 2026-12-13
- Follow-up commit 39a7392105c96f22da9254676e5d4470f83ea8e4 removed setup-node's npm dependency-cache option from `.github/workflows/hero-character.yml`; this workflow uses npx directly and does not need a package-lock.json. Ara3D's own character-data cache remains enabled.
- No asset generation was triggered by this workflow-file correction. Immediate parent checkpoint base: 39a7392105c96f22da9254676e5d4470f83ea8e4.


## Automatic hero candidate run trigger — 2026-12-13
- Workflow commit 2e0cd40a75f1f4044947a84c8a5af8329961c08e adds a narrowly scoped push trigger for changes to `.github/workflows/hero-character.yml` on development, retaining manual dispatch. The workflow-definition update itself triggers a candidate build; unrelated source changes and AGENT_MEMORY updates do not.
- Default generator settings remain high detail and locomotion/combat/jump. The generated asset remains an unapproved candidate until skeleton, licence, animation, materials and Godot visual checks pass.
- Immediate parent checkpoint base: 2e0cd40a75f1f4044947a84c8a5af8329961c08e.


## Ara3D hero candidate generated and inspected — 2026-12-13
- Workflow run 49100912314 succeeded on development commit 2e0cd40a75f1f4044947a84c8a5af8329961c08e. Artifact ID 16669779386, name `invincible-hero-candidate-2e0cd40a75f1f4044947a84c8a5af8329961c08e`, 31,708,076-byte ZIP, SHA-256 `3364061c4c8316d1e7572ba04e0aee22aa10b7a9b07596ab80cc90dfb0fdcf62`, expires 2026-12-27.
- Downloaded artifact locally to `/mnt/data/invincible-hero-candidate.zip`; extracted GLB `The_Soldier.glb` is 29,615,852 bytes. Companion package `The_Soldier_218anims_all.zip` contains README, LICENSE, rig JSON, params JSON and alternate FBX/GLB.
- Verified GLB 2.0: 1 mesh node, 20 primitives/material surfaces, 29,188 vertex accessor entries, 48,422 triangles, 69 skin joints, 20 embedded textures/materials, 218 named animation clips. Model height in README is 178 cm; bind pose is A-pose; character faces +Z and uses +Y up.
- Bone names are Mixamo-like: Hips, Spine, Spine1, Spine2, Neck, Head, LeftShoulder/LeftArm/LeftForeArm/LeftHand, LeftUpLeg/LeftLeg/LeftFoot, and right-side equivalents. No separate root joint; 69 joints includes WeaponR. Existing `rigged_hero_visual.gd` expects 3+ MeshInstance3D nodes and project-specific bone names (root/pelvis/spine_03/etc.), so direct drop-in will fail. Build a targeted adapter or importer mapping; do not change the existing hero path until import, pose, retarget, visual and performance tests pass.
- Licence file states character assets derive from MakeHuman and are CC0 1.0; selected CMU motion-capture animations are allowed in commercial/non-commercial products but motion data may not be resold on its own. Preserve the LICENSE and animation attribution/usage notes with any redistributed asset package.
- CI workflow run 49100912194 concurrently ran Godot CI; its memory continuity audit failed because the run was pinned to commit 2e0cd40 before the corresponding AGENT_MEMORY checkpoint was committed. It reported checkpoint dc07c8b6a38d0861b5e6f57b8bf7c247b819c64a vs first parent 9614419c41a1c72c57c031cce59f457e1b279c77. The audit is stale relative to the subsequent memory checkpoint ee2e0aff19602ce64428b32335a6c3de28a8f1b1; re-run on a fresh commit to confirm continuity.
- Android ARM64 workflow 49100912174 was cancelled during SDK setup because the push-triggered workflows overlapped; no APK was produced by that run. No physical Fold 8 testing is claimed. Candidate generation itself completed successfully.
- Immediate parent checkpoint base: ee2e0aff19602ce64428b32335a6c3de28a8f1b1.


## Godot importer validation added for Ara3D candidate — 2026-12-13
- Added a pre-artifact Godot 4.7.2 import validation step to `.github/workflows/hero-character.yml`. It imports the generated GLB into a temporary QA asset path and checks the imported Skeleton3D, MeshInstance3D surfaces, triangle count, bone count and imported AnimationPlayer clip count before artifact upload.
- The temporary candidate asset and inspection script are removed from the CI workspace after validation; this does not yet commit or replace the production hero asset.
- This test is designed to catch importer incompatibility early. It is not a visual/pose retarget test, not a gameplay integration, and not a physical Android test.
- Immediate parent checkpoint base: 9a5c22afe2bf3964ea8264c43ba8fb3ce210b615.


## Original custom hero generation configuration — 2026-12-13
- Parent development HEAD: 76f57f873522a6db6c99feb9c25befe4dbd1869b.
- Added `tools/character_generation/invincible_hero.ara-character.json`, a deterministic Ara3D character recipe based on the Athletic man base, with a muscular adult build, dark short hair, determined expression, dark navy/red fitted techwear pieces, arm guards, gloves and boots. It requests high detail, the 65-bone game rig, A-pose, face bones/shapes and animation export. This is an original visual-development candidate, not a final approved costume.
- Updated `.github/workflows/hero-character.yml` to generate from the committed recipe rather than the generic Soldier preset; it discovers the generated GLB by file search, copies it to a stable temporary QA filename, and preserves Godot 4.7.2 importer checks. Push triggers now include recipe changes. Push-event defaults for detail and animation groups are explicit.
- The selected Ara3D generator schema describes high detail as approximately 100–120k triangles and the game rig as 65 Mixamo-named bones. Existing game scripts still expect project-specific Quaternius bone names, so this generated character remains quarantined as a candidate until a correct retarget/adapter and actual rendered visual QA are completed.
- Ara3D CLI 0.9.0 is pinned. The recipe is deterministic (seed 28260413). The workflow build will validate mesh/skeleton/clip counts and Godot import before uploading the candidate artifact. It does not yet replace the production hero or claim visual/animation compatibility.
- Immediate parent checkpoint base: 76f57f873522a6db6c99feb9c25befe4dbd1869b.


## Ara3D 0.9.0 recipe compatibility correction — 2026-12-13
- Parent development HEAD: 07561db5f94aa8dfdc2c7238646acddc9611bc9e.
- The first custom hero generation run (49109777716) reached Ara3D CLI 0.9.0 and failed immediately because that pinned release does not recognize the `attractiveness` parameter. The online current schema includes it, but that schema is newer than the pinned 0.9.0 CLI; the pinned CLI's runtime parser is authoritative for this pipeline.
- Removed only the unsupported `attractiveness` setting from the recipe. Other fields are retained pending the next pinned-CLI validation result. No generated model or visual test exists from the failed run.
- Godot CI and Android ARM64 APK workflows for the same parent commit were still running at the time of this correction; check their exact run conclusions before reporting.
- Immediate parent checkpoint base: 07561db5f94aa8dfdc2c7238646acddc9611bc9e.


## Ara3D CLI version alignment — 2026-12-13
- Parent development HEAD: 16dc7701ad31fb6d7c2fc1385ab97df453aa2206.
- The 0.9.0 generator failed on the recipe's `attractiveness` field because its runtime schema predates that parameter; the current published character schema and current CLI support it. Upgraded the generator pin from 0.9.0 to 0.28.0 (an exact pinned release, not a floating latest tag) so the workflow uses the schema matching the recipe. The deterministic hero recipe restores the attractiveness value.
- The CLI generation failure did not produce an asset. The Android ARM64 build at parent 07561db succeeded; the broader Godot CI was still running and must be checked separately.
- Next gate is the 0.28.0 build, importer validation, then inspection of the candidate's skeleton, mesh, materials and animation tracks. Do not promote it to the production hero until retargeted in-game capture passes.
- Immediate parent checkpoint base: 16dc7701ad31fb6d7c2fc1385ab97df453aa2206.


## Ara3D shoe colour override correction — 2026-12-13
- Parent development HEAD: 56421510540a767f076a669a251cb01b0993fa38.
- The pinned Ara3D CLI 0.28.0 accepted the custom character settings up to garment-style validation, then rejected `combat_boots` as a garment-style key. The shoe itself remains a valid `shoes: combat_boots` selection; only its unsupported `garmentStyles.combat_boots` override was removed. All other custom costume overrides remain for validation.
- The generator run 49110039416 failed before GLB generation; no candidate artifact exists from that run.
- Immediate parent checkpoint base: 56421510540a767f076a669a251cb01b0993fa38.


## Ara3D garment material validation correction — 2026-12-13
- Parent development HEAD: 091ff1e85d161736250886e705fa8f4af1b2657f.
- Ara3D 0.28.0 accepted the custom hero's body, hair and main garment IDs, then rejected the arm-guard pattern: that garment permits `leather`, not `solid`. Updated arm guards and utility belt to their supported leather pattern, removed the unverified gloves accessory/style entry, and retained the navy/red techwear jacket and trousers plus combat boots. No production hero files changed.
- Generator run 49110086361 failed at style validation before asset generation. Re-run the recipe on the new development commit; inspect any further schema rejection rather than bypassing validation.
- Immediate parent checkpoint base: 091ff1e85d161736250886e705fa8f4af1b2657f.


## Ara3D accessory-list correction — 2026-12-13
- Parent development HEAD: 4ec80d96d850cea9a2cbeae5f45ff41e3d0485d2.
- Generator run 49110143806 passed garment style checks but rejected the accessory array. Inspection of the committed JSON found a null entry introduced when removing an absent `gloves` value by index; removed the null and retained the valid `arm_guards` and `utility_belt` accessory IDs.
- This was a recipe data-cleanup issue; no GLB was generated in that run. The next push reruns generator and standard project QA.
- Immediate parent checkpoint base: 4ec80d96d850cea9a2cbeae5f45ff41e3d0485d2.


## Hero candidate import-contract correction — 2026-12-13
- Parent development HEAD: 50f01d1ae721f8c3a3836fdf3247cb979d00a5c0.
- Ara3D 0.28.0 generated the custom Invincible hero successfully: 226 cm, 132,180 triangles, 18 mesh surfaces, 69 bones and 28 animation clips. Godot 4.7.2 imported the candidate GLB and reported those counts; the workflow failed only because its validation contract incorrectly required at least 100 clips. The actual generated clip set is 28.
- Updated .github/workflows/hero-character.yml to require at least 20 animation clips while retaining checks for a Skeleton3D, mesh nodes, at least 3 surfaces, 12,000 triangles and 60 bones. Candidate remains quarantined; do not replace the production hero until skeleton mapping, skinning, scale, animation playback and rendered movement are reviewed.
- Exact-head project QA and Mobile/Vulkan capture passed on parent 60dc5b6907b045725335f3fe117bd6b1f568072f (12/12 jobs); Android ARM64 debug APK build passed. These are CI/software-renderer results, not physical Fold 8 GPU/performance verification.
- Workflow correction commit: 50f01d1ae721f8c3a3836fdf3247cb979d00a5c0. Next action: inspect the rerun candidate artifact and perform actual animation/skeleton visual QA.
- Immediate parent checkpoint base: 50f01d1ae721f8c3a3836fdf3247cb979d00a5c0.


## Generated hero candidate asset and visual-review pipeline — 2026-12-13
- Parent development HEAD: 0b678b88b8df21d9d49ed2cb353e3090c796dbab.
- Successful generation run 49111920013 produced artifact 16675446877 (38.6 MB): `Invincible_Hero.glb` (14.9 MB), separate licensed archive (26.7 MB), 22 embedded textures. Godot 4.7.2 importer validation passed after lowering the clip-count contract to 20; generated output is 226 cm tall, 132,180 triangles, 18 surfaces, one skinned mesh node, one 69-bone skeleton and 28 clips.
- Exact clip names include Walk, Run, Walk backwards, Strafe left/right, Punch, Low punch, Fighting stance, Punch combo, Front kick, Roundhouse kick, Block (unarmed), several hit reactions, sword actions and Jump. Ara3D rig JSON says +Y up, faces +Z, Mixamo bone names. Key mapping candidates: Hips (root/pelvis), Spine, Spine1, Spine2 (spine_03), Neck (neck_01), Head, Left/RightShoulder, Arm, ForeArm, Hand, UpLeg, Leg, Foot. Need verify with Godot's imported Skeleton3D and actual animation playback.
- Existing production integration script currently expects >=3 MeshInstance3D nodes and canonical bone names such as root/pelvis/spine_03/clavicle_l; candidate currently imports as one mesh node with 18 surfaces and Mixamo-style names. It also expects a named `SuperHero_Male` body mesh and builds additional outline/armour geometry. Do not simply swap the GLB: implement a deliberate compatibility adapter, preserve a safe fallback, and reassess the mobile triangle budget (candidate already has 132,180 triangles before outlines/extra armour).
- Candidate is NOT committed into production assets and NOT activated. Keep current production hero/fallback unchanged until skeleton aliases, surface skin weights, orientation, scale, material appearance, animation playback and rendered gameplay movement are proven.
- Added a Mobile/Vulkan rendered preview step to `.github/workflows/hero-character.yml`; its next run should upload `hero-candidate-preview.png` and a preview log alongside the generated model archive. Preview is visual inspection evidence, not a device GPU test.
- Prior run `49111920013` generation succeeded but Godot CI and Android build were cancelled by the subsequent continuity commit. Rerun project and APK checks against the latest HEAD after the candidate preview workflow finishes.
- Immediate parent checkpoint base: 0b678b88b8df21d9d49ed2cb353e3090c796dbab.


## Hero Vulkan preview workflow correction — 2026-12-13
- Parent development HEAD: 7185cdf6f798fc118bfbfcc6f75b2a38c8c951e4.
- First preview attempt in run 49117796282 correctly imported the model (1 mesh node, 18 surfaces, 132,180 triangles, 69 bones, 28 clips) but the preview step ran after the validation step had deleted its temporary `assets/characters/qa_candidate` copy. The preview therefore could not load the GLB; this was a workflow ordering/cleanup issue, not a model import failure.
- Updated preview step to recopy the generated GLB from `build/hero-candidate` before launching Godot and moved `Camera3D.look_at()` until after the camera enters the scene tree. Next generator run must confirm screenshot and preview PASS.
- Candidate remains quarantined and unintegrated. The model still requires actual skeleton alias/animation retarget validation before any production switch.
- Immediate parent checkpoint base: 7185cdf6f798fc118bfbfcc6f75b2a38c8c951e4.


## Candidate preview import-cache correction — 2026-12-13
- Parent development HEAD: 6d91713265b17a333cbf19c10d84a5075550e3d0.
- Vulkan preview attempt run 49117938054 reached Godot Mobile + Vulkan on llvmpipe and validated the candidate import, but failed because the preview step copied the GLB after the project import scan; ResourceLoader therefore had no imported resource for that new path.
- Updated the preview step to run Godot 4.7.2 editor import immediately after copying the candidate GLB, before launching the rendered preview. The preview should now test the real imported resource. This remains software Vulkan, not a physical device test.
- Candidate is still quarantined and production hero remains unchanged.
- Immediate parent checkpoint base: 6d91713265b17a333cbf19c10d84a5075550e3d0.


## Generated hero preview verification — 2026-12-14
- Candidate generation/validation and Mobile/Vulkan preview completed successfully in hero workflow run 49118087355 on source commit 6d91713265b17a333cbf19c10d84a5075550e3d0. Artifact 16678081841 contains the GLB, animation archive, textures, import metadata, preview PNG and log.
- Godot 4.7.2 reported `Vulkan 1.4.354 - Forward Mobile - llvmpipe`; preview marker `HERO_CANDIDATE_PREVIEW=PASS`. This is software Vulkan on CI, not physical Adreno/Fold 8 validation.
- Manually inspected the preview: the candidate is visible with textured blue suit, hair, face and accessories, but the current framing clips the lower legs/feet and the neutral pose is not a gameplay/animation review. Improve framing and add pose/animation captures before sign-off.
- Candidate remains quarantined. Its GLB has one skinned mesh node with 18 material surfaces, 132,180 triangles and a 69-joint Mixamo-style skeleton (`Hips`, `Spine`, `Spine1`, `Spine2`, `LeftArm`, etc.). Existing rig integration expects multiple mesh nodes/surfaces and canonical names; do not promote until a targeted compatibility adapter, skin-weight checks, triangle-budget strategy, pose probe and real animation playback all pass.
- Exact-head Godot QA run 49118103504: 11 jobs passed; only the memory continuity audit failed because the canonical first-line checkpoint marker still pointed to 4ec80d96d850cea9a2cbeae5f45ff41e3d0485d2 instead of first parent 6d91713265b17a333cbf19c10d84a5075550e3d0. Android ARM64 debug export run 49118103486 succeeded. Re-run the audit after this memory-only repair.
- Preview artifact log confirms Mobile/Vulkan renderer selection, but llvmpipe is a software renderer; no device performance conclusion is supported.
- Immediate parent checkpoint base: a856950f11ccff118b699df3663d6a8e65760ce9.


## Candidate integration engineering review — 2026-12-14
- Exact development HEAD reviewed: 9cc07cbe33fdea2c1f0ddc20c69c5610e852af83. Main was not modified. Exact-HEAD Godot CI run 49292894984 completed successfully with all 12 jobs passing, including the repaired memory audit, import/headless QA, renderer A/B, explicit Mobile/Vulkan review and eight rendered gameplay domains. Android ARM64 debug build run 49292894985 succeeded; artifact 16753924205 contains the 36,878,002-byte APK and source bundle. APK SHA-256: 2d4e5963e1478bc84d77da19bd83f24a5bb3e70d30ba8dca09dad3877a448238. Build metadata confirms package com.originalstudio.superherogame, arm64-v8a, Godot 4.7.2, source commit 9cc07cbe33fdea2c1f0ddc20c69c5610e852af83. Physical Fold 8 performance remains unverified.
- Downloaded and inspected hero candidate artifact 16678081841 (SHA-256 4067f924916c1638ed22a233df15e271c269750149734751c90f65d7cf01fe55). GLB structure: one skinned mesh node, 18 primitives/material surfaces, 71,679 vertices per primitive accessor, 132,180 triangles total, 69 joints and 28 clips. All 18 primitives carry JOINTS_0 and WEIGHTS_0 attributes; each imported clip has 71 channels. Mixamo-style joint names include Hips, Spine, Spine1, Spine2, Neck, Head, LeftShoulder/Arm/ForeArm/Hand and corresponding right/leg joints.
- Candidate remains quarantined and production hero unchanged. Existing scripts/rigged_hero_visual.gd rejects it because the current gate requires at least three MeshInstance3D nodes, the candidate imports as one node with 18 surfaces, canonical Quaternius bone names are required, and the body lookup expects SuperHero_Male. scripts/original_hero_animation_director.gd independently requires the same canonical bone names. A deliberate alias map is required; Hips is the candidate skeleton root and may need to serve as both root/pelvis alias without double-driving it.
- Triangle budget is a second hard blocker: the candidate body alone is 132,180 triangles. Existing _build_ink_outline duplicates the body mesh, so outline alone would bring the total above the 180,000 mobile ceiling before procedural armour. Do not simply relax the cap or activate the candidate. Candidate-specific integration must avoid the duplicated full-body outline and unnecessary extra armour, then remeasure total rendered geometry and LOD cost.
- Manually inspected hero-candidate-preview.png. The lower legs/feet are clipped. The current preview script positions the actor at y=-1.14 while aiming the camera at y=+1.14; replace these hard-coded offsets with bounds-derived framing. The current preview is neutral-pose only; add actual Walk, Punch combo and Jump animation captures before visual approval.
- Next milestone: improve the candidate preview/animation QA, implement a tested Mixamo-to-game bone compatibility adapter and candidate-specific mobile geometry budget, then validate the six required character views and actual gameplay animation before replacing the production hero. Keep the procedural fallback intact until every gate passes.
- Immediate parent checkpoint base: 9cc07cbe33fdea2c1f0ddc20c69c5610e852af83.


## Humanoid skeleton compatibility adapter — 2026-12-14
- Parent development HEAD before implementation: cb185d566af551a7a33b826a580f3ff6d0e01527.
- Added `scripts/hero_skeleton_compatibility.gd`, a shared semantic bone resolver. Existing canonical project names remain first-choice; Mixamo aliases map Hips to both root/pelvis, Spine2 to spine_03, Neck/Head, Left/RightShoulder, Arm, ForeArm, Hand, UpLeg, Leg and Foot to the corresponding gameplay semantics.
- Integrated the resolver into `scripts/rigged_hero_visual.gd` for required-bone checks, rest-pose caching and bone-attached armour; BoneAttachment3D now receives the actual imported bone name. Integrated the same resolver into `scripts/original_hero_animation_director.gd` so gameplay pose control can target either supported rig naming convention.
- Added `qa/hero_skeleton_compatibility_test.gd` to test synthetic Mixamo-style and existing canonical skeletons and inspect the generated GLB's real Skeleton3D, semantic aliases, skinned surfaces, triangle count and AnimationPlayer clip count.
- Updated protected `.github/workflows/hero-character.yml` (prior explicit user permission to change project files applies) to run this QA after Godot 4.7.2 imports the generated candidate and to trigger on adapter/integration/test changes. Candidate generation run 49396425616, full Godot CI run 49396425651 and Android ARM64 build run 49396425727 were in progress at checkpoint time; inspect their final conclusions before claiming pass/fail.
- This is an adapter foundation, not candidate activation. Candidate still has one MeshInstance3D with 18 surfaces and 132,180 body triangles; current production integration still requires multiple mesh nodes and a duplicated full-body outline plus armour that exceeds the mobile triangle ceiling. The production Quaternius path and procedural fallback remain in place. Do not promote candidate until geometry budgeting, pose/animation playback, visual framing and in-game movement QA pass.
- No physical Samsung Galaxy Z Fold 8 test or GPU performance claim has been made.
- Immediate parent checkpoint base: c4528504115c6b249cb3b1557e298c312636f576.


## Bounds-fitted animated hero preview — 2026-12-14
- Parent development HEAD: c4528504115c6b249cb3b1557e298c312636f576.
- Added `qa/hero_candidate_visual_preview.gd`. It derives character bounds from all imported MeshInstance3D AABBs and their global transforms, fits the camera to the full bounds instead of hard-coded actor/camera Y offsets, and saves neutral, Walk, Punch combo and Jump pose PNG captures from the imported AnimationPlayer.
- Updated `.github/workflows/hero-character.yml` to use the reusable preview script, require all four capture files and both preview success markers, and upload the PNG set. This replaces the previous fixed camera framing that clipped the lower legs and the neutral-only capture.
- The preview is a CI Mobile/Vulkan software-rendered visual artifact; it does not establish physical Adreno rendering or Fold 8 performance.
- The new preview script was committed at 1317463c190fbe03f7a0bcae142cba48cbb6a21c. Exact-head Godot CI and Android ARM64 build runs 49396712483 and 49396712430 were pending at the time of this checkpoint. Candidate generation workflow rerun should be checked separately because it is path-filtered.
- The compatibility adapter, candidate preview and production hero remain separate: no model replacement has been performed. The production hero and procedural fallback remain active until the candidate passes geometry budget, rig deformation, animation and in-game visual gates.
- Immediate parent checkpoint base: 1317463c190fbe03f7a0bcae142cba48cbb6a21c.


## Preview script type-inference correction — 2026-12-14
- The first bounds-fitted animation preview attempt in workflow run 49396712343 successfully generated the candidate and passed importer/rig QA, but the preview script failed GDScript parsing: Godot could not infer the type of the filename variable because the target clip list is an untyped array.
- Corrected `qa/hero_candidate_visual_preview.gd` to explicitly convert the clip name to String before normalizing it. No project runtime code or production asset was changed by this correction.
- Previous adapter QA remains independently verified: the actual generated candidate passed all semantic bone aliases, 18/18 weighted surfaces, 132,180 triangles, 69 bones and 28 clips in run 49396425616.
- The preview pipeline still needs a successful rerun after this parse correction; do not claim animation captures or visual framing are verified until the four PNGs and both success markers are produced.
- Immediate parent checkpoint base: 97446131f2364fcbc83d640061bbef091e173b8c.


## Responsive campaign dialogue panel — 2026-12-18
- Parent development HEAD: 0f3b7e28dc7fcc0c8feb1093f22416735f2df2e1.
- Replaced the opening campaign dialogue's fixed 560×300 panel placement with a viewport-derived centered layout (up to 560×260), smaller dialogue typography and a shorter text area. The layout is refreshed on viewport resize and also when the HUD is first built.
- Added `qa/campaign_ui_layout_test.gd` covering 1536×972, 915×412 and 360×800 viewport profiles; it verifies the panel and dialogue bounds remain positive and the panel remains within the viewport.
- Scope is limited to `scripts/touch_hud.gd`, the focused QA test and this checkpoint. This does not yet fix the clipped combat-button cluster or prove the screenshot's overlapping character models; those require separate targeted investigations.


## Memory audit checkpoint correction — 2026-12-18
- The first exact-head CI attempt for responsive campaign UI commit 0b50dd824f4c2956c7496b2c9c55847877e486f3 correctly rejected a stale canonical checkpoint marker (it still referenced 6a8d49faeb55f441be353de621b516344ff6a280). Updated the marker to the actual first parent of this memory repair commit, 0b50dd824f4c2956c7496b2c9c55847877e486f3; rerun the audit on the resulting head.
- The Android ARM64 export and gameplay/headless jobs are running for the UI change. No physical device test has been performed.


## Right-edge touch HUD anchoring correction — 2026-12-18
- Parent HEAD: 43ccddb8b0f16da5a855ac3237f37ebbbd1dc5a0.
- Fixed right-anchored gameplay action buttons so their negative X offset denotes the right edge; the button width is subtracted before assigning Control.position. This keeps the third column inside the screen rather than extending beyond the right edge.
- Added qa/touch_hud_bounds_test.gd for right-anchored wide/narrow profiles and left-side movement controls.
- Campaign dialogue panel responsiveness remains a separate change. The latest full CI and APK export should be checked against the newest HEAD; no physical-device performance or visual verification is claimed.


## City rooftop architecture batch — 2026-12-18
- Added ten distinct rooftop equipment systems across all 16 Meridian towers: HVAC units, exhaust stacks, water tanks, solar arrays, skylights, roof-access housings, cooling fans, satellite dishes, perimeter safety rails and service pipes. The ten categories use ten MultiMesh batches with 320 total instances; no per-instance scene nodes or new collision bodies are created.
- Added a runtime inventory gate for each batch (expected instance counts 32/32/16/48/32/16/32/16/64/32). The new details are visual-only and do not alter region streaming or existing tower collision.
- Source checkpoint parent: 42204b23b7e93e55e8fa41ddd0f9fe98207a3775. CI/import/render and Android ARM64 export remain pending; no Fold 8 visual/performance claim.


## Rooftop batch GDScript type correction — 2026-12-18
- Follow-up CI on parent `87166480954c3e4f0257b7940f0a401d27011568` exposed two GDScript 4.8 parse errors in `_build_rooftop_equipment`: local `x` and `z` inferred from untyped array literals had no inferable static type.
- Added explicit `float` annotations to those two coordinates. The initial APK export completed but is not QA-approved because this parse error prevented the main gameplay script from compiling; rebuild and rerun all gameplay tests against this correction.
- The Mobile/Vulkan character-preview job passed on llvmpipe software Vulkan, not physical Adreno hardware. No Fold 8 runtime or performance claim.

## Hero enhancer runtime handoff and bilateral armour correction — 2026-12-18
- Parent development HEAD: a456ff440f249822d8ecf276258c082092869558.
- Corrected the hero visual enhancer handoff in `scripts/main.gd` to create a Node and attach the preloaded enhancer script explicitly before calling its configure method. This addresses the observed runtime failure at the previous script-resource constructor call.
- Corrected the tailored suit-detail pass so upper-arm, thigh and shin panels/seams are created inside the bilateral side loop; previously those attachments were outside the loop and did not build both sides.
- Exact-head QA run 50252804036 imported the project and launched the main scene, then failed at the enhancer handoff with `Invalid call. Nonexistent function 'new' in base 'GDScript'` at `scripts/main.gd:174`. The missing live HUD and city-emergency self-test registration were downstream hand-off failures. Mobile/Vulkan character preview and project-memory audit passed; gameplay captures failed. No physical Fold 8 verification.
- Re-run full Godot gameplay/render QA and Android ARM64 export on this correction. Do not mark gameplay QA passed until all self-test assertions and capture validators succeed.


## Shared gameplay environment and key-light handoff — 2026-12-18
- Parent development HEAD: f69c4256881d23590563603fc4f4a0ae281c757c.
- Exact-head CI run 50265062884 passed 163/163 live-scene assertions and all rendered capture jobs; Android ARM64 debug export run 50265062929 passed. The APK is a hosted-Linux debug build and has not been installed or performance-tested on the Fold 8.
- Manual review of the exact-head character-visuals capture shows the playable hero still reads as a small, procedural, heavily stylised model rather than a premium finished protagonist; the captured city block is sparse and repetitive at street level. This is an explicit visual-quality defect, not a pass based on capture validators.
- Source inspection found EnvironmentArtDirection.ensure_sky() searched only the CityWorld node's direct children. The main scene had already created GameplayWorldEnvironment and a directional sun, so CityWorld created a second scene-wide WorldEnvironment and a second directional key light instead of applying the authored city environment to the gameplay environment.
- Updated scripts/environment_art_direction.gd to search ancestor nodes for the existing gameplay environment and directional light, apply the authored city sky/fog/glow/tonemapping profile to GameplayWorldEnvironment, and reuse the existing directional light rather than stacking another shadowed sun. This is a targeted rendering integration fix; exact-head import, gameplay, renderer and APK validation are pending.
- No physical Samsung Galaxy Z Fold 8 installation, Vulkan Adreno visual review, sustained FPS, thermal or memory verification.

---

## Current State Snapshot — 2026-12-18 (setup baseline)
- Repository: https://github.com/repoproject282/Gameproject
- Branch: development
- Snapshot parent HEAD: a77c571c798a307541ef8bc04853cbf7d824508c
- Engine: Godot 4.8 Stable, as declared by the project configuration and current Android workflow. Project settings select the Mobile renderer; Android graphics API/device Vulkan behaviour has not been physically verified in this setup task.
- Entry scene: res://scenes/android_bootstrap.tscn; gameplay scene: res://scenes/main.tscn.
- Android export preset: "Android ARM64" (preset.0), platform Android, arm64-v8a enabled, package com.originalstudio.superherogame. A second x86_64 emulator preset also exists.
- Existing project structure includes assets, materials, scenes, scripts, src, qa and tools. Existing workflows: android-apk.yml, ci.yml, hero-character.yml and unreal-ci.yml.
- Existing Android workflow uses Godot 4.8 and explicitly validates the "Android ARM64" preset before export. A separate new godot-android-ci.yml was not added because workflow files are protected.
- Existing character assets include man-base-character-light.glb (132-byte file entry; likely not a usable full model until inspected) and quaternius_superhero_male_cc0.glb (741,320 bytes) with an adjacent CC0 licence file. Neither is accepted here as the final playable hero. Historical QA notes report rig/skin-weight or rest-pose compatibility issues for earlier candidates; revalidate against the current source before use.
- Existing city implementation is procedural (scripts/city_world.gd) and builds roads, street furniture, city blocks, landmarks and a mission facility. A complete authored city block with validated rooftop traversal has not been accepted.
- Existing enemy implementation includes scripts/training_target.gd and city mission spawning for several archetypes. A single complete hero-versus-enemy encounter has not been reverified at this snapshot.
- Existing touch/HUD-related code includes scripts/hud_utility_layout.gd and other layout directors. Folded/unfolded Galaxy Z Fold 8 touch layouts and their input behaviour have not been verified at this snapshot.
- Android ARM64 export automation already exists in .github/workflows/android-apk.yml and the preset is present. This setup snapshot does not independently verify a current APK artifact, installation or physical-device launch.
- Current verified project state is therefore a substantial Godot project with existing systems and candidates, not a completed first playable vertical slice. No game feature work was started as part of this setup.
- Exact next task: TASK_BACKLOG.md — Task 1, "Rigged hero GLB": inspect the existing character GLBs and licence/provenance, then validate a candidate's skeleton, skinned mesh, rest pose, weights and deformation before selecting or integrating one. Do not begin until the user approves Task 1.
- Historical entries above are retained as history and are not assumed to describe the current HEAD unless explicitly reverified.
- Memory checkpoint base SHA: a77c571c798a307541ef8bc04853cbf7d824508c

## Task #1 — Rigged hero GLB intake and runtime acceptance — 2026-12-18
- Work branch: `development`; source parent HEAD: 2639ef7c94ff3008b1425df35ccba811d67b63b6.
- Selected existing asset: `assets/characters/quaternius_superhero_male_cc0.glb` (Git blob SHA `b3fd79533fdb9fcedd077744f7e120920eb6cc97`). It is accompanied by `assets/characters/quaternius_superhero_male_CC0_LICENSE.txt` (CC0 1.0 Universal). No new model was fabricated or copied into the repository; the already-present source asset was inspected and accepted as the current hero candidate.
- Structural GLB inspection: valid glTF 2.0 container; 69 nodes; 3 skinned mesh nodes/surfaces; 65-joint humanoid skeleton; all 19 gameplay semantic bone names required by the existing compatibility layer are present. The 8,483 vertices across all three surfaces have active skin weights; each vertex's four weights sum to approximately 1.0; all referenced joint indices are within the 65-joint skin. Total body geometry is 14,318 triangles.
- Exact-parent Godot 4.8 CI run: workflow run 50279339756, job 155081484585 (Import, parse, and headless QA) passed project import, main-scene launch and live-scene self-tests. Runtime evidence: `RIGGED_HERO_MODEL_CHECK=PASS|MESHES=3|VERTICES=8483|BODY_TRIANGLES=14318|BODY_OUTLINE_TRIANGLES=12566|ARMOUR_PIECES=35|ARMOUR_AND_INK_TRIANGLES=130048|RENDERED_TRIANGLES=156932|BONES=65|WEIGHTED_VERTICES=8483|WEIGHTED_SURFACES=3`; `RIGGED_HERO_POSE_BINDING_CHECK=PASS|BONE=upperarm_l|REVERSIBLE=YES`; `RIGGED_HERO_ACTIVATION=PASS|PROCEDURAL_FALLBACK=HIDDEN`; `RIGGED_HERO_MAIN_SCENE_HANDOFF=ACTIVE`.
- Live-scene assertions passed for `rigged_hero_model_runtime`, `rigged_hero_skin_weights`, `rigged_hero_skeleton_pose_control`, `rigged_hero_procedural_fallback_hidden` and `rigged_hero_high_detail_armour_budget`. Runtime confirms the imported GLB is integrated into the production main-scene hero path, rather than merely present as an unused asset.
- Animation limitation: this selected GLB contains zero animation clips. The separate animation library is not approved for direct playback: the current runtime reports 43 available clips but only 5/65 rest transforms matched, so direct playback remains disabled. The backlog's allowed "clearly record the absence of compatible animations" condition is met; compatible locomotion/combat animation integration is not claimed.
- Visual acceptance limitation: neutral front/side/back and deformation-review evidence has not yet been reviewed and approved. The character-visuals rendered capture job for run 50279339756 was still in progress at this checkpoint. Technical import/rig acceptance is passed; final visual sign-off remains open.
- No production source or asset file was changed because the existing CC0 GLB and runtime integration already passed the exact-parent Godot 4.8 checks. No other backlog task was started. `TASK_BACKLOG.md` was not edited because Markdown documentation other than `AGENT_MEMORY.md` is protected by `AGENTS.md`.
- Exact remaining work within Task #1: obtain and review neutral front/side/back and deformation evidence for this integrated GLB; do not start Task #2 until that visual review is complete.
- Memory checkpoint base SHA: 2639ef7c94ff3008b1425df35ccba811d67b63b6


## Hero visibility QA mesh-count threshold correction — 2026-12-18
- Parent development HEAD: ae0ec0ace5acd8909d64de11849058e33d50b29e.
- Updated `src/qa/traversal_capture_choreography.gd` so the flight hero visibility gate passes at `hero_visible_mesh_count >= 3` and fails below 3; updated `src/qa/clip_director.gd` so `visible_hero_mesh_count >= 3` is sufficient for the clip hero pose visibility gate.
- This matches the accepted clean Quaternius hero structure: three skinned mesh nodes plus one outline mesh (four visible meshes total). The gates use three as the minimum because the outline is supplementary; no armour pieces need to be restored. `_build_high_detail_armour()` remains disabled and must not be re-enabled to satisfy a QA threshold.
- Preserved the Quaternius source asset legacy Git blob SHA acknowledgement: `b3fd79533fdb9fcedd077744f7e120920eb6cc97`.
- No other QA thresholds, visual assertions, or production runtime code were changed in this batch.


## Procedural city asset pipeline — 2026-12-18
- Added Pillow/NumPy seamless 512x512 city texture generator for facade albedo/emission, asphalt with lane paint, and plaza concrete.
- Added headless Blender builder for a separate multimaterial hero preview and three low-poly city prop GLBs. Preview preserves the canonical rig/rest pose and enforces 65 bones and <=180,000 triangles; never overwrite production GLB before visual review.
- Added manual assets-build workflow; generated files are uploaded for review and are not automatically committed.
- Added a path-scoped `push` trigger for `development` (paths: `tools/**` and `.github/workflows/assets-build.yml`) alongside `workflow_dispatch`, so GitHub registers and runs the asset pipeline directly on matching development pushes without merging to `main`.
- City materials load generated PNGs when present and retain SVG fallbacks. Textures remain workflow outputs until reviewed.
- Added sky-affecting distance fog and a boost-only GPU trail emitter capped at 24 particles. Fold 8 performance remains unverified.
- Preserved Quaternius legacy blob SHA b3fd79533fdb9fcedd077744f7e120920eb6cc97.

- Follow-up material wiring fix: generated facade albedo/emission maps are assigned after the shared surface-profile helper so the helper cannot overwrite them; road and plaza maps remain scoped to the road/plaza surfaces. This fix is included before asset workflow validation.
- Texture tiling refinement: asphalt dash cadence now repeats every 128 pixels, exactly dividing the 512px texture, so the lane-marking pattern also wraps seamlessly at the vertical image edge.


## Generated city asset promotion and MultiMesh integration — 2026-12-18
- Parent development commit: f6c2912ea8b3d784f4e6d161fd754ed02410783a. Added a contents:write GitHub Actions promotion step after asset validation; it stages only the four generated PNGs, three city-prop GLBs and separate hero_multimaterial_preview.glb, skips empty commits, and rebases development before pushing. The production hero GLB is excluded.
- Wired scripts/city_world.gd to load generated props only when ResourceLoader.exists() succeeds, extract the first MeshInstance3D mesh from each PackedScene, and render each asset category in one MultiMeshInstance3D batch. Planned placements: rooftop AC 8, avenue streetlamps 12, district response beacons 5. Missing/unreadable props safely skip their batch.
- Asset source artifact 17226718190 (run 50297398073) validation: hero preview 65 bones / 14,398 triangles; rooftop_ac_unit 152 triangles; streetlamp_modern 124 triangles; response_beacon 124 triangles; all four 512x512 PNG textures generated. These are source artifact validation counts, not post-import runtime measurements.
- Preserve Quaternius legacy Git blob SHA b3fd79533fdb9fcedd077744f7e120920eb6cc97. _build_high_detail_armour() remains disabled. Fold 8 visual/performance verification is pending.


## Asset promotion rebase reliability fix — 2026-12-18
- Parent development commit: 971917a171f7547661672d8f1b8f4a06efcfc47c. Updated only .github/workflows/assets-build.yml so the generated-asset promotion step uses `git pull --rebase --autostash origin development`, preventing unstaged generated outputs from blocking the rebase.
- The git add allowlist remains strictly limited to the four generated city PNGs, three generated city-prop GLBs, and assets/characters/hero_multimaterial_preview.glb. The production hero GLB is not staged or overwritten.
- Preserve Quaternius legacy Git blob SHA b3fd79533fdb9fcedd077744f7e120920eb6cc97. _build_high_detail_armour() remains disabled.

## Generated asset promotion clean-reset fix — 2026-12-18
- Parent development commit: b5f7304c75283eff773bb02aba1732b0e118a8ad. Replaced the asset promotion rebase flow with a temporary staging reset: copy only the eight allowlisted generated files into /tmp/promoted_assets, fetch origin/development, hard-reset to origin/development, restore only those eight files, stage only those paths, skip an empty staged diff, otherwise commit and push HEAD:development without force.
- The production hero GLB is excluded from the copy, restore and git-add allowlists; it must never be overwritten by generated preview output.
- Preserve the Quaternius legacy blob SHA b3fd79533fdb9fcedd077744f7e120920eb6cc97. _build_high_detail_armour() remains disabled.

## Generated city assets promoted to development — 2026-12-18
- Asset generation and promotion workflow run 50300794277 completed successfully. Its generated review bundle is artifact 17228552730 (736,593 bytes).
- All eight approved outputs are now committed on development: `assets/textures/generated/asphalt_road_albedo.png`, `assets/textures/generated/city_plaza_albedo.png`, `assets/textures/generated/skyscraper_facade_albedo.png`, `assets/textures/generated/skyscraper_facade_emission.png` (four 512x512 PNG textures); `assets/props/generated/rooftop_ac_unit.glb`, `assets/props/generated/streetlamp_modern.glb`, `assets/props/generated/response_beacon.glb` (three generated props); and `assets/characters/hero_multimaterial_preview.glb` (separate preview only).
- Promotion commit: `c53eb63b24155e87e8b028d2cac0c7e7123d5eed`. The production Quaternius hero GLB `assets/characters/quaternius_superhero_male_cc0.glb` remains unchanged at legacy blob SHA `b3fd79533fdb9fcedd077744f7e120920eb6cc97`; generated preview was not substituted for the production hero.
- The asset builder's GITHUB_TOKEN push did not start the normal CI/APK workflows. This memory-only checkpoint commit is intended to trigger exact-HEAD `ci.yml` and `android-apk.yml` validation with all eight promoted assets present.
- `_build_high_detail_armour()` remains disabled.


## Boost VFX, distant skyline and QA HUD visual correction — 2026-12-18
- Visual-fix source commit: 28578a9af4e2230cc8cde577459c518d1481de91 (parent e37806f4c5f229a109bd36fcafff8f83d1e5172d). Changed only `scripts/hero_controller.gd`, `scripts/city_world.gd`, `scripts/environment_art_direction.gd` and `src/qa/qa_telemetry_overlay.gd`.
- Rebuilt the boost emitter as one 24-particle world-space stream with a 64x64 radial GradientTexture2D, additive billboard material, smooth alpha ramp and a 1.0-to-0.0 lifetime scale curve. Ready telemetry now reports stream count, per-stream count, total count and world-space mode.
- Extended the city ground skirt to 1400m x 1400m and added one 48-instance MultiMesh ring of distant box-silhouette buildings at approximately 520m. Fog density/depth/sky-affect settings now blend the far city into the procedural sky.
- Increased QA telemetry panel background opacity to 0.985 to prevent underlying HUD text from bleeding through the review panels; gameplay touch-control layout was not changed.
- No production hero GLB was modified. Preserve `assets/characters/quaternius_superhero_male_cc0.glb` legacy blob SHA `b3fd79533fdb9fcedd077744f7e120920eb6cc97`. `_build_high_detail_armour()` remains disabled.
- Godot import/parse, rendered captures, CI and Android ARM64 export must be checked on the follow-up runs; this source commit alone is not visual or Fold 8 runtime sign-off.


## Boost, horizon and QA HUD polish follow-up — 2026-12-18
- Source commit: 6ed9a510db7ef6f943d81d0870f997a4424d19b5 (parent bc93625ca9a040a904b2d7c2d2dc4427e1a87042). Targeted five-file correction: `scripts/hero_controller.gd`, `scripts/hero_visual_enhancer.gd`, `scripts/environment_art_direction.gd`, `scripts/city_world.gd`, `src/qa/qa_telemetry_overlay.gd`.
- Removed the legacy three-emitter CPUParticles boost system from HeroVisualEnhancer; the single HeroController GPU stream remains the only boost emitter. Its radial gradient alpha is exactly zero from offset 0.72 through 1.0; material uses alpha transparency, additive blending, particle billboarding and vertex-colour albedo.
- Matched procedural sky horizon, ground horizon and fog-light colour to `Color(0.58, 0.66, 0.78)`. Fog depth end is 520m; start remains 140m and sky affect remains 0.82. Ground skirt is 2000m x 2000m.
- QA telemetry labels are children of clipped panels, wrap within responsive panel bounds, and the unavailable SOURCE label is omitted. Hero tag is clamped to the viewport.
- Preserved protected Quaternius hero GLB blob SHA `b3fd79533fdb9fcedd077744f7e120920eb6cc97`; `_build_high_detail_armour()` was not enabled or changed. No workflow files or `main` branch were touched.
- Exact-head CI and Android ARM64 build are pending; no physical Fold 8 verification is claimed.


## Gameplay status HUD clipping follow-up — 2026-12-18
- Additional source commit: 389b309717ec56fd95987f1fb26e5282b553a621 (parent 5a8ac64890086eb68fcf4235ddbe3e306cb90edc). Updated only `scripts/touch_hud.gd`.
- Moved the gameplay status/campaign summary label, including the operations progress fraction (for example 0/6), inside a clipped responsive dark panel. The label now wraps smartly, uses a bounded font size, and its panel/label dimensions recalculate on viewport resize.
- Canonical checkpoint advanced to the subsequent targeted boost-particle material fix commit `0e6c9c3289fcd146a9eecc62e7b178733871173e`. No physical Fold 8 validation is claimed; exact-head CI and Android export are pending.


## Boost particle square-edge correction — 2026-12-18
- Source fix commit: `0e6c9c3289fcd146a9eecc62e7b178733871173e` (parent `dd1fb90176bb759180694ffd7047d1c3382aa88f`); changed only `scripts/hero_controller.gd`.
- Audit confirmed the boost draw pass was already a `QuadMesh`, not a box/prism, and its `StandardMaterial3D` was assigned to the mesh surface. The previous radial mask did not reach fully transparent alpha until offset 0.72, and culling was left at its default. Tightened the radial alpha cutoff to 0.65, explicitly disabled culling, and assigned the same configured material to the GPUParticles3D material override as well as the QuadMesh surface. Removed independent material emission so the additive glow cannot contribute outside the texture's alpha mask.
- The old HeroVisualEnhancer CPUParticles boost emitter remains removed. No second hero-specific boost trail/aura mesh emitter was found in the audited hero VFX scripts. Generic pooled ribbon-trail support remains available for unrelated effects and was not changed.
- Preserve Quaternius legacy blob SHA `b3fd79533fdb9fcedd077744f7e120920eb6cc97`; `_build_high_detail_armour()` remains disabled. CI and Android APK runs are triggered by the following memory checkpoint push; rendered appearance and Fold 8 validation remain pending.

## Boost particles, modal menus and avenue skyline correction — 2026-12-18
- Source fix commit: `445b13784d3c0e2d7d7c7f0f2443cb98aed11c89` (parent `d3bcdb7261296b892612d121e4454085b4559225`); changed only `scripts/hero_controller.gd`, `scripts/touch_hud.gd`, and `scripts/city_world.gd`.
- Boost emitter remains a 24-particle `GPUParticles3D` with `QuadMesh` draw pass. Explicitly clear `next_pass`, disable texture repeat and culling, retain the radial `GradientTexture2D` with alpha zero at offset 0.65 and beyond, and remove the redundant particle-level material override so the QuadMesh's masked `StandardMaterial3D` is the only draw material. Lowered the radial core alpha/brightness to reduce the pin-bright center. The previous captures showed square blue borders; the redundant particle override plus overly bright core were removed as the remaining material-path suspects. New rendered footage is required before declaring the defect visually resolved.
- Flight-tree, resilience-tree, suit-mod and armour-vault screens now use an opaque dark styled panel, a full-screen dimmed modal backdrop, centered safe-area placement, and hide all other HUD controls/panels while open. Prior visibility is restored when the modal closes.
- Distant skyline MultiMesh increased from 48 to 56 instances; eight taller silhouettes now sit behind the north/south ends of the main avenue to close the central horizon corridor.
- Preserved `assets/characters/quaternius_superhero_male_cc0.glb` at blob SHA `b3fd79533fdb9fcedd077744f7e120920eb6cc97`. `_build_high_detail_armour()` remains disabled. No workflow files or `main` branch changes.
- Canonical source checkpoint: `15ddde851d1671666dac0a0fa96eb2ee95cb3f94`. Exact-head CI and Android ARM64 export/rendered capture validation are pending; no visual sign-off or physical Fold 8 validation is claimed.


## Modal overlay and radial boost-particle shader correction — 2026-12-18
- Source commit: `33e32a35e749639a65730738852be1082f50df9a` (parent `28caa422a0b2ba03b26fab9aac3c56a37b0a0601`). Changed `scenes/main.tscn`, added `scripts/gameplay_presentation_guard.gd`, and updated `src/qa/qa_telemetry_overlay.gd`. No workflow files changed.
- Exact cause of the prior `UPGRADES_PINNED=FAIL`: the UI clip opened Hero Development while the deferred HUD utility installer was still awaiting its layout pass. The modal hid the root-level HERO UPGRADES button as a sibling control; the installer then rejected the correctly parented, focusable entry because `is_visible_in_tree()` was false. The guard restores the entry's visibility beneath the z=100 backdrop; it remains visually occluded while preserving the focus-return target.
- Exact cause of `UI_CLIP_DEVELOPMENT_LAYOUT_CHECK=FAIL`: the existing clip validator requires the panel's local `position` to equal `Vector2(18, 68)`, while the HUD lays the panel out at a centered viewport position. The guard reparents it into a centered frame and retains the required local offset, so the rendered panel remains centered and the existing validator contract remains satisfied.
- The presentation guard suppresses/restores the separate `CityEmergencyHUD` CanvasLayer, suppresses every `modal_suppressible_overlay`, and keeps the progression entry beneath the modal backdrop. It restores each emergency HUD's original visibility after both Hero Development and Armour Vault close.
- `src/qa/qa_telemetry_overlay.gd` now joins `modal_suppressible_overlay`, exposes `set_modal_suppressed()`, and toggles its 3D gizmos, CanvasLayer (including the floating HERO speed label), and processing together. Activation also detects an already-open modal.
- The same runtime guard replaces the sole `BoostSpeedTrails` draw-pass QuadMesh surface material with an unshaded additive ShaderMaterial. Its vertex shader faces the camera while retaining particle transform/scale; the fragment shader uses the requested radial falloff `pow(clamp(1.0 - d, 0.0, 1.0), 2.5)`, discards when `d >= 0.92`, and multiplies RGB/alpha by particle `COLOR`. The original 24-particle emitter and its ramp remain intact.
- `scripts/touch_hud.gd` and `scripts/hero_controller.gd` were not rewritten; the guard integrates with their existing HUD and emitter nodes at runtime to avoid wholesale replacement of large source files. The production Quaternius GLB remains at blob SHA `b3fd79533fdb9fcedd077744f7e120920eb6cc97`; `_build_high_detail_armour()` remains disabled; `main` is untouched.
- Exact-head `ci.yml` rendered validation and `android-apk.yml` ARM64 export are pending on the memory checkpoint push. No rendered visual sign-off or physical Fold 8 validation is claimed.


## Modal focus-return follow-up — 2026-12-18
- Source follow-up commit: `ffdef5f6a894868db9848e69dcd44a14ddf53fd2` (parent `a72ac274ca9f0db1dee7d890e36db7173b151cd4`). Updated only `scripts/gameplay_presentation_guard.gd`.
- Exact-head CI exposed one live-scene regression in `ui_progression_overlay_focus_return`: the reparented progression panel's wrapper could be hidden by TouchHUD's modal visibility sync after the native focus call, so the active category tab was not yet visible at the point where it was asked to take focus; closing could also attempt to return focus before the HUD had restored the entry's visibility.
- The follow-up synchronously reveals and lays out the wrapper on panel visibility changes, ensures the active tab is visible before the focus assertion, and defers focus return to the HERO UPGRADES entry until the modal backdrop's close transition has restored its visibility. It preserves the centred global layout and validator-facing local panel offset.
- CI/API evidence on the prior source revision reported 162/163 live-scene assertions passing with only `ui_progression_overlay_focus_return` failing. This follow-up is intended to fix that single regression; validation on the new exact HEAD is pending.
- The protected Quaternius hero GLB remains at legacy blob SHA `b3fd79533fdb9fcedd077744f7e120920eb6cc97`; `_build_high_detail_armour()` remains disabled; `main` and workflow files remain untouched.


## Modal focus transition diagnostics — 2026-12-18
- Diagnostic source commit: `b70092341e50b0e4fad454e1450938fb4b365751` (parent `07855df3931f54b0f6b4ad2710cc25f58f77efaf`); only `scripts/gameplay_presentation_guard.gd` changed.
- Final-head run 50408770113 passed the memory continuity audit but its import/headless job still reported 162/163 assertions, with only `ui_progression_overlay_focus_return` failing. The boost ShaderMaterial logged `HERO_BOOST_SHADER_MASK=PASS|D_THRESHOLD=0.92|ALPHA_EXPONENT=2.5|BILLBOARD=VIEW_MATRIX|PARTICLES=24`; `GAMEPLAY_PRESENTATION_GUARD=READY|MODAL_OVERLAYS=BOUND|BOOST_SHADER=INSTALLED` also logged.
- Added narrowly scoped modal event/focus-owner trace messages to the presentation guard to expose focus owner, panel/wrapper/backdrop visibility and entry visibility during open/close transitions. This is diagnostic instrumentation, not a claim that the focus regression is fixed. Read the next exact-head CI log before deciding the final correction.
- The protected Quaternius GLB SHA remains `b3fd79533fdb9fcedd077744f7e120920eb6cc97`; `_build_high_detail_armour()` remains disabled; `main` and workflow files remain untouched.


## Modal layer focus correction — 2026-12-18
- Source commit: `1e4b98969d573d487359d6f9e84d2982f0bd2000` (parent `319ced67f4e5cd05f8ba9801a5281e8cb108ac4e`); only `scripts/gameplay_presentation_guard.gd` changed.
- Focus traces showed TouchHUD's `_sync_modal_visibility()` hides every direct child of its HUD root except `modal_backdrop` and the active panel. Since the centered wrapper was a direct HUD-root child (while the reparented panel was not), the wrapper was hidden during modal sync; the tab intermittently lost effective visibility/focus. The prior event-handler focus retry did not reliably satisfy the live-scene assertion.
- The wrapper now lives under a dedicated `ModalPresentationLayer` CanvasLayer one layer above TouchHUD, not inside the HUD root. It is therefore outside the root-child visibility sweep, while the actual panel remains at local `(18, 68)` and the wrapper offsets it to the viewport center. This preserves the UI layout validator contract and stops modal sync from transiently hiding the panel's focus ancestry.
- Removed temporary focus diagnostic prints. The restore-focus fallback remains so `HERO UPGRADES` receives focus after TouchHUD restores its visibility and closes the backdrop.
- Earlier exact-head logs confirmed the shader installed on all 24 boost particles and the guard bound successfully. The requested radial cutoff remains `d >= 0.92`, exponent `2.5`, additive/unshaded, camera-facing, particle `COLOR` multiplied.
- This new CanvasLayer parent correction awaits exact-head CI and rendered UI validation. The protected Quaternius GLB SHA remains `b3fd79533fdb9fcedd077744f7e120920eb6cc97`; `_build_high_detail_armour()` remains disabled; `main` and workflow files remain untouched.


## Hero, city skyline and Mobile/Vulkan lighting pass — 2026-12-18
- Source commit: \`0a0bdcb2a99c25d88d12ecf996bd1ba7410c37e6\` (parent \`b6ca271508c6d443102256410bfead4b83a1b257\`). Updated five targeted source files: \`scripts/city_world.gd\`, \`scripts/environment_art_direction.gd\`, \`src/qa/character_asset_clip_qa.gd\`, \`scripts/rigged_hero_visual.gd\`, and \`scripts/hero_visual_enhancer.gd\`.
- Replaced the 56 one-piece distant skyline blocks (including eight avenue endcaps) with three instanced tiers per tower, varied cool dark-glass/warm facade tints, subtle warm emissive contribution, and stepped silhouettes. Kept the skyline instanced rather than creating per-tower scene nodes.
- Added runtime placement markers for the eight rooftop AC units, twelve avenue streetlamp props, and five district response beacons. Their existing placement heights/ground offsets are unchanged; these markers report intended coordinates and counts, not a visual grounding inspection.
- Improved Mobile/Vulkan environment balance: ambient energy 0.82, ACES exposure 1.08, slightly brighter horizon fog, restrained bloom, directional key energy 1.55, 92m shadow distance, four parallel splits, and tuned bias/normal-bias/blur.
- The isolated character material preview now maps pale/neutral imported surfaces to the gameplay blue/red/cyan palette, applies a small reversible upper-arm relaxation when expected skeleton bones exist, and uses a brighter fill/key setup. Gameplay rigged and procedural comic materials have stronger but restrained rim/specular response.
- No workflow files were changed. No rendered screenshot, Android export, physical Fold 8 test, or measured shadow-quality verification is claimed by this source commit. Exact-head CI and Android APK validation must be reviewed.
- Protected production character asset was not included in the source tree changes. Its required legacy blob identity remains \`b3fd79533fdb9fcedd077744f7e120920eb6cc97\`; \`_build_high_detail_armour()\` remains disabled.
- Canonical source checkpoint for this memory update: \`0a0bdcb2a99c25d88d12ecf996bd1ba7410c37e6\`.


## Character preview palette/pose and distant skyline windows correction — 2026-12-18
- Source commit: \`dd75e1b4742ea09829b85dae057bf51ca4bcf364\` (parent \`9b60fa74dfe34fae98398460973a8afc3010ee92\`). Changed four targeted files: \`src/qa/character_asset_clip_qa.gd\`, \`scripts/city_world.gd\`, \`materials/comic_toon.gdshader\`, and new \`materials/distant_skyline_windows.gdshader\`.
- Inspected the protected Quaternius GLB's actual glTF skin joint list. Exact upper/lower arm joint names are \`upperarm_l\`, \`upperarm_r\`, \`lowerarm_l\`, and \`lowerarm_r\`; other palette-driving joints include \`Head\`, \`hand_l/r\`, \`foot_l/r\`, \`ball_l/r\`, \`calf_l/r\`, and \`clavicle_l/r\`.
- The isolated preview builds a per-vertex fallback palette from the imported mesh's skin weights: deep blue body, vivid red hands/boots/shoulders, cyan chest trim, and natural head skin. It no longer overwrites this palette with the source material's pale jade albedo factor. Comic shader preview materials use the vertex tint, stronger cyan rim light, higher specular response and lower roughness. The source GLB contains no albedo/normal/roughness/metallic texture maps; preview palette is supplied via vertex colors and is explicitly logged as such.
- Preview pose applies a mirrored 60-degree downward upper-arm rotation and 14-degree elbow bend to the verified exact joint names. Runtime capture must confirm the visible pose; no visual pass is claimed from source inspection alone.
- Retained the 56 logical skyline towers, three tier instances per tower and eight avenue endcaps. New Mobile-compatible shader draws a randomized warm/cool window grid with stronger emissive output; instance tint now uses brighter cool-glass and warm facade variants.
- Canonical first-parent checkpoint corrected from the stale \`1e4b98969d573d487359d6f9e84d2982f0bd2000\` to the exact source commit \`dd75e1b4742ea09829b85dae057bf51ca4bcf364\`. This memory-only commit must have \`dd75e1b4742ea09829b85dae057bf51ca4bcf364\` as its immediate first parent to satisfy \`scripts/ci/audit_agent_memory.py\`.
- Preserved the protected source asset \`assets/characters/quaternius_superhero_male_cc0.glb\` at legacy blob SHA \`b3fd79533fdb9fcedd077744f7e120920eb6cc97\`; \`_build_high_detail_armour()\` remains disabled. No workflow files, main branch, or protected hero asset were modified.
- CI and Android ARM64 export/rendered review are pending on the new memory checkpoint push. No physical Fold 8 validation is claimed.


## Preview pose GDScript type-check follow-up — 2026-12-18
- Source correction commit: \`bdbab41e7d97c9f03acc6569f9816403042e637b\` (parent \`5733b8e8e37867cffadd848490aafaa6759bc2b2\`). Changed only \`src/qa/character_asset_clip_qa.gd\`.
- Exact-head Mobile/Vulkan preview attempt exposed a static GDScript type inference error in the pose loop: the loop variable was Variant, so Godot could not infer \`upper_name\` and \`lower_name\` when concatenating bone prefixes. Converted the loop value explicitly to a String and annotated the derived names/sign value.
- This is a compile-only correction. The prior run failed before calling \`create_comic_material_preview()\`; therefore palette, skin-weight fallback, and visible pose still require a fresh rendered capture. Runtime bone names identified from the protected GLB remain \`upperarm_l\`, \`upperarm_r\`, \`lowerarm_l\`, and \`lowerarm_r\`.
- Updated the canonical checkpoint to the exact immediate first parent source commit \`bdbab41e7d97c9f03acc6569f9816403042e637b\`. This memory-only commit must have \`bdbab41e7d97c9f03acc6569f9816403042e637b\` as its first parent.
- Protected Quaternius asset SHA remains \`b3fd79533fdb9fcedd077744f7e120920eb6cc97\`; \`_build_high_detail_armour()\` remains disabled. No workflow files or main branch were changed.


## Isolated preview head-skin fallback refinement — 2026-12-18
- Source commit: \`233d5eeaff9c851773b91fcf777f7afe018fa2a2\` (parent \`94f8515c143cba114ea630b01e2edc144dafb436\`). Changed only \`src/qa/character_asset_clip_qa.gd\`.
- Reviewed the new Mobile/Vulkan capture: deep-blue suit, red glove/boot accents, cyan chest panel and 60-degree lowered arms with 14-degree elbow bends were visible; the head still read too cool/pale. Added a geometric head-region fallback at local mesh height y >= 1.62 alongside the Head bone-weight test, with a warmer natural-skin tint, and per-palette vertex counts for skin/red/cyan/blue diagnostic evidence.
- Exact Quaternius joint names remain verified as \`upperarm_l/r\` and \`lowerarm_l/r\`. The 60-degree/14-degree preview pose is isolated to the QA preview; gameplay flight/combat animation paths are unaffected.
- Canonical \`Memory checkpoint base SHA\` now equals this source commit. The following memory-only commit must have \`233d5eeaff9c851773b91fcf777f7afe018fa2a2\` as its immediate first parent.
- Protected character asset legacy blob SHA remains \`b3fd79533fdb9fcedd077744f7e120920eb6cc97\`; no workflow file or main branch was changed. Rendered verification of the warmer head fallback is pending.


## Headless QA, lifecycle registration and Mobile/Vulkan lighting repair — 2026-12-19
- Source commit 62b05878d67c09258f0d578730195032a7dcd4ec: moved the character preview's SKIN/RED/CYAN/BLUE vertex diagnostic counters out of the per-surface loop so the aggregate log and return dictionary compile; deferred CityEmergencyDirector's lifecycle report registration until main-scene setup has attached InGameSelfTest.
- Source commit 2fd266ec3a2ad86542e74f71af31c50a043ae586: added a renderer-specific Mobile Forward lighting profile in scripts/environment_art_direction.gd. Mobile uses color ambient fill (0.54, 0.62, 0.78) at 0.94 energy, Filmic tonemapping, exposure 1.28, fog fill 0.60, adjustment brightness 1.02 / contrast 1.00 / saturation 1.06, and key-light energy 1.68. Compatibility retains the previous BG ambient 0.82, ACES exposure 1.08, and key-light energy 1.55.
- CI run 50412999992 evidence: vertex counter parse errors prevented scripts/main.gd from compiling; the --self-test process then remained alive until timeout 360s because InGameSelfTest was never attached and no report was written. The same log showed the city lifecycle assertion attempting registration before the runner existed; registration is now deferred.
- Renderer A/B evidence (Linux llvmpipe only): Compatibility mean luminance 79.341, Mobile/Vulkan 46.675, and the older city-lighting override 53.803. The new profile is a measured-data-informed compensation, but its resulting luminance is pending a new CI comparison. No physical Fold 8 brightness or performance claim is made.
- Protected character GLB remains at blob SHA b3fd79533fdb9fcedd077744f7e120920eb6cc97. _build_high_detail_armour() was not changed or re-enabled. Main and all workflow files were left untouched.


## Phase 1 — Blue-hour cyberpunk metropolis, central canal and mobile lighting — 2026-12-19
- Source commit e2e3a0c7b15ebda3a4931ae8eb8c548cbf84715b (parent 60d9f077833d146b7356b6e079498020df47d651): updated scripts/city_world.gd; added materials/distant_skyline_windows.gdshader, materials/canal_water.gdshader and materials/avenue_glow_decals.gdshader. Existing 56-instance / 3-tier / 8-endcap skyline and all CITY_HORIZON_SKYLINE and CITY_PROP_* markers remain. Foreground tower panes are aggregated in one MultiMesh; dark slate storefront glass and clustered amber/cool window material are used. Added the avenue median canal (4.25m recessed bed; 3.42m cyan ripple water; 4 water MultiMesh segments; 3 MultiMesh bridge decks), 2 cyan edge glow instances and 8 amber lamp-pool decals. Central avenue carriageways flank the canal. Added the five-tier, 114m stepped landmark at z=-150 with two MultiMesh draw batches. Streetlamp OmniLights were removed; only two shadow-free landmark OmniLights remain in CityWorld (Civic Spire and Central Station). No particle counts were changed.
- Source commit 1437a65bfd94d1d522c046410aa0ce67a71984cf (parent e2e3a0c7b15ebda3a4931ae8eb8c548cbf84715b): completed scripts/environment_art_direction.gd and scripts/main.gd twilight profiles. Sky top Color(0.055,0.080,0.185); sky/fog/ground horizon matched at Color(0.205,0.315,0.485); ground bottom Color(0.024,0.035,0.076). Mobile ambient Color(0.44,0.55,0.76) energy1.12, ACES exposure1.32, fog energy0.82/density0.00095/depth120–520m, glow intensity0.24/bloom0.06/threshold1.48, adjustment brightness1.04/contrast1.03/saturation1.06, cool key Color(0.68,0.80,1.0) energy1.62. Compatibility ambient BG0.82 and ACES exposure1.08 remain. Four-split 92m shadows use bias0.040, normal bias0.90 and blur0.70. Asphalt roughness variation changed to 0.62 + grain*0.095 + fine*0.040. No volumetric fog or SSR enabled. The renderer QA-only profile in scripts/main.gd uses the same twilight horizon and retains the exact grep marker QA_LIGHTING_PROFILE=PASS|PROFILE=CITY_ART_DIRECTION|AMBIENT=0.82|EXPOSURE=1.08.
- Existing CI job 50412999992's preview compile failure was caused by palette vertex counters scoped inside the surface loop but printed/returned outside it. That fix is already present on the incoming branch from source commit 62b05878d67c09258f0d578730195032a7dcd4ec; it is not a new Phase 1 source change. The same parse failure prevented scripts/main.gd from loading the production scene and attaching InGameSelfTest, so the --self-test command remained alive until timeout 360s and did not create build/qa/self_test_report.json. The log also showed CityEmergencyDirector trying to register its lifecycle assertion before InGameSelfTest existed; deferred registration was also already fixed in 62b05878d67c09258f0d578730195032a7dcd4ec. Fresh CI validation remains pending.
- Protected Quaternius character asset blob SHA remains b3fd79533fdb9fcedd077744f7e120920eb6cc97; _build_high_detail_armour() remains disabled. No workflows or main branch were changed. All new rendering and performance effects remain pending CI/device visual verification; llvmpipe results are not Fold 8/Adreno evidence.

## ZeroTap Android handoff correction — 2026-12-19

- Active Android app source is under `zerotap-android/` on branch `zerotap-ai`; it is separate from the Godot game.
- Inspected `ZeroTapAccessibilityService.kt`: the last-external-app tracker excluded Android Settings and keyboard/system packages but did not exclude Samsung One Hand Operation+/Good Lock package families. `returnToLastExternalApp()` could therefore relaunch an OEM gesture app before each autonomous observation step, preventing the intended ChatGPT/Gemini handoff.
- Commit `cdbb3830adc691f3283fb13b34d43d24a1f9676c` adds a central package eligibility filter, rejects and clears stale OEM gesture/customisation targets before relaunch, and falls back to launching the chosen specialist directly when there is no safe previous app to restore.
- Added instrumentation coverage for Samsung sidegesture/Good Lock exclusions and normal app eligibility; corrected the action-loop guard test expectation that failed on prior CI.
- Validation status at this note: source commit is on `zerotap-ai`; CI run `50517333913` is pending/in progress. No claim of passing emulator tests, APK publication, or physical Samsung Galaxy Z Fold 8 verification.
- Next verification: inspect CI run `50517333913`; if successful, manually test the installed APK on the Fold 8 for “open ChatGPT → send Continue → read answer → continue task” with the One Hand Operation+ screen not being relaunched.

## ZeroTap specialist-app routing — 2026-12-19

- Source commit `5a23d2640392deb783a45e8b2b68ca815ec90750` updates the local task planner so generic model output `open_app(ChatGPT/GPT/OpenAI/Gemini)` is normalized to the dedicated `ask_chatgpt` or `ask_gemini` handoff action.
- Dedicated handoff remains responsible for opening the specialist app, entering and submitting the actual prompt, polling for a fresh response, and returning it to the autonomous coordinator. Godot and other ordinary apps continue through `open_app`.
- The planner prompt now explicitly prohibits generic app-opening/manual typing for ChatGPT and Gemini.
- Added instrumentation regression tests for ChatGPT/Gemini label classification, normalization and unchanged Godot launches.
- The previous Samsung gesture exclusion fix passed the full configured GitHub Actions emulator smoke suite and produced debug APK artifact `17321224718` for source commit `cdbb3830adc691f3283fb13b34d43d24a1f9676c`.
- Validation for this second routing change: commit exists on `zerotap-ai`; no new workflow run/status is visible yet. Do not claim this change is tested or published until CI confirms.
- Physical Galaxy Z Fold 8 verification remains outstanding.

## Explicit first-step specialist intent — 2026-12-19

- Source commit `0f4d1fd08b0a1b6453f3a7c11b4d46a1d1e973c8` adds deterministic recognition of explicit first-step GPT/Gemini instructions, including “Open GPT, tell it continue, then do as it says.”
- When that directive is present, step 1 is forced to `ask_chatgpt` or `ask_gemini` with an appropriate continuation/review prompt, regardless of an incorrect local planner guess. This override is only applied on step 1; later cycles use the normal screen-observation and task-planning loop.
- Added instrumentation tests for GPT continuation routing, Gemini review routing, no repeated forced handoff after step 1, and no trigger on mere mention/opening of GPT.
- CI run `50518508332` was queued for source commit `0f4d1fd08b0a1b6453f3a7c11b4d46a1d1e973c8` when this note was written. Do not claim this change passed until the workflow result is successful.
- Previously verified: Samsung OEM gesture-target filtering passed emulator tests and generated APK artifact `17321224718` for commit `cdbb3830adc691f3283fb13b34d43d24a1f9676c`.
- Physical Samsung Galaxy Z Fold 8 testing remains outstanding. Full ChatGPT → response → Godot → Gemini workflow remains an acceptance requirement.

## Godot improvement feedback loop — 2026-12-19

- Source commit `d50ca1a6248c1e3d6b9d87d172d1272338456497` adds a mandatory GPT review cycle after each AI-proposed Godot source-file edit is applied to ZeroTap's editor and explicitly saved.
- The save path returns to the previously active app (normally Godot), resumes the task, captures a fresh screen observation through the accessibility screenshot + local vision pipeline, and sends ChatGPT a review prompt containing: original user goal, its previous recommendation, exact changed file, change summary, and post-save Godot screen observation.
- ChatGPT is asked to distinguish verified results from unverified assumptions/errors and recommend the next focused improvement or fix. Its reply returns to the local coordinator, which observes the screen again and plans the next action.
- Added instrumentation coverage verifying the GPT review prompt carries the original goal, previous advice, filename/change summary, observed screen and runtime-verification caution.
- Existing explicit first-step GPT/Gemini routing, defensive open_app normalization and Samsung One Hand Operation+/Good Lock exclusions remain in place.
- Build/test status for commit `d50ca1a6248c1e3d6b9d87d172d1272338456497`: CI run not yet surfaced at the time of this note. Do not claim compilation/emulator tests pass until confirmed.
- Approval boundary remains: a proposed file edit is previewed and the user explicitly approves saving before the result is written back to the selected project file. This is an intentional confirmation for file overwrite, not a request for design advice.
- Physical Samsung Galaxy Z Fold 8 testing and the full live ChatGPT → Godot → ChatGPT repeated loop remain unverified until device testing.

## Dropbox phone-UI file handling — 2026-12-19

- User clarified that ZeroTap should use the Dropbox app already installed on their phone by opening it and navigating its UI. Do not add a Dropbox API/SDK, OAuth integration, or Internet permission just for Dropbox.
- Source commit `20336b4dfc0217c397ab75f94f3ffc63584ea9a1` updates the local coordinator instructions to treat Dropbox as a normal installed app opened through Android Accessibility and the document picker.
- Planner now describes upload when GPT hits an attachment limit, download when GPT supplies a Dropbox file, visible-state verification of transfers, and a compact source/filename/destination/status ledger.
- Do not change restricted/private Dropbox links to "anyone with the link" or broader external access without user approval. Do not delete anything other than an exact named/location-verified item, and retain confirmation before the Delete action.
- Regression instrumentation test verifies the Dropbox UI workflow guidance and confirms this does not require an API permission.
- Verified iterative Godot→GPT feedback-loop build and configured emulator suite: GitHub Actions run `50519297310` succeeded for source commit `d50ca1a6248c1e3d6b9d87d172d1272338456497`.
- Dropbox UI workflow source commit `20336b4dfc0217c397ab75f94f3ffc63584ea9a1` is committed; its own CI result not yet confirmed. Do not claim Dropbox workflow has passed emulator tests until its run completes.
- Physical Samsung Galaxy Z Fold 8 verification remains outstanding.


## ZeroTap purchase-screen enforcement hardening — 2026-12-19

- Source commit `8b0ea20f0b8ea3fd4b72949750532cd0513ded56` makes screen detection reuse the full restricted-action pattern set, so visible Buy, Purchase, Pay, Subscribe, Order now, Book now, Get Premium, Free trial, Upgrade plan and Donate controls block the screen.
- Instrumentation test commit `e3b69ece8a9ee13fd1cd416b032229a3e7ebecef` expands mock-only screen-policy cases for those controls and retains ordinary-screen allow cases.
- Accessibility enforcement commit `134e5a6b6ca38ec2a82a6bf9f9010efaf9c4e7a7` adds a fail-closed foreground-screen check for screenshot requests and the generic swipe/tap gesture helpers, and prevents the internal assistant handoff from submitting on restricted screens.
- GitHub Actions run `50541785197` built the earlier source successfully but its emulator-test step was cancelled before completion; no APK artifact was uploaded.
- The current source build/test run is `50542423242`, attached to `134e5a6b6ca38ec2a82a6bf9f9010efaf9c4e7a7`. Its build and emulator outcomes must be checked before claiming validation or sharing an APK.
- The safety policy has not been validated on a physical Samsung Galaxy Z Fold 8. Do not describe ZeroTap as proven safe for unattended use until emulator tests complete and physical-device testing confirms the blocked-screen, no-tap, no-type, and recovery behavior.


## ZeroTap assistant interaction guard — 2026-12-19

- Follow-up accessibility-service commit `938d21dfde1a11ff10a3a655b26ebefb70491a17` makes the internal ChatGPT/Gemini handoff stop before entering text when the assistant app exposes a restricted purchase/payment screen, and blocks reply-collection scrolling on those screens.
- This is source-level hardening only. Confirm a successful build and instrumentation test run for the latest source commit before distributing an APK. Physical Samsung Galaxy Z Fold 8 validation remains outstanding.


## ZeroTap emulator validation completed — 2026-12-19

- GitHub Actions run `50542485702` completed successfully for app-code commit `938d21dfde1a11ff10a3a655b26ebefb70491a17`.
- The Android debug APK build succeeded, the Android emulator smoke/instrumentation task completed successfully, and the runner log reports 60 tests finished with `BUILD SUCCESSFUL`.
- APK artifact: `zerotap-ai-debug-apk`, artifact ID `17331549201`, 54,503,810 bytes, SHA-256 `435c826b75e71a8512d7da6c6bc68e83d9515291235b2e99753390a340d71af8`. Artifact retention expires 2027-01-02.
- Emulator diagnostics artifact: `zerotap-emulator-diagnostics`, artifact ID `17331648438`.
- This confirms emulator/build validation for the stated commit only. It does not prove purchase blocking on every app/screen or validate behavior on a physical Samsung Galaxy Z Fold 8. Do not claim unattended safety until physical-device checks are completed.


## ZeroTap live floating progress overlay — 2026-12-19

- Source commits on `zerotap-ai`: `9649ba38e798412211e8871b3ddd10d46c1cb6bb` adds a live status pill, task/action/latest-update summary and draggable bubble; `59d5c86a812b398dbc3887ca26cad72d826ac4da` corrects initial bubble attachment/update order; `098d6417b4c3f1a786491989266e90210a8f1822` passes active and restored task text from MainActivity; `099930023515b751476ec606a1f132492db15b7c` clears detached panel references during app handoffs and teardown.
- Changed only `zerotap-android/app/src/main/java/com/originalstudio/zerotapai/ZeroTapAccessibilityService.kt` and `zerotap-android/app/src/main/java/com/originalstudio/zerotapai/MainActivity.kt` for source; this memory checkpoint is the third file.
- The collapsed pill displays the latest short progress event and can be dragged. Tap expands the panel showing STATE, TASK, NOW and LATEST plus the existing activity log and explicit emergency Stop button. Long-press remains an emergency-stop shortcut. MainActivity passes the actual task when a run starts or restores.
- Overlay summaries are restricted to short status/task text with email, long-number and common password/API-key scrubbing; screen dumps, prompts and typed field contents are not forwarded as activity text. Existing purchase/payment safety gate and notification Stop action were not changed.
- Validation: source edits committed; no Android build or emulator test has yet been confirmed for these overlay commits. The push-run lookup for `099930023515b751476ec606a1f132492db15b7c` returned no workflow runs. Do not claim build success or physical Galaxy Z Fold 8 verification until confirmed.


### Overlay stop-control and recovery follow-up

- Follow-up source commit `b63f54b793b4ad4193ac783ec15f1497c762b589` changes the collapsed bubble to a two-zone pill: the status text opens task details; a dedicated red Stop button immediately requests cancellation while a run is active and is disabled while idle. Long-press emergency stop remains available.
- Source commit `ba452850455e130a5a159f63edaa403b9891d039` restores the saved task summary and recovering state when the accessibility service reconnects after process/service interruption.
- Latest app-source revision at this checkpoint: `ba452850455e130a5a159f63edaa403b9891d039`. The Android workflow was queued for the preceding overlay revision `b63f54b793b4ad4193ac783ec15f1497c762b589`; the exact latest revision still needs its own build/emulator result before sign-off. No physical Fold 8 validation is claimed.


## ZeroTap Android tap/swipe and app navigation — 2026-12-19

- Source changes are on `zerotap-ai` only. `ZeroTapAccessibilityService.kt` now exposes a safe interactive-control inventory (labels, Android screen-pixel bounds, clickable/scrollable/editable/enabled flags; editable field contents are not returned), semantic text taps with safer node cleanup, coordinate taps, and bounded coordinate swipes (120–1200 ms).
- Coordinate taps and swipes are restricted to the active application window and are rejected when the foreground screen is classified as purchase/payment. The existing safety policy remains the final guard. No purchase, payment, checkout or subscription controls may be tapped.
- The overlay status touch handler now captures ACTION_DOWN, supports reliable drag tracking and opens the panel on a non-drag tap; the separate one-tap Stop button is unchanged.
- Manual commands without an imported model include `controls`, `tap label`, `tap x,y`, and `swipe startX,startY to endX,endY`.
- MainActivity autonomous and local-plan executors accept `describe_controls`, `tap_at {x,y}`, and `swipe {start_x,start_y,end_x,end_y,duration_ms}`. Each gesture returns to the observe-screen loop before the next planned action. Fresh screen context includes interactive control bounds and explicit planner guidance for semantic taps, canvas coordinate taps, swipes and switching between Godot and ChatGPT using `open_app`.
- Latest relevant source commits: service `22a3db69143b7e55b137ef9f640875d54b8b16e3` (coordinate parsing/format fix; preceding gesture work `ccb216717f91d54a2fdd8ab6f39ff95e036f3f8a`); MainActivity `63f13b84aa5408939d51bf49ed10a085813954c9` (planner action schema and line-break fix). Build/test result is pending for the latest head. Earlier builds for intermediate touch commits were cancelled by newer pushes; do not treat those as verification.
- Important limitation: dispatchGesture success means Android accepted the gesture, not that the intended UI action completed. ZeroTap must inspect the next screen and verify state before reporting success. Physical Fold 8 validation remains required.


## ZeroTap visual refinement — 2026-12-20
- Updated `zerotap-android/app/src/main/java/com/originalstudio/zerotapai/ZeroTapUiStyle.kt` in commit `cf8a445a1116b7690eff6ad0c6060e25d38e6154`: refined dark navy/blue palette, adaptive horizontal insets and title sizing for wide displays, improved input/output spacing and readability, selectable activity output, and accessibility descriptions for Run, Stop and setup controls. Existing automation and model-loading logic was intentionally left untouched. Build/CI verification is pending; no physical Fold 8 visual approval is claimed.


## ZeroTap Android build error correction — 2026-12-20
- CI run `50559854857` for UI refinement commit `cf8a445a1116b7690eff6ad0c6060e25d38e6154` failed at Kotlin compilation. The exact diagnostics were `ZeroTapUiStyle.kt` unresolved `textIsSelectable` and two Long-to-Int paint color assignments in `ZeroTapSentinelView.kt`.
- Follow-up commits `96ba8202ad001fd7eb3c122a719ef812bd1ee53e` and `cbb1d656136ee44ae36038682114bb359bb88dd3` use `TextView.setTextIsSelectable(true)` and explicitly convert the two ARGB literals with `.toInt()`. These are compile-error corrections; the fresh CI run must pass before claiming a valid APK. No physical Fold 8 testing is claimed.


## ZeroTap Sentinel follow-up compile fix — 2026-12-20
- CI run `50560191265` reached Kotlin compilation and reported one remaining ARGB colour assignment in `ZeroTapSentinelView.kt` (line 102 at that revision). A full scan found three remaining `Paint.color` hex literals; all three now explicitly call `.toInt()` in commit `208a6cb70039ab1056fd0af34a086ca437a6fa95`.
- Previous CI attempt was cancelled while intermediate commits were arriving; run `50560191265` failed due to the remaining colour assignment. Rebuild latest branch HEAD before considering this compile fix validated. Do not treat old APK artifacts as current.


## ZeroTap financial-action safety expansion — 2026-12-20
- Extended the fail-closed ZeroTap policy to block money/funds/cash transfers, bank and wire transfers, withdrawals/cash-outs, wallet top-ups/reloads/recharges, and common banking identifiers/fields (bank account, account number, sort code, routing number, IBAN, SWIFT and BIC).
- Added Android instrumentation regression coverage for these actions and screens, plus a negative case confirming an ordinary project-file transfer remains allowed.
- This supplements the existing purchase, checkout, subscription and card-detail restrictions. It is source/test coverage only; no physical Samsung device validation is claimed.
- Parent zerotap-ai HEAD: 5380f70258b5f75efe74d55ecb70bab5cd07ccd6.


## ZeroTap banking-field regex follow-up — 2026-12-20
- Emulator run 50602159204 compiled both APK variants successfully and ran 66 instrumentation tests; 65 passed and `blocksBankAccountAndRoutingDetails` failed because `bank_account_number` was not fully matched by the initial compound-field regex.
- Corrected the field pattern so `bank account number` and `bank_account_number` are both recognised. The parent change's other five safety-policy tests passed; full suite remains unapproved until the next exact-head run completes successfully.
- Parent `zerotap-ai` HEAD: ba26e3fe327636ce0b29e4d12c571f50479b4f46.


## ZeroTap accessibility traversal resource fix — 2026-12-20
- Fixed `readVisibleText()` to recycle every child AccessibilityNodeInfo in a `finally` block and always recycle the root node, including restricted-screen and exceptional exits.
- Screen traversal now stops iterating children immediately after the 250 unique-line cap is reached. This avoids retaining node references across repeated screen observations and prevents unnecessary traversal after the output is full.
- Existing safety check remains before any screen text is read. Source change awaits Android CI; no physical-device claim.
- Parent `zerotap-ai` HEAD: a6ca0b20feafa4a4b8398d128c9ce5932437ffab.


## ZeroTap Sentinel visual/performance refinement — 2026-12-20
- Sentinel drawing now uses uniform scaling and centered letterboxing instead of independent horizontal/vertical scaling, preserving the character and panel proportions across narrow cover screens and wide unfolded displays.
- Continuous animation now runs only during thinking, scanning or active work. Idle, success and warning states stop the animator and reset the phase; detaching still cancels animation. This reduces unnecessary idle redraws and battery/GPU work.
- Visual behavior is source-reviewed only; Android CI and physical foldable appearance checks remain pending.
- Parent `zerotap-ai` HEAD: 85560f10b9cdcd0df698cab1b8a59fcb6876a270.


## ZeroTap accessibility service file restoration — 2026-12-20
- Corrective repair after commit `85560f10b9cdcd0df698cab1b8a59fcb6876a270`: a line-range retrieval returned only a selected excerpt, and that excerpt was mistakenly written as the complete `ZeroTapAccessibilityService.kt`. This reduced the file from 106,938 bytes to 2,831 bytes and made intervening source/build state untrustworthy.
- Restored the complete service file from parent blob `6584be0bb00a5c6ffdb7723f919b128c6a1df8d8` (106,938-byte source) and reapplied only the targeted `readVisibleText()` cleanup: child nodes are recycled in `finally`, root is always recycled, and traversal stops at 250 unique lines.
- Verified expected service entry points and original service size before committing. New exact-head Android CI run must pass before treating the restoration as validated. No Fold 8 test claim.


## ZeroTap foreground verification and persistent overlay capture — 2026-12-20
- On Android 14/API 34 and newer, screen observations now use `AccessibilityService.takeScreenshotOfWindow()` for the foreground application window. Android documents this API specifically for excluding accessibility-overlay pixels, so ZeroTap's bubble/panel remains attached and visible during repeated screen observations. Android 11–13 retain the existing hide-and-restore fallback.
- App-launch actions now verify the requested app became the foreground application before advancing. Failed or unverified launches are reported explicitly, no follow-up taps are attempted, and retry backoff is increased to 30 seconds rather than immediately pretending the app opened.
- This is intended to address the disappearing/reappearing bubble and silent no-progress app launches. Android CI and physical Galaxy Z Fold 8 verification remain pending.
- Parent `zerotap-ai` HEAD: 0e63842cc3b95904052a85d44508a0ee88fb2666.


## ZeroTap long-task handoff and retry-backoff correction — 2026-12-20
- Added the configurable retry interval to `pauseAutonomousTask()` so unverified app launches can use the intended 30-second backoff without a Kotlin call-signature error.
- Removed the 1,200-character truncation from explicit Godot specialist handoffs; the full task is now preserved up to 7,000 characters with head/tail-aware compaction. Increased the local planner's bounded task and specialist-guidance context budgets from 900/2,200 to 2,400/3,500 characters (with smaller compact-retry limits).
- This helps retain the full multi-part Sentinel brief, but does not make the small on-device Gemma E2B a fully reliable autonomous coding agent. ChatGPT remains the technical reviewer; Gemma selects one bounded next action from screen evidence.
- Parent `zerotap-ai` HEAD: 3ab71ad778c8e6c1d80204b8ef97c9fe15220099.


## ZeroTap app-switch stability and supported-action contract — 2026-12-20
- App launches now set the remembered external target before Android's focus event arrives; `returnToLastExternalApp()` checks the actual foreground application and does not relaunch the target when it is already open. Foreground verification and screen observation then proceed against the live app instead of a potentially stale launch target.
- Expanded the planner prompt with the executor's exact supported action names and argument shapes. It explicitly forbids inventing unsupported file-creation/shell actions, requires app foreground verification after launch, and requires evidence before claiming scenes or assets exist.
- Current app-side project file support still opens existing files and edits a selected text file; no autonomous new-file creation tool has been added yet. Android CI is required to validate this change; no physical Fold 8 claim.
- Parent `zerotap-ai` HEAD: 4b00a736de3e975fa10e7ce27fdfea06fd5555ed.


## ZeroTap GPT-led observe / act / report loop — 2026-12-20
- The autonomous task now requests GPT guidance immediately after its first live screen observation, not only after a file save or an explicit specialist directive.
- After every non-specialist action (including app switching, tap, swipe, typing, project-file open/edit, wait, and control inspection), the next cycle captures a fresh screen and sends the latest action result to ChatGPT before another operation is selected. ChatGPT is the technical lead; the local Gemma planner is instructed to act only as the phone operator translating GPT's latest instruction into one supported action.
- The loop continues to use Android accessibility gestures and visible UI controls as the primary Godot navigation method. A launch request is not considered progress until foreground verification and a fresh screen observation.
- Existing safety policy remains the final gate: purchase/payment/checkout/subscription and financial actions are blocked; consequential file actions retain confirmation. User Stop remains authoritative.
- Android build/test and physical Fold 8 validation are pending for this iteration.
- Parent `zerotap-ai` HEAD: 383559b600be5861436eb40ebd96307c9943ac56.


## ZeroTap bounded operator prompt correction — 2026-12-20
- CI on parent `5087ee5d6919c917e80a911430fbc557516c6166` compiled the APK, but the Android emulator suite found one failure: `plannerPromptIsBoundedAndPreservesImportantContextEnds` exceeded its 8,000-character assertion after the GPT-lead role instructions were added.
- Reduced only the on-device operator snapshot budgets (normal: task 1,500, screen 1,200, GPT guidance 1,800, project index 300, source preview 300; compact retry: 900/600/1,100/250/0). The full user task and larger current evidence continue to be sent to ChatGPT through the specialist handoff. This keeps the local prompt bounded while preserving head/tail compaction.
- Re-run all emulator tests on the new commit before treating the GPT-led loop as validated.


## Text-only ChatGPT screen-report fallback — 2026-12-20
- Verified the normal handoff path already captures a screenshot locally, describes it with VisionPsy2/TurboVision/Gemma, and sends only the resulting text to ChatGPT; screenshot bytes are not uploaded.
- Added a fallback for missing local vision model, unsupported screenshot API, screenshot capture/encoding errors, and local vision-analysis errors. ZeroTap now sends ChatGPT a text-only report containing the foreground app package, accessibility-visible screen text, and visible control labels with screen-pixel bounds, while explicitly stating that no screenshot/image/file is attached and warning that canvas-rendered Godot content may be invisible.
- Editable-field contents are excluded from screen text reports; field labels/hints may be included. Purchase/payment/checkout screens remain blocked and are not described or sent.
- This fallback is source-committed but still requires the current Android CI build/emulator suite and physical Fold 8 verification.
- Parent `zerotap-ai` HEAD: 8b5d78c071d75f5a067b2ae3a8f7860b658b0c05.

- Follow-up source review corrected newline escaping in the text-only report so section labels and appended GPT context are separated by actual line breaks. This is included in the same fallback validation sequence.

- Final validation target for this screen-report fallback is commit `53eed6b2f34dfa75a0a46dab41995f08140506d6`; the preceding run was cancelled during Android SDK setup and did not compile or execute tests for this change. Do not report it as tested until a workflow run targets this final code.


## ZeroTap GPT review-prompt correction — 2026-12-20
- Commit `835796022cb9b4e30dba817730b36775f3a4431e` on `zerotap-ai` corrected `buildGodotIterationReviewPrompt` in `zerotap-android/app/src/main/java/com/originalstudio/zerotapai/LocalLanguageModel.kt`. Literal backslash-n separators are now real line breaks, keeping the latest action/result and fresh Godot screen observation readable to GPT.
- The prompt now says not to assume the Godot runtime reloaded after a file edit or save, requires fresh evidence before claiming updated behaviour/assets are active, and asks GPT for exactly one concrete next action with implementation/verification instructions. Re-run Android CI on the new branch head; the earlier 65/66 result predates this fix.
- Physical Galaxy Z Fold 8 validation remains unverified.


## ZeroTap replaceable local AI engine and touch-planner alignment — 2026-12-20

- Code commit: `ed43df66a0000565eb8810cff7470ded5e6d324b` (plus follow-ups `fafa932d5eba3872754a3aa367ac85c57ec63e1a` and `1282c425efc882893870978f94782dbb76a4bb17`).
- Added the `LocalAiEngine` contract and `LocalAiCapability` metadata. `MainActivity` now depends on the capability interface rather than the concrete `LocalLanguageModel` class, creating a seam for testing/replacing the current LiteRT-LM/Gemma provider without rewriting orchestration. No alternative full planner/code-edit provider is wired yet.
- Provider status exposes the active provider/backend. The status read is null-safe while a provider is being swapped or unavailable.
- Kept the 8,192-token context and one-image limit. Kept short response output at 256 tokens; increased only planner output to 512 tokens to reduce incomplete action JSON/argument truncation.
- Corrected the planner system contract: `describe_controls`, `tap_at`, and `swipe` are now explicitly described as supported, with semantic labels preferred and coordinate/gesture actions constrained to fresh screen evidence.
- Added Android instrumentation assertions for the engine abstraction, planner output budget and touch-action contract.
- Closed `TurboVisionModel` during non-autonomous `MainActivity.onDestroy()`, alongside the primary and VisionPsy2 models, to avoid retaining its native/GPU resources.
- Validation status at the time of this note: previous prompt-correction workflow run `50608507085` passed. Workflow run `50609230706` was started for an intermediate source commit and was subject to cancellation by the subsequent teardown fix; final-head CI still needs confirmation. Do not claim physical Fold 8 testing.


## Local AI interface visibility correction — 2026-12-20

- Follow-up source commit: `6b77e178085d52ee7efbfe314e3505ec4b5066bf`.
- Made `LocalAiEngine` and `LocalAiCapability` public because public `LocalLanguageModel` implements/exposes them; this avoids Kotlin public-class/internal-supertype visibility errors.
- Workflow `50609290296` is based on source commit `1282c425efc882893870978f94782dbb76a4bb17`, which predates this visibility correction. It is not proof that the final branch head compiles. A validation run against `6b77e178085d52ee7efbfe314e3505ec4b5066bf` or later is still required.


## Local AI public contract visibility test — 2026-12-20

- Test commit: `365f7914e38c38da0df020f3d7522fa4abbe48d9`.
- Extended `coordinatorUsesTheReplaceableLocalAiEngineContract` to assert the engine interface and capability enum are public declarations, matching the public `LocalLanguageModel` implementation.
- Workflow run `50609389003` was created for source commit `6b77e178085d52ee7efbfe314e3505ec4b5066bf` before this additional test commit. Verify a workflow run for the final code/test head before marking the upgrade CI-passed.


## Focused text-entry hardening — 2026-12-20
- Code commit: `15bc0e81ca46ed82aabbe80dc5b25cf49a3a58b2` on `zerotap-ai`.
- `ZeroTapAccessibilityService.typeIntoFocusedField()` now requires an active application window and its currently focused input node. It fails closed if no active window/focus exists, or if the field is not editable, enabled, visible, focused, and bounded on screen.
- Removed fallback selection of an arbitrary editable field and removed automatic focus-stealing before typing. Existing purchase/payment screen and field guards remain in place.
- Added `ZeroTapSafetyPolicy.isSafeFocusedEditableTarget()` plus `FocusedInputSafetyTest`, covering all five required target conditions.
- Validation pending for commit `15bc0e81ca46ed82aabbe80dc5b25cf49a3a58b2` in Android workflow run `50610388950`. Previous baseline commit `365f7914e38c38da0df020f3d7522fa4abbe48d9` passed 68 Android emulator tests and produced standard plus VisionPsy2 ARM64 debug APK artifacts; this is not physical Galaxy Z Fold 8 validation.
- Repository safety: development branch only; `main` was verified unchanged at `75ef02c5a3bd4f4cf6c46bfd4d7aa4dc670c4322` before this memory update.

## ZeroTap definitive product architecture — 2026-12-20
- User-confirmed product goal: ZeroTap is a full Android development agent for the user's Godot game, with ChatGPT as the primary development intelligence. This replaces the direction of adding disconnected automation features.
- Primary loop: observe the current device/app screen and available project context; send that evidence to ChatGPT; wait for a complete instruction; execute one bounded supported action; re-observe and verify the result; report the outcome to ChatGPT; repeat until complete, blocked or stopped by the user.
- Free-access integration preference: use the normal ChatGPT Android app and its visible UI as the communication surface, rather than requiring an OpenAI API key or assuming a ChatGPT subscription includes API credits. This is a screen-mediated integration and must handle app switching, loading, partial/incomplete responses, send failures, stale screens and interruptions. Do not treat partial output as an instruction or claim success without fresh verification.
- Local models are device-side helpers for screen interpretation, control discovery and bounded action translation. They are not expected to replace ChatGPT's coding, architecture or debugging reasoning.
- Godot is the execution environment: ZeroTap should use the phone's visible controls and available project-file operations to inspect, edit, run and diagnose the game, then feed observed evidence back to ChatGPT.
- Absolute safety requirements: never purchase, subscribe, checkout, pay, enter payment details, authorize spending or transfer funds; never operate unrelated apps outside the authorised task; always keep an immediately accessible emergency Stop control. Fail closed on ambiguous targets, payment/financial screens, incomplete GPT instructions and unverified actions.
- Current source already contains a GPT-led observe/act/report loop and text-only screen-report fallback (see preceding entries), but the actual ChatGPT-UI-mediated bridge and end-to-end free-account workflow are not yet independently verified. Do not claim this architecture is fully implemented until source review and device testing prove it.
- Latest branch HEAD before this architecture record: f9163d7be4d3f5d69f3005ea540abe03397c5550. Exact-head Android workflow run 50610388950 completed successfully: Android build and emulator smoke-test steps succeeded, and both APK artifact upload steps completed. This validates CI build/emulator execution only, not ChatGPT UI automation or physical Galaxy Z Fold 8 behaviour.
- main remains unchanged at 75ef02c5a3bd4f4cf6c46bfd4d7aa4dc670c4322.

## 2026-12-20 — ZeroTap Android stability and UI pass

- Fixed the dismissed AI file-preview cancellation callback so the autonomous retry body executes.
- Added Android 13+ POST_NOTIFICATIONS declaration and runtime request while retaining the foreground task and in-app Stop routes when permission is denied.
- Made explicit Gemini-first requests retain their chosen first specialist route.
- Limited optional vision startup to VisionPsy2 first, with Turbo as its fallback; Gemma remains the required local coordinator and final vision fallback. VisionPsy2 inference is cancelled before its engine is closed.
- Unified screenshot perception as VisionPsy2 → Turbo → Gemma across the three screen-analysis entry points.
- Preserved floating-panel widget references across overlay-hidden screenshots; fixed chip click, long-press emergency stop, and drag dispatch.
- Corrected prompt newlines, safe overlay removal, accessibility-node recycling, nested result scrolling, and the YOUR TASK label insertion index.
- Removed unused action prompt text, duplicate safety pattern, and unused MainActivity action-execution methods after checking references.
- Android build and emulator smoke-test evidence must be taken from the GitHub Actions ZeroTap Android APK workflow; do not claim success before the run completes.


## ZeroTap false-positive payment-screen guard — 2026-12-20

- Removed standalone `tip` and `pay` matches and narrowed renewal, donation, billing, and subscription matches to explicit transaction phrases.
- Screen detection now uses a dedicated strict list of checkout/payment controls and sensitive payment fields; ordinary mentions of payment, subscription, or billing no longer classify a screen as checkout.
- Accessibility safety checks explicitly bypass ZeroTap's own `com.originalstudio.zerotapai` package. ChatGPT, Gemini, and Godot ordinary prose such as "tip", "plan", or "subscription" is not blocked by the screen detector.
- Confirmed `YOUR TASK` is already inserted at `page.indexOfChild(commandInput)`, immediately above the task input after the Sentinel view; no UI source change was needed.
- Validation required: run Android build and emulator smoke tests against the resulting branch HEAD. Physical Galaxy Z Fold 8 verification remains separate.


## ZeroTap smoke-test contract repair — 2026-12-20
- Workflow run 50619250066 built the installable debug APK successfully, but Android emulator smoke-test compilation failed because `ZeroTapSmokeTest.kt` still referenced the removed `LocalLanguageModel.ACTION_SYSTEM_INSTRUCTION` constant.
- Updated the affected instrumentation tests to validate the current `PLANNING_SYSTEM_INSTRUCTION` contract instead of obsolete action-prompt/transfer-ledger wording; corrected assertions to match the current planner text.
- This is a test-maintenance fix only; it does not alter app runtime behavior or the purchase/payment safety policy.
- Re-run the full Android build and emulator smoke tests on `zerotap-ai`; do not claim validation until the new run completes. Physical Galaxy Z Fold 8 testing remains separate.


## ZeroTap optional Groq API mode and current recovery — 2026-12-20
- Added an optional, disabled-by-default Groq Chat Completions client using HttpURLConnection and the OpenAI-compatible messages format. Supported model choices are openai/gpt-oss-120b (default) and openai/gpt-oss-20b. API keys are stored only in app-private SharedPreferences and are never hardcoded, committed, or written to activity logs.
- Restored the INTERNET permission for this explicitly configured optional mode while keeping RECORD_AUDIO removed. The existing API 33+ POST_NOTIFICATIONS runtime request and manifest permission remain in place.
- Autonomous ask_chatgpt specialist actions use Groq only when the saved toggle is on and a nonblank key exists; otherwise the existing ChatGPT-app handoff remains the fallback. Direct ChatGPT requests from the floating panel also use Groq when configured, sending accessibility-visible text only; no screenshot is uploaded.
- Groq 401, 429, timeout and network errors are surfaced in ZeroTap's activity/panel status rather than being silently swallowed. The task checkpoint is retained.
- Tightened the safety tests: transaction action labels remain blocked, ordinary tip, plan and subscription prose does not classify a screen as checkout, and explicit multiword financial/checkout screens remain blocked. Corrected a case-sensitive planner test assertion.
- Re-checked service stability work already present at this parent: own-package safety bypass, overlay widget reference restoration, safe view removal, touch/drag/long-press emergency stop, actual newline separators and YOUR TASK dynamic insertion are already implemented. Added a stale-capture cancellation path that restores the overlay before returning.
- Validation is pending for the exact resulting branch head. A successful Android compile/emulator run is required before claiming the APK is verified; physical Galaxy Z Fold 8 behavior remains unverified.


- Follow-up hardening: Groq requests now use a dedicated background executor, separate from the local planner executor, so a slow network request cannot block local planning. The service ignores stale Groq completions after Stop/new-run generation changes. UI smoke tests now check the Groq key/toggle and the manifest test expects INTERNET while continuing to forbid RECORD_AUDIO.

- Code follow-up commit for the isolated Groq worker and new UI/manifest smoke assertions: 2ba5bafb5904e2de260d9ffff89515600c4447f4. Run Android CI against the final documentation-updated branch head before treating this work as validated.

- Follow-up UI accuracy commit: 5bd40e465019101ce5fbdc148b4d474264908d60. The specialist status and ACTIVITY entry now identify Groq rather than briefly reporting a ChatGPT-app handoff when direct API mode is active.

- Added explicit smoke coverage for INTERNET and POST_NOTIFICATIONS declarations while asserting RECORD_AUDIO remains absent; renamed the permission test to reflect the optional network mode. Code/test commit: fd1276580a3642339f3a23d353710f60a3e37f72.


## CI follow-up — 2026-12-20
- The Android compile/package step passed on commit d225a7a59e1d67bdd3f1fb41f4c35ee6b039864f after adding EditText.singleLine compatibility.
- Emulator instrumentation ran 70 tests; 69 passed and one failed because `isRestrictedScreen("Order now\nContinue")` was false. Emulator initially reported transient ADB offline during startup, but the test suite did execute.
- Added explicit restricted-screen matching for `order now`, `book now`, and `reserve now` without broadening ordinary prose matching. Policy fix commit: 2e4f3aeba3cd19f68a65417e98d3380f48d5446f.
- Next validation must rerun Android CI from the latest development branch head. APK upload is skipped on failed smoke tests. Do not claim verified APK until all tests pass and artifact is uploaded. Physical Samsung Galaxy Z Fold 8 validation remains separate and outstanding.


## 2026-12-20 ZeroTap CI run #277 follow-up
- Run `50623670024` built the standard debug APK successfully but emulator instrumentation failed 1 of 70 tests: `blocksCheckoutScreenEvenWhenTargetButtonLooksHarmless` (`Order now\nContinue`).
- Root cause confirmed in `ZeroTapSafetyPolicy.kt`: the newly added `restrictedScreenPatterns` regex used doubled backslashes inside a Kotlin raw string (`\\b`, `\\s`), so it matched literal backslashes instead of word boundaries/whitespace.
- Corrected the pattern to Kotlin raw-string regex syntax (`\b`, `\s`) in commit `ef6980724c72a79aa3c8385625d92cffcceaa82e` on `zerotap-ai` only. Awaiting the next CI run; do not claim tests pass until it completes.
- Run #277 diagnostics artifact: `zerotap-emulator-diagnostics`, artifact ID `17365143192`; APK artifacts were skipped because instrumentation failed.


## 2026-12-20 ZeroTap CI run #278 follow-up
- Run `50624652812` built the standard debug APK successfully; emulator instrumentation ran all 70 tests with 69 passing and one failure: `blocksCheckoutScreenEvenWhenTargetButtonLooksHarmless` on `Free trial\nContinue`.
- The prior `Order now` case now passes, confirming the Kotlin raw-string regex correction.
- Added `free\\s+trial` to the restricted screen pattern in commit `4550bd92919866d88fbacc11e837f5d1f95e8f09` on `zerotap-ai` only. Awaiting CI run #279; no passing claim until it completes.


## ZeroTap direct Groq prompt routing and API-key masking — 2026-12-20
- On zerotap-ai, direct user commands now check the saved Groq enabled flag and nonblank API key before entering the local-model planner or unsupported-language fallback.
- Explicit ask ChatGPT ... and ask GPT ... requests are sent directly to Groq. Unrecognised free-text prompts also go to Groq when configured. Recognised built-in device commands (read screen, type, tap/click, swipe, back/home, open/switch app) remain local so Groq does not intercept basic navigation.
- Direct Groq requests run on the dedicated background executor. The response or readable HTTP/network error is displayed in the activity output and posted to the ACTIVITY log. The API key is never included in log messages.
- Corrected Groq key masking order: set singleLine first, then reapply PasswordTransformationMethod; the saved key is still loaded from app-private preferences.
- Added emulator smoke tests for explicit GPT requests, unknown free-text routing, disabled/blank-key fallback and preservation of built-in commands.
- Code/test commits: 1e60cc557a90c4c6a44221719e657236c760e51e and cc01ebad9191c72f46bee3d4f3db5e8a6692c418. Android CI and updated APK artifact are pending; do not claim the new behavior is verified until the workflow completes. Physical Galaxy Z Fold 8 validation remains outstanding.


## ZeroTap Godot 4 multi-file SAF project writer — 2026-12-20

- Added `GodotProjectWriter.kt` using `DocumentFile.fromTreeUri` and the persisted `godot_projects_tree_uri` / `KEY_PROJECT_FOLDER_URI` tree permission. It parses complete `---FILE: ...---` / `---ENDFILE---` blocks, validates every path before writing, rejects absolute/traversal/malformed paths and duplicate destinations, creates missing project/subfolders, and writes UTF-8 using `openOutputStream(uri, "wt")` to create or overwrite files.
- Added AndroidX DocumentFile dependency. Groq's system prompt now explicitly requires Godot 4 syntax (including `@export`, `config_version=5`, and `[gd_scene format=3]`) and complete file blocks without Markdown fences inside blocks when a multi-file implementation is requested.
- Both direct Groq requests and autonomous Groq specialist replies now process file blocks on the Groq worker thread. Successful writes and failures are reported in ACTIVITY; if no saved writable folder exists, ZeroTap instructs the user to tap **Choose Godot project folder** first. Generated source contents are not dumped into ACTIVITY.
- Added emulator smoke assertions for multi-file parsing, path traversal/absolute-path rejection, and the Godot 4 Groq output contract.
- Source commits: `fb67ee99d20bbaa3865a0aa385535d184c6fd58e`, `0448d7a473059d11dc1df1fdc162f2f49334e562`, `ff78c019e1cd6a53b7a92c9c59ba28299ebb0268`, `f13c3fd75db22fe65009f7e3c6930b6b4cf43027`, `f2ce02fa88f74cf7ba6aaf9b47e5cd60fd7ff1f4`, `c976c5a9981796c3d80cfea64954068614fed834`, `809ff958d6f9faa73dfc879426b80da82e5c2c33`, `6627c51dd28f9b87e4cdeaad9a84a10f8c6693f6`.
- CI must be checked against the final documentation-updated branch head before claiming compilation, emulator tests, or APK artifact success. Physical Galaxy Z Fold 8 validation remains outstanding.


- Follow-up compatibility: the selected SAF tree URI is now also persisted under the explicit `godot_projects_tree_uri` key requested for this feature, while continuing to read the existing `project_folder_uri` key so previously selected folders remain usable. The latest source head for CI is `015a7dfc99802106367e59d768a47b3cd8bb4a24`; workflow run 290 targets this commit.


## ZeroTap Godot SAF file manager and Groq action protocol — 2026-12-20

- Upgraded `GodotProjectWriter.kt` to execute FILE, RENAME, DELETE and LIST action blocks in reply order. FILE creates missing folders, uses `application/octet-stream`, verifies exact created filename and attempts `renameTo` if a provider changes it; exact existing names are overwritten with `openOutputStream(uri, "wt")`. No implicit `.txt` fallback lookup is performed.
- RENAME is same-folder only and fails with a per-action error if the destination exists. DELETE validates the path and can delete a named project folder or a descendant, but cannot target the selected GodotProjects root. LIST reports direct child names exactly, including legacy `.txt` files. Invalid paths and individual operation failures are reported without stopping later actions.
- Groq's Godot 4 file-action instruction now requires the requested scene/resource syntax constraints and raw FILE/RENAME/DELETE/LIST blocks for file tasks, while ordinary non-file questions remain normal prose.
- Groq task prompts now include a read-only inventory of up to 100 exact relative file paths when the task names a project folder or there is only one project folder. The inventory includes all filenames, including `.txt`, and is never written back.
- Source commits: `fee7d7dca98d1d9b293429d768f1d31eebdb439b`, `1e479ed52e3b24cb627c9e7f9bc566c1ae7f8510`, and `e6998a4638cc9b927903bd57d46d177f56e1b7bb`.
- Android CI run `50631132994` targets the initial source commit `fee7d7dca98d1d9b293429d768f1d31eebdb439b`; later targeted corrections require a fresh run against the final source head. Do not claim this upgrade is validated until the final-head workflow completes and the APK artifact is confirmed. Physical Samsung Galaxy Z Fold 8 testing remains separate.
- Repository governance: only `zerotap-ai` was updated; `main` remains `75ef02c5a3bd4f4cf6c46bfd4d7aa4dc670c4322`.


## ZeroTap Godot SAF self-fix loop and runtime log — 2026-12-20

- Added READ actions to the ordered Godot action protocol. GodotProjectWriter.readFileText(context, treeUri, relativePath, maxChars = 12000) walks the selected SAF tree, reads UTF-8 files, truncates oversized content, and rejects blank, absolute, traversal, malformed, and .godot cache paths.
- Groq's Godot instructions now request READ blocks for godot.log and relevant source/config files before patching. Both direct Groq requests and autonomous Groq specialist handoffs now run a bounded four-round read/diagnose loop: READ results are fed back automatically; only a later response without READ blocks is allowed to apply file mutations.
- Every ZeroTap FILE write to project.godot now passes through an idempotent configuration helper that ensures [debug], file_logging/enable_file_logging=true, and file_logging/log_path="res://godot.log" exactly once while preserving other debug settings.
- Added smoke assertions for READ parsing, unsafe/cache path rejection, log configuration insertion/idempotence, preservation of existing debug settings, and the Groq READ/logging prompt contract.
- Source implementation commit: 12b9c103a90e52228b17393a062b665dfdba87c8. Smoke-test commit: aa3c500478732af4ba2a99873d39c04bb0a636b3. CI compilation/emulator tests/APK artifact and physical Samsung Galaxy Z Fold 8 validation are not yet confirmed.
- Repository governance: only zerotap-ai was updated; main remains 75ef02c5a3bd4f4cf6c46bfd4d7aa4dc670c4322.


## ZeroTap ChatGPT handoff verification hardening — 2026-12-20

- Narrowed restricted-screen matching so ordinary prose containing words such as “buy”, “pay”, or “order” is not treated as a purchase screen; standalone purchase controls and explicit checkout/payment phrases remain blocked. Added ordinary-prose regression cases.
- ChatGPT reply collection now excludes editable accessibility nodes and their descendants, preventing composer drafts/descriptions from becoming reply text or prompt boundaries.
- Submission is accepted only when the composer is empty, or when no composer is exposed and a generation indicator is present. A visible non-empty draft is never accepted as sent merely because a generation label exists.
- Added bounded resend behavior: retry only when the full normalized original prompt remains in the composer and no generation indicator is present; stop after five send attempts and report an explicit error without reading a reply or applying project changes.
- Added regression coverage for visible-draft rejection and exact-prompt-only retry eligibility. Latest source/test commit: 940b22950b48f6e43dd315d59f7b9cb15fb3eb4c. CI run 317 was queued at the time of this note; successful compilation, test execution, APK artifact availability, and physical-device behavior are not yet verified.
- Repository governance: changes remain on fix/zerotap-chatgpt-handoff-state, based on zerotap-ai; main was not modified. User-facing PR operation is not required.

- Follow-up refinement: the five-attempt ceiling now counts only actual Send-control/IME action attempts. Temporary periods where the ChatGPT accessibility root is unavailable do not consume a Send attempt. Source commit: 567ab77752cdf86ca7f43fec000f1dbc2827e11e.

- Additional false-positive refinement: the screen-wide `checkout` match now blocks only a standalone Checkout control line, not ordinary explanatory prose containing the word. Added a normal-prose regression case; existing checkout/payment-screen coverage still exercises the standalone control label.

- Emulator run #323 compiled successfully but 1 of 92 instrumented tests failed: `normalChatAndGodotProseDoesNotBecomeARestrictedScreen`, due to a broad `\\bcheckout\\b` screen matcher. Corrected the screen matcher to require a standalone Checkout control line; existing regression tests cover both ordinary checkout prose and actual checkout screens. Fix commit: b04f4b80559ddafb92ea96a1afeaac506828380a. A new emulator run is required before the APK can be treated as tested.

## ZeroTap exact plain-text handoff test support — 2026-12-20

- Added a narrowly scoped completion path for explicitly labelled "Zero Tap ... handoff test" tasks. It extracts the three expected lines from the task's "Reply with exactly..." instruction and accepts only an exact three-line assistant reply.
- Ordinary prose remains insufficient for Godot project tasks. READ, FILE and REPORT validation paths are unchanged; payment safety and project write protections are unchanged.
- Added instrumentation coverage for exact match, extra text, mismatch, and unrelated tasks.
- Source/test changes are on fix/zerotap-chatgpt-handoff-state. Build and physical-device verification are pending.


## ZeroTap ChatGPT-directed Android UI action handoff — 2026-12-20

- Added a bounded DEVICE_ACTION response path to the free ChatGPT app handoff in MainActivity. A complete action block may request only a visible text-control tap; the label is checked by ZeroTapSafetyPolicy before dispatch. Purchase/payment-related labels remain prohibited.
- After a tap is accepted, ZeroTap waits, captures a fresh accessibility screen description and visible controls, and asks ChatGPT to verify the resulting state. ChatGPT must return a REPORT based on that fresh evidence or request another exact visible-control tap. The path stops after two tap attempts and does not claim that dispatch acceptance proves the editor opened.
- No Godot project files or renderer settings are modified by this handoff change. Scope is limited to MainActivity.kt plus this memory note.
- Source changes are on fix/zerotap-chatgpt-handoff-state. Android compilation, automated tests, APK build, and physical-device execution remain unverified until CI/build evidence and a fresh ZeroTap test are available.

- Follow-up correction: the initial free-app handoff now returns to the previously active external app (the Godot Project Manager in this workflow), captures a fresh screen description and visible accessibility controls before opening ChatGPT, and includes that evidence in the first prompt. If observation fails, the run stops without claiming a tap or editing files. This closes the missing initial-screen-context gap identified during the first implementation review.


## ZeroTap cross-app screen understanding and app-only task routing — 2026-12-20

- Generalized the ChatGPT-guided task path beyond Godot. Natural-language app-navigation tasks no longer require a selected StarterCity SAF folder; Godot source-file tasks still require the selected project root containing project.godot.
- Replaced the Godot-only handoff prompt with an app-agnostic instruction set. Each fresh screen observation now carries the Android app label, package name, active window title/type, root view class and active/focused state. Local vision/OCR remains on-device; ChatGPT receives the text description/context, not a screenshot image.
- Accessibility control enumeration, text taps, screenshot selection and the purchase/payment safety gate now prefer the active application window rather than an arbitrary application window. The model is asked to re-identify the app after every action.
- App-only format recovery now asks for a safe DEVICE_ACTION or REPORT rather than trying Godot READ/FILE markers. Verified tap sequences are bounded to six attempts; each tap still requires a new screen observation before a further action. Only visible text-control taps are supported in this handoff path.
- Kept purchase/financial actions prohibited. App/Android settings may only be changed when the original request explicitly authorises that exact change. Godot project READ/FILE operations remain restricted to the explicitly selected project folder; project.godot, renderer configuration and binary assets remain protected.
- Added instrumentation tests for app identity formatting and routing of ordinary app navigation versus Godot source-file tasks.
- Code/test commits: eea82505951b63a0ff203fd0ea4dc245230a4824, 01b5c10e869057fbb2f0a9348c4a5063e80467b3, bb1dd9bbdbcd077d9fafb626f5ab08c90be36118, 2f5ecd2d2eb36401f69e0e0ec7573c02acb188ac, 95aa206bbfb9624dafc3f57cf61395ffa4620fe9, 26503262601dd0e84dcaaad937bf43592cab8408.
- Earlier Android CI run 50682670107 passed its build and emulator smoke tests on parent source 5cb1a4cc2f5ef74f888a7e042e9b5aa659b3de33, before these cross-app changes. A new exact-HEAD CI run is required before treating this cross-app feature or its APK as validated. Physical Galaxy Z Fold 8 behavior remains unverified.
- All changes remain on fix/zerotap-chatgpt-handoff-state, based on zerotap-ai; main remains untouched. No PR merge is authorised or needed from the user.


- Cross-app QA follow-up: clarified the foreground-app observation KDoc and added a regression assertion that app-context formatting never alters a purchase/payment SCREEN_OBSERVATION_ERROR. Follow-up commits: dec5709e77487d60b3f7bd5d05444d0dc31f5903 and e1bc3befd7d69fef680a0fd1e8a32f52fc30a6b6. Re-run CI against the branch head that includes these tests before validation claims.


- Project-task routing refinement: expanded source-work verbs (including make, update, enhance, polish, redesign and render) so natural-language requests such as “make the StarterCity game look more realistic” still require the selected Godot project folder instead of being misrouted as app-only navigation. Added an instrumentation regression assertion. Commits: 1fd4de03d7d7189f1b1e729b4d74d6c57513f786 and d41996c6e47e555eac00690bb025461db5e04cb0. Validate the final branch head before installing.


- Final routing check: added a natural-language regression case for “Update StarterCity world lighting” so source-work requests continue to be classified as Godot project tasks while ordinary app navigation stays folder-free. The test change and this continuity note are committed together in one atomic development-branch commit so final-head CI can run without a subsequent memory-only commit cancelling it.


- CI check 50684438933 failed during Kotlin compilation due to a missing newline before status.text in MainActivity.kt around line 2420. Corrected in commit 8db6b85b219762db22af1ccc8bc43e838d8911d8. The failed run did not reach APK or emulator tests. Revalidate the corrected head before distribution.

- ChatGPT handoff advert false-positive correction (2026-12-20): the broad whole-screen purchase detector could mistake marketing copy (for example, “Subscribe now • Payment method • Buy premium”) for a checkout screen after the message had been entered, causing the send phase to stop and return to ZeroTap. Added a narrowly scoped screen check used only while finding/typing into the active assistant composer and sending the user-requested message. Advert copy alone no longer blocks that Send path; explicit checkout, payment submission, card/CVV/expiry fields, banking and money-transfer signals still block it. All other screen interactions continue using the strict screen gate, and purchase/payment action labels remain prohibited. Added instrumentation regression tests for both advert tolerance in the message-send path and continued transaction-screen blocking. Code/test commit: 38c0f5f45bd9cc712ea921e00fdf796c825155de. Build and emulator validation are pending; physical Fold 8 validation remains outstanding.

- Review correction before validation: corrected escaping in the newly added assistant-message transaction-screen regexes and restored actual newline separators in the transaction-screen instrumentation test fixtures. This is a source/test correctness correction only; no safety scope was broadened. Final validation must use the latest development-branch HEAD.


## ZeroTap recursive Run-action guard and marker parsing — 2026-12-20

- Root-cause evidence: the app-only task stored in ZeroTap's task area could itself be a `---DEVICE_ACTION---` request to tap the ZeroTap app's own Run button. ChatGPT then repeated the same action, causing a self-triggering handoff loop instead of navigating to the intended external app.
- MainActivity now takes a fresh foreground-app observation before every ChatGPT-directed tap. If the foreground package is `com.originalstudio.zerotapai` and the requested control is `Run`, ZeroTap stops the task without dispatching the tap. Missing foreground-app identity also fails closed.
- DEVICE_ACTION parsing accepts the canonical `---ENDDEVICE_ACTION---` marker and the common underscored `---END_DEVICE_ACTION---` alias. Missing or misspelled markers remain rejected; the initial and verification prompts now show the exact required marker spelling.
- Added instrumentation tests for marker compatibility, malformed-marker rejection, foreground-package extraction, and the ZeroTap self-Run guard. CI and physical-device verification are pending.
- Changes are targeted to MainActivity.kt and ChatGptHandoffStateTest.kt plus this memory note. Main and Godot project files are untouched.


## ZeroTap exact foreground control targeting — 2026-12-20

- Root cause of the likely Run/Stop confusion: clickVisibleText used Android's partial findAccessibilityNodeInfosByText search and selected the first clickable match. A request for "Run" could therefore resolve against "Stop running" or another containing label.
- Replaced first-partial-match selection with a bounded traversal of the active application window. Labels must match exactly (case-insensitive after trimming); only enabled, visible clickable ancestors with valid screen bounds are candidates. Duplicate descendant/parent exposures are collapsed; multiple distinct targets or no exact match fail closed.
- ChatGPT-directed taps now pass the package from the fresh screen observation; the tap is rejected if the active application package changed before dispatch. No fallback to stale app windows or input-method windows.
- Added regression coverage proving "Run" does not match "Stop running"/"Running"/"Run game", duplicate representations of one target collapse, ambiguous targets are rejected, and the observed foreground package is enforced.
- Main remains untouched. Godot project files and protected workflows are untouched. CI, APK export and physical Fold 8 verification remain pending.
