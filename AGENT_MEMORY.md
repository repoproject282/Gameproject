# INVINCIBLE — Agent Continuity Memory

## Coverage Board — checkpoint base f4779ba808933ea0ee73a5af15cfe3572ac59989 (2026-12-06)
- Repository: https://github.com/repoproject282/Gameproject; owner/account repoproject282; working branch development only; main is stable and must remain untouched.
- Checkpoint base SHA: f4779ba808933ea0ee73a5af15cfe3572ac59989.
- Exact-HEAD Godot CI run 47597857673: SUCCESS, 10/10 jobs. Exact-HEAD Android ARM64 debug export run 47597857672: SUCCESS.
- Godot jobs: import/parse/headless QA; memory continuity audit; rendered world-travel, flight-traversal, boss-campaign, controller, combat, UI-cosmetics, save-recovery and character-visuals — all success.
- Android artifact 15965626912: Invincible-Android-ARM64-Debug-Rebuild-Bundle, 41,079,820 bytes, not expired. Godot QA artifacts for all eight domain captures plus memory/live-scene QA are present and not expired. Artifact metadata inspected; footage contents have not yet been manually reviewed in this turn.
- Animation source commit: a12e7ccbc21b1744905c4a230f6510bdf36a424e. Current branch HEAD before this memory repair: f4779ba808933ea0ee73a5af15cfe3572ac59989. main ref last inspected at 75ef02c5a3bd4f4cf6c46bfd4d7aa4dc670c4322; no main changes authorised.
- Memory size before compaction: 199,876 bytes (124 bytes below 200,000-byte ceiling). This file is intentionally being compacted to retain current truth without rolling-log duplication.

- Memory checkpoint base SHA: 92595e7adcf6f62794ca393a910ea38a4a5ab79f

## Active State & Known Blockers
- Original animation director source commit: a12e7ccbc21b1744905c4a230f6510bdf36a424e. Import/parse/headless QA passed on exact SHA in run 47652001794. Eight rendered domain jobs were in progress at last inspection; memory audit failed due this file's missing required headings and checkpoint marker. The Android workflow for a12e7cc is not yet confirmed.
- The director is state-driven procedural animation, not a hand-keyed cinematic clip pack. It binds only after RiggedHeroVisual.configure(hero) succeeds, validates 18 bones, caches rest transforms, owns full-skeleton pose at priority 200 and disables the previous rigged _process only after successful binding. Failure leaves previous rigged pose and procedural fallback intact.
- The 43 imported clips remain disabled because only 5/65 rest transforms match. Current candidate metrics: 65 bones, 8,483 weighted vertices, 14,318 body triangles and about 156,932 total triangles with armour/ink. The high-poly/realistic movement goal and six review-frame visual approval remain unmet.
- Flight report 92m against an 88m developer boundary is a tuning note, not a crash. Trace the exact metric before changing it; do not alter the separate 72m capture radius blindly.
- Physical Fold 8 sustained FPS, frame-time percentiles, memory, thermals, battery and long-session stability remain UNVERIFIED. CI software rendering and ARM64 APK export are not physical-device evidence.
- City density, authored campaign completeness, combat impact/frame phases, physical DualSense feedback and power-loss save recovery still need visual/device evidence.

## Locked Tuning & Architecture Decisions
- Godot 4.7.2 Stable, Android ARM64, GL Compatibility/GLES3 only. No renderer switch without explicit approval and comparative physical Fold 8 evidence.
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
- Godot 4.7.2 Stable; Android ARM64; GL Compatibility/GLES3 locked. Do not switch to Vulkan/Mobile/Forward+ without explicit approval and comparative physical Fold 8 evidence.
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
- GL Compatibility safe rendering only: no SDFGI, volumetric FogVolume, SSR, Vulkan-only assumptions or dozens of shadowed OmniLights. Use restrained fog/sky fill, one key sun and GLES3-safe shaders.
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


## Unity 6 migration — foundation approved (2026-12-06)
- User explicitly approved moving Invincible to Unity 6 while retaining automated in-game footage and review captures, and authorised edits to protected GitHub Actions workflow files for that purpose.
- Preserve the current Godot project as a read-only fallback/reference during staged migration. Do not delete, rename, or replace Godot sources or existing workflows. Unity becomes primary only after feature parity and evidence gates are met.
- Selected engine line: Unity 6.3 LTS, exact editor pin 6000.3.30f1 (released 2026-12-03). This patch includes Android fixes relevant to Adreno OpenGL ES and large/foldable Android screens; keep Android ARM64 and Galaxy Z Fold 8 as primary device target.
- Rendering direction: URP, with scalable mobile quality tiers; do not assume desktop quality settings translate to Fold 8 performance.
- Initial scaffold adds Unity/ project manifest/version and a runtime capture recorder. Capture recorder is opt-in via -invincible-capture command-line argument, writes numbered PNG frames plus metadata from the actual running player camera, and exits after the requested capture duration.
- New .github/workflows/unity-ci.yml performs project preflight on development pushes. It builds Android and Linux player only after a Unity scene exists and repository variable UNITY_CI_ENABLED is set to true; Linux player capture uses Xvfb and ffmpeg to publish MP4 plus a 4x3 filmstrip artifact.
- GitHub Actions Unity build requires repository secrets UNITY_LICENSE, UNITY_EMAIL and UNITY_PASSWORD, plus repository variable UNITY_CI_ENABLED=true. Secrets cannot be configured through this repository file workflow and must be added by the repository owner in Settings > Secrets and variables > Actions. Never request or store credentials in chat.
- At this scaffold checkpoint there is intentionally no Unity gameplay scene yet. Unity project preflight can be checked, but no Unity editor import/build, Android APK, or gameplay footage is claimed until the first migrated gameplay scene and licensed runner are available.
- Current verified Godot baseline before migration commit: development HEAD 92595e7adcf6f62794ca393a910ea38a4a5ab79f; Godot CI 47652214177 passed all 10 jobs and Android ARM64 export 47652214204 passed on the exact same SHA. This is the preserved fallback baseline, not Unity evidence.
- Immediate parent for this memory checkpoint: 92595e7adcf6f62794ca393a910ea38a4a5ab79f.
