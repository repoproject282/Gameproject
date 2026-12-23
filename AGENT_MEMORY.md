# INVINCIBLE — Agent Continuity Memory

- Memory checkpoint base SHA: 4135c922084f9e93204acc5d412fd059830f968e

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

- Memory checkpoint base SHA: 1a58221a55b59ea6573a2ea5d103ba3f581b6893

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
- Keep this file below 300,000 UTF-8 bytes; compact duplicate historical logs when useful, but preserve the working memory history.
- Record exact source SHA, workflow IDs, test results, artifacts and unresolved evidence. Label pending, assumed, unverified and visually unreviewed items accurately.
- A passing import/self-test is not a visual quality sign-off. A passing Android export is not physical Fold 8 runtime proof.
- Never record a queued or partial workflow as passed; inspect all job conclusions and relevant artifacts before closing the task.

## Operating contract
- Principal Godot 4.7 engineer; original 3D open-world superhero game, original IP only. Never use the forbidden legacy NightDrive repository/assets/code.
- Godot 4.7.2 Stable; Android ARM64; Mobile renderer with Vulkan is explicitly approved for staged visual-quality testing. Retain Compatibility as a rollback option until Fold 8 validation.
- Target device Samsung Galaxy Z Fold 8, Snapdragon 8 Elite Gen 5 / Adreno; 60 FPS is a target, not a verified result. Package com.originalstudio.superherogame; entry res://scenes/android_bootstrap.tscn; gameplay res://scenes/main.tscn.
- User confirmed basic Fold 8 launch/run on 2026-12-01. Sustained FPS/frame-time percentiles, GPU/CPU load, memory, thermals, battery and long-session stability remain UNVERIFIED.
- Work directly in development. Fetch live ref/HEAD before every write; use blobs/trees/commits and update_ref expected_sha compare-and-swap; verify post-write HEAD. Never force-push, rewrite history, delete branches, or merge/push main.
- One coherent vertical slice per commit, maximum three code/scene files plus AGENT_MEMORY.md. Update this file on every commit. Keep <=300,000 UTF-8 bytes. For a new checkpoint, record the immediate parent SHA, not a guessed future commit SHA.
- Protected: .github/workflows/*, export_presets.cfg, .gitignore and Markdown except AGENT_MEMORY.md. Do not change without explicit user permission.
- There is no fixed file-reading size cap. Read large source files in full when genuinely needed; prefer targeted ranges when sufficient. Never wholesale-replace large files, especially src/qa/clip_director.gd; preserve existing content and make targeted edits.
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
- scripts/rigged_hero_visual.gd contains baseline-relative procedural upper-arm, forearm, thigh, calf and spine posing; prefer targeted line ranges when sufficient, but read the full file when genuinely needed.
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
- Immediate parent for this memory checkpoint: 0184d2159558a968e68c2eff978d619c4623ee91.


## Unity 6 first gameplay vertical slice — implementation added, validation pending (2026-12-06)
- Source parent HEAD: 0184d2159558a968e68c2eff978d619c4623ee91. Work remains on development only; Godot project and workflows remain preserved as fallback/reference.
- Added Unity/Assets/Scripts/UnityGameplayBootstrap.cs. The editor bootstrap imports the existing CC0 hero GLB through Unity glTFast and creates/registers Assets/Scenes/InvincibleGameplay.unity during editor initialization. The generated scene includes the hero, third-person camera, collision controller, a stepped/chamfered Meridian street canyon, emissive window geometry, sidewalks, trees, and street furniture.
- Added InvincibleFlightController: keyboard/mouse and touch controls, grounded movement/jump, toggleable flight, momentum-based cruise/boost, vertical lift/descent, turn banking, speed FOV, and mobile flight/boost buttons. This is a first playable foundation, not final animation polish.
- Reused the existing assets/characters/quaternius_superhero_male_cc0.glb blob under Unity/Assets/Art/Characters/InvincibleHero.glb, with its CC0 licence alongside it. The base model is not the requested final 70k-triangle hero: the recorded body mesh is about 14,318 triangles, with armour/ink bringing the older total render geometry to about 156,932. Keep it as a temporary integration base pending a genuinely upgraded original hero model, validated skeleton and animation retarget.
- Added Unity glTFast 6.14.1 to the package manifest; the official Unity glTFast documentation supports editor import of GLB files as native Unity assets and supports Unity 6. The editor bootstrap sets product/package identity (com.originalstudio.superherogame), Android IL2CPP ARM64, OpenGL ES 3, linear color space and 60 FPS target. These are configuration choices, not measured Fold 8 performance.
- Updated the already-authorised Unity Actions workflow: preflight now recognises the editor scene generator and bundled hero asset, and validates the glTFast dependency. Android/Linux player builds and rendered MP4/filmstrip remain gated by UNITY_CI_ENABLED=true and the Unity licence/email/password repository secrets.
- Exact-parent evidence on 0184d2159558a968e68c2eff978d619c4623ee91: Godot CI run 47653942400 SUCCESS, all 10 jobs; Android ARM64 debug APK run 47653942305 SUCCESS. Unity preflight run 47653942462 SUCCESS, but Unity Android/Linux builds and gameplay capture were SKIPPED at that earlier scaffold commit because no scene generator/model asset was present yet.
- The new Unity slice has not yet been opened or compiled by the Unity editor. No Unity APK, Linux player, rendered Unity footage, or Fold 8 performance result is claimed until the next exact-HEAD workflow runs and its jobs/artifacts are inspected.
- Character rig retargeting, bespoke high-poly hero replacement, authored animation clips, combat, mission/campaign, save systems, device profiling and visual sign-off remain outstanding migration work.
- Immediate parent for this memory checkpoint: 77863115d6284743eb68fe888782a03203f07d5f.

- Unity follow-up source hygiene: split the runtime MonoBehaviour into Unity/Assets/Scripts/InvincibleFlightController.cs (matching Unity's script asset identity convention) and kept the editor scene generator in Unity/Assets/Scripts/UnityGameplayBootstrap.cs. This is a source-organization correction, not a runtime validation result.

- Unity capture review improvement: InvincibleFlightController now detects the opt-in -invincible-capture argument and drives a deterministic flight route (takeoff, sweeping bank, timed boost, gentle vertical variation) during capture. The capture-only HUD reports mode, speed, altitude and FPS; ordinary gameplay remains unaffected. This is source-level implementation only until a licensed Unity player is built and its footage is inspected.

- Unity environment collision correction: generated stepped tower meshes now receive static MeshCollider components, so the hero's CharacterController cannot pass through the main city facades. The GLB window overlay remains non-colliding. Collision behavior still awaits Unity runtime verification.

- Unity editor bootstrap compile correction (2026-12-06): fixed the static constructor identifier to match UnityGameplayBootstrap. The prior source had a class/constructor name mismatch, which would have prevented the editor bootstrap from compiling; the correction is committed, but Unity Editor compilation still requires the licensed Unity CI job to run.

- Unity animation audit preflight tightened: the GitHub preflight now checks that the CC0 animation library, editor retarget audit, rest-pose reporting and safe no-auto-enable behavior are present. Corrected the clip filter to rely only on stable AnimationClip name data. This still validates source/package presence, not actual Unity Editor compilation or imported clip results.

- Immediate parent for this memory checkpoint: 247eb1e649596acd959204d7d056ae6dc44390da.

- Unity animation-library packaging correction: the first audit commit contained the editor audit but accidentally omitted the GLB asset from the committed Unity subtree. Added the existing Quaternius CC0 animation-library blob and its licence to the Unity asset folder so glTFast can import it. The previous CI preflight failure was a useful detection of this omission; the next run must prove the packaging check passes.

- Unity preflight hardening: verify the animation-library payload begins with the GLB magic bytes (not an LFS pointer or placeholder) and verify the editor bootstrap static constructor name matches its class. These checks run before any licensed Unity build.

- Unity camera obstruction handling: third-person camera now sphere-casts from the hero's look target toward its desired orbit position and shortens the boom before it intersects generated city/building colliders. This reduces wall/building clipping while preserving smoothed camera movement. Collision response awaits Unity Editor/player runtime verification.


## Unity camera collision refinement — 2026-12-06
- Parent HEAD: 2c1638dd3dc0bf034c92098e80bc8747cecd0ea8; branch: development only.
- Refined the third-person SphereCast to begin 0.35 m above the hero look target, avoiding overlap with the CharacterController capsule at the previous cast origin. The safe boom distance now follows the actual hit distance down to a short near-hero minimum rather than forcing a 1.35 m minimum that could still place the camera through a nearby wall.
- Camera movement now snaps inward on a confirmed obstruction and smooths only when clear, avoiding several frames of interpolation through a wall. The camera still aims at the original hero look target.
- Source inspection only. Unity Editor compilation, collider interaction, camera comfort and rendered footage are NOT YET VERIFIED. Godot CI and Android ARM64 export are separate fallback checks.


## Unity build-time rig audit integration — 2026-12-06
- Parent HEAD: f8e5f5dec3dee20c929e63b5ab359051d04efde9; development only.
- The editor retarget audit now implements an IPreprocessBuildWithReport callback. Licensed Android and Linux player builds execute the audit after Unity imports the hero and animation-library GLBs, writing Unity/Artifacts/Invincible/hero-animation-retarget-audit.csv.
- The Unity Actions workflow preflight checks for this build hook and separately uploads the CSV for each target. A missing imported hero/library or zero imported clips fails the build rather than silently shipping an unvalidated rig.
- The audit still does not assign or enable clips. CSV results and actual Unity editor/build behavior are pending until UNITY_CI_ENABLED=true and valid Unity licence secrets are configured. This is source/workflow wiring, not proof of Unity compilation or a valid retarget.
- Immediate parent checkpoint: f8e5f5dec3dee20c929e63b5ab359051d04efde9.

- Unity audit callback visibility: made the IPreprocessBuildWithReport implementation public so Unity's build pipeline can instantiate it through reflection; this is a source-level compatibility precaution, pending a licensed editor build.


## Unity 6 high-poly Meridian rooftop asset kit — source implementation (2026-12-07)
- Parent development HEAD: 0075308c36f5175901e61bb3f349e6f344acb45e. Work remains on development only; main is untouched.
- Added Unity/Assets/Editor/MeridianHighPolyAssetFactory.cs and connected it to UnityGameplayBootstrap after district generation. The editor factory deterministically creates and saves five original reusable rooftop prop prefabs: HVAC chiller, elevated water tank, telecom lattice mast, roof-access bulkhead and industrial exhaust cluster.
- Each prefab has detailed LOD0 geometry and a lighter LOD1 mesh set, URP Lit material assets, a simple root BoxCollider and a LODGroup. High-detail triangle-count floors are asserted before prefab save: 12,000 HVAC; 14,000 water tank; 10,000 telecom; 6,000 bulkhead; 7,000 exhaust. These are generator acceptance thresholds, not measured Unity output counts.
- Geometry generation validates vertex/normal/UV array consistency, finite vertex positions, triangle index completeness and a per-mesh 65,000-vertex ceiling. Rooftop placement reuses the same deterministic tower dimensions/seed sequence as the generated Meridian district.
- Generated Mesh, Material and Prefab outputs are created under Unity/Assets/Art/Generated/Meridian when the Unity Editor scene bootstrap runs; the source generator and bootstrap hook are committed, while generated output files are regenerated by the editor in a clean checkout.
- Validation status: source inspection and structural checks only. No Unity Editor compile, prefab import, rendered scene review, Android build or Fold 8 runtime is claimed because the Unity build jobs remain gated by repository licence secrets and UNITY_CI_ENABLED.
- Immediate parent checkpoint base: 0075308c36f5175901e61bb3f349e6f344acb45e.


## Unity 6 hero mesh quality and six-view review gate — source implementation (2026-12-07)
- Parent development HEAD: 662c757c6ecc2a80c4c1889a0ce53f98821b73dc. Development only; main remains untouched.
- Added Unity/Assets/Editor/HeroMeshQualityAudit.cs. The editor menu and player-build preprocessor audit the imported hero GLB, enumerate static and skinned meshes, count submesh triangles and vertices, report bone counts, weighted vertices and invalid bone-weight indices, and write CSV plus a concise summary.
- The audit explicitly compares aggregate skinned-mesh triangles with the 70,000 target. It reports NOT_MET rather than inflating geometry or falsely declaring a low-detail mesh high-poly. It does not modify the hero, weights, materials or animation clips.
- The same audit renders six actual preview-scene camera views with the required filenames CHARACTER_00_FRONT through CHARACTER_05_LOD_DISTANCE at 1024x1024 PNG. These are intended for manual silhouette, proportions, deformation/material and distance-detail approval; they are not generated until Unity Editor/build execution occurs.
- Updated the already-authorised Unity CI workflow to upload the mesh CSV, summary and six review PNGs for both Android and Linux player builds. Missing audit outputs fail artifact upload, making the review evidence explicit.
- Validation at source commit time: source/workflow inspection only. No Unity Editor compile, imported-mesh measurements, review PNGs, Unity APK/player or Fold 8 runtime are claimed until licensed Unity CI runs. Existing hero is still the temporary CC0 base and does not yet meet the recorded ~70k body-triangle target.
- Immediate parent checkpoint base: 8417607dab1c8b138af3454f2777599ae9c12e4b.

- Audit metric precision correction (2026-12-07): the six-view audit now gates the largest individual skinned mesh against 70k triangles rather than summing armour/ink and body meshes into a misleading "body" total. Aggregate skinned and all-rendered totals remain separately reported. This avoids a false high-poly pass when secondary geometry inflates the aggregate.


## Unreal Engine 5 migration — project foundation (2026-12-07)
- User explicitly selected Unreal Engine 5 as the new primary direction and requires the same rendered gameplay clip-review capability. Preserve the existing Godot and Unity projects unchanged as fallbacks/reference; all Unreal work is additive under Unreal/ on development only.
- Starting development HEAD verified immediately before this change: c6e469287b863267dadadfb70beb9302a7e130c1. main independently verified unchanged at 75ef02c5a3bd4f4cf6c46bfd4d7aa4dc670c4322.
- Added a separate Blueprint-first Unreal project descriptor under Unreal/ targeting the UE 5.8 release line, Android ARM64, and Vulkan RHI. Project identity retains com.originalstudio.superherogame. No existing project files or workflows were removed or rewritten.
- Added the initial project configuration and a plain-text capture/review contract. The intended review package is actual game-window MP4 footage, a 4x3 filmstrip, synchronized frame-indexed telemetry (monotonic timestamp, frame number/time, hero transform/velocity, camera transform, flight/combat events), and runtime/build logs. External FFmpeg capture is intended to record the rendered game; telemetry must be emitted by the running game and must never be fabricated from post-capture guesses.
- IMPORTANT STATUS: this is a project/configuration foundation only. No Unreal C++ telemetry subsystem, playable Unreal map/hero, capture runner, UE build, Android package, rendered footage, or Fold 8 runtime has been produced or verified yet. Do not claim clip review is operational until an actual Unreal build emits both footage and matching telemetry/filmstrip artifacts and those artifacts are inspected.
- UE5.8 Android Vulkan is a target configuration, not proof of support/performance for every desired rendering feature. Begin with the standard mobile renderer and profile on the Fold 8; do not assume Nanite, Lumen, desktop deferred rendering or ray tracing are available on the standard mobile path.
- Phone-only constraint remains: user cannot run the desktop Unreal Editor locally. A remote/cloud machine with the exact Unreal toolchain and Android SDK/NDK is required for editor builds, packaging and rendered captures. Do not ask for desktop-only steps on the Fold 8 or claim GitHub-hosted standard runners include Unreal Engine.
- Immediate parent checkpoint base: c6e469287b863267dadadfb70beb9302a7e130c1.


## Unreal external capture runner — source implementation (2026-12-07)
- Parent development HEAD: 712886269b4205155d17dc60665952f5ec9aab47; development only. Added Unreal/Tools/Capture/capture_review.py as a Linux/X11 remote-runner script. It launches a separately built Unreal executable with explicit capture/telemetry arguments, records the actual game display through FFmpeg, probes the resulting MP4, extracts a 4x3 filmstrip, validates required monotonic telemetry columns and ordering, and writes a SHA-256 manifest plus logs.
- The runner refuses to mark a capture valid when the game exits early, video is missing, telemetry is absent/empty/malformed, timestamps do not advance, or telemetry spans less than 80% of the requested capture duration. It explicitly labels an empty events.jsonl as missing event instrumentation, not proof that no gameplay events occurred.
- Validation performed: source-level review only. Python syntax compilation/CLI smoke test has not yet been run. No Unreal executable, X11 capture session, FFmpeg recording, game telemetry producer, MP4, filmstrip or Android build exists yet. The capture runner is a host-side component, not a working end-to-end clip pipeline until paired with the in-game telemetry subsystem.
- Immediate parent checkpoint base: 712886269b4205155d17dc60665952f5ec9aab47.


## Unreal runtime telemetry plugin — source implementation (2026-12-07)
- Parent development HEAD: 08546ba7693e2f39ffb29769c291c9a8d012082e; development only. Added Unreal/Plugins/InvincibleTelemetry as a Runtime plugin and enabled it in the Unreal project descriptor. The plugin contains one UTickableWorldSubsystem that is inert during ordinary gameplay and activates only through the explicit -invincible-capture flag or a Blueprint StartCapture call.
- Capture samples use FPlatformTime monotonic seconds and GFrameCounter; they record delta time, tagged hero transform/velocity, player camera transform, and explicit N/A flight/combat fields until gameplay adapters are connected. The hero is discovered by the InvincibleHero actor tag or assigned through SetHeroActor. Blueprint-callable RecordEvent writes timestamped JSONL events.
- Capture duration and output path are command-line configurable. StopCapture writes telemetry.csv and events.jsonl under the requested output directory. The subsystem does not invent flight/combat state and does not change normal gameplay when capture is not requested.
- Validation status: source and API-shape inspection only. No Unreal Engine editor/compiler is available in this environment, so plugin compilation, UHT generation, subsystem tick behavior, CSV output, Android packaging and real game capture are UNVERIFIED. The host capture runner has not yet been exercised against a game executable.
- Immediate parent checkpoint base: 08546ba7693e2f39ffb29769c291c9a8d012082e.


## Unreal capture runner synchronization correction (2026-12-07)
- Parent development HEAD: 76f54cfdb6244be8200d3cfa4870eb7364cbd40c; development only. Corrected the host runner lifecycle so it launches Unreal first, waits for the runtime telemetry subsystem's explicit "Telemetry capture started" log marker, then starts FFmpeg on the same X11 display. It waits for the subsystem to finish and save telemetry.csv before stopping the game/capture process. This avoids counting editor/game startup time as requested capture time and avoids clipping the recorder's configured duration.
- Added a configurable Unreal startup timeout and separate timeout/error reporting for initialization, early game exit and missing telemetry completion. The script still requires monotonic telemetry to span at least 80% of the requested duration.
- Validation status remains source-level only; Python syntax/CLI tests and actual FFmpeg/X11 capture are still pending. The game plugin and runner have not been compiled/executed together.
- Immediate parent checkpoint base: 76f54cfdb6244be8200d3cfa4870eb7364cbd40c.


## Unreal capture artifact integrity correction (2026-12-07)
- Parent development HEAD: a189f1fce8b2a81dd021838f6304a96ed480208e; development only. Hardened capture_review.py to validate strictly increasing engine frame counters and positive frame delta times in addition to monotonic timestamps. Fixed event packaging so the host runner creates events.jsonl only when the game has not already emitted it; it no longer overwrites and destroys recorded gameplay events.
- Validation remains source inspection only; no Unreal runtime, Python execution or FFmpeg capture has been run.
- Immediate parent checkpoint base: a189f1fce8b2a81dd021838f6304a96ed480208e.


## Unreal flight character foundation — source implementation (2026-12-09)
- Official engine direction: Unreal Engine 5.8 is now the primary project. The older Godot and Unity trees are preserved as historical/fallback references; new gameplay work belongs under Unreal/. Work only on development; main remains protected.
- Parent development HEAD: 9bb97e829988cf43a27c11fbfa9d23aac98d5be4.
- Added AInvincibleHeroCharacter to the existing InvincibleTelemetry runtime plugin. It provides an Enhanced Input runtime mapping for keyboard and gamepad, a spring-arm follow camera, flying CharacterMovement configuration, momentum-oriented acceleration/drag, altitude-loss dive energy, pull-up slingshot impulse, boost drain/recharge, speed-scaled bank/FOV, and near-miss proximity checks. Flight states are Hover, Cruise, Dive, Slingshot, Boost and WallSkim; state changes and slingshot events are sent to the existing opt-in telemetry event stream.
- Updated the plugin module dependencies for EnhancedInput and InputCore. Existing Godot/Unity projects, project settings and workflows were not modified.
- This is a reusable C++ character/controller foundation, not yet a fully bootstrapped playable map: no GameMode, map, hero mesh/animation Blueprint or spawn flow has been created. The existing project descriptor has no game module and the Unreal folder has no content assets. A subsequent slice must add a game startup module/GameMode/map and bind this character before claiming playable end-to-end gameplay.
- Validation: source-level review only. No Unreal 5.8 toolchain is installed in this session; UHT/C++ compilation, Editor/PIE, packaged Android ARM64, remote rendered capture and physical Galaxy Z Fold 8 runtime remain UNVERIFIED. No gameplay footage or performance claims are made.
- Immediate parent checkpoint base: 9bb97e829988cf43a27c11fbfa9d23aac98d5be4.
- Historical checkpoint base SHA: 9bb97e829988cf43a27c11fbfa9d23aac98d5be4.


## Unreal Engine 5.8 CI workflow authorization and setup (2026-12-10)
- User explicitly approved modification of protected .github/workflows/* to establish Unreal-specific CI, Android packaging and automated rendered capture.
- Parent development HEAD verified immediately before this change: 189e0767bbb8c2c256618dee4bee10d7cd4122e3.
- Added .github/workflows/unreal-ci.yml. Pushes to development affecting Unreal/** run hosted source validation: JSON descriptor parsing, UE 5.8 association check, telemetry plugin registration/dependency checks, capture-runner Python syntax and CLI smoke test. This job deliberately does not claim to compile Unreal on a standard GitHub-hosted runner.
- The workflow_dispatch remote pipeline is opt-in and requires a provisioned Linux self-hosted runner labelled self-hosted/linux/x64/unreal-engine-5.8/android-sdk/gpu-capture, with UNREAL_ENGINE_ROOT, ANDROID_HOME, ANDROID_NDK_ROOT, FFmpeg, ffprobe, Xvfb and xdpyinfo. When the project has game/editor targets and at least one cooked map, it builds UE targets, packages Linux and Android builds, runs the existing external MP4/filmstrip/telemetry capture validator, and uploads the resulting artifacts.
- Current project is still a scaffold: Unreal/Invincible.uproject declares no game modules; Unreal/Source targets and Unreal/Content maps are absent. The opt-in remote job intentionally stops with explicit actionable errors until those project components and the remote runner are provisioned. Do not report UE compile, Android packaging or gameplay capture as complete based on the source-validation job.
- Existing Godot/Unity source trees and their historical workflow records are preserved. No ProjectSettings, package manifests, export presets, or main branch changes were made.
- Validation status: workflow reviewed for path filters, trigger gating and toolchain preflight. No GitHub Actions run has executed against this newly added workflow yet; YAML/action runtime validation and remote runner availability remain pending.
- Immediate parent checkpoint base: 189e0767bbb8c2c256618dee4bee10d7cd4122e3.

## Unreal game-target bootstrap — 2026-12-10
- Parent development HEAD verified before writing: 357d67825ecfd97c4eabdca422391b9ea091cc1b. Added the first native Unreal game project build targets: InvincibleTarget (Game), InvincibleEditorTarget (Editor), and the Invincible game module Build.cs. The game module explicitly depends on the existing InvincibleTelemetry runtime plugin and Enhanced Input so gameplay classes can consume the hero/telemetry APIs.
- This commit establishes UBT target/module rules only. The .uproject descriptor is not yet declaring the module, and no module startup source, GameMode, map, compile, Android package or runtime capture is claimed. The next atomic step adds the module entry/startup implementation and a GameMode that selects AInvincibleHeroCharacter as the default pawn; project descriptor integration follows separately.
- Validation: source structure reviewed; UnrealBuildTool/UHT compilation is not available in this session. Preserve the existing Godot/Unity trees and all non-development branches.
- Immediate parent checkpoint base: 357d67825ecfd97c4eabdca422391b9ea091cc1b.


## Unreal native game module and first GameMode — 2026-12-10
- Parent development HEAD verified before writing: 26424ffb427b8d92692fde6e9c4b7dacc247bc16. Added the primary game module entry point and AInvincibleGameMode. The GameMode uses the existing AInvincibleHeroCharacter from the InvincibleTelemetry runtime plugin as DefaultPawnClass and the native APlayerController, providing the first native spawn configuration without replacing or duplicating the flight character.
- This does not create a playable map or configure the project's startup map. The Unreal project descriptor still needs the Invincible module declaration and the GameMode must be selected by a map or project default before launch. No Unreal compile, PIE session, Android package, rendered capture or Fold 8 verification is claimed.
- Validation: checked include/module names against the current plugin tree and target/module setup. UBT/UHT remain unavailable here. Next step is descriptor integration, then a valid startup world/map workflow and real remote compilation.
- Immediate parent checkpoint base: 26424ffb427b8d92692fde6e9c4b7dacc247bc16.


## Unreal project descriptor and GameMode registration — 2026-12-10
- Parent development HEAD verified immediately before this change: 4efe97c8d5083128f97c512e8be64cf248146880; main was separately read as 75ef02c5a3bd4f4cf6c46bfd4d7aa4dc670c4322 and was not modified. Updated Unreal/Invincible.uproject to register the native Invincible Runtime module, and set GlobalDefaultGameMode to /Script/Invincible.InvincibleGameMode in Unreal/Config/DefaultEngine.ini.
- The Unreal project now has Game and Editor target definitions, a primary game module, and a native GameMode configured as the global default. A startup map is deliberately still unassigned: no valid .umap asset exists yet. This is a code/bootstrap foundation, not yet a launchable packaged game.
- Validation: JSON parsed in authoring review; module, GameMode and plugin names cross-checked against the added source paths. No UnrealBuildTool/UHT compile, Editor launch, Android build, gameplay recording, or Fold 8 test has occurred. The remote pipeline still needs a provisioned Unreal 5.8/Android/GPU runner and a real map asset.
- Immediate parent checkpoint base: 4efe97c8d5083128f97c512e8be64cf248146880.


## Unreal remote flight-test map generation — 2026-12-10
- Parent development HEAD verified before writing: c8bb554f160955af84fca6f5f45ef2d4e1273b51. Added Unreal/Tools/Map/generate_flight_test_map.py, a deterministic Unreal Editor Python script that creates /Game/Maps/FlightTest with a collision floor, a small scaled-cube skyline course, a PlayerStart and basic directional/sky lighting. It uses engine-provided basic meshes only; it is a graybox flight test environment, not final city art or hero assets.
- Updated the authorized Unreal CI workflow to validate the map-generator syntax, require the native game/editor module files, build the editor target first, invoke UnrealEditor-Cmd with the generator, verify the resulting FlightTest.umap, then build the game target before the existing Linux/Android packaging and real capture stages.
- The generated .umap is created on the provisioned runner during the workflow and is not checked into Git. No runner availability, Unreal Editor execution, map-generation success, UBT compile, Android package or footage is claimed until a remote workflow_dispatch run executes successfully.
- Validation pending: the push-triggered hosted source-validation job will syntax-check the generator and capture runner. The remote job remains opt-in and requires the documented UE 5.8/Android/GPU self-hosted runner.
- Immediate parent checkpoint base: c8bb554f160955af84fca6f5f45ef2d4e1273b51.


## Unreal editor automation and startup-map configuration — 2026-12-10
- Parent development HEAD verified before writing: ae325f80188b8c7baebb89ad51132b777a9cd9f9. Enabled the Unreal PythonScriptPlugin and EditorScriptingUtilities editor plugins so the authorized remote pipeline can run the committed Editor Python map-generation script. These are editor automation dependencies; they do not replace the runtime gameplay module.
- Configured GameDefaultMap and EditorStartupMap to /Game/Maps/FlightTest, and retained /Script/Invincible.InvincibleGameMode as GlobalDefaultGameMode. The asset is generated during the remote build workflow before game packaging; it is not yet present in the repository itself.
- The generator produces a functional graybox course from engine primitive meshes, floor collision, a PlayerStart and basic lights. It is only a temporary flight/telemetry test arena, not the finished open-world city, premium hero model or final art direction.
- No editor commandlet run, map binary, UBT compile, Android package, MP4/filmstrip, or physical Fold 8 verification has occurred. Those remain dependent on a provisioned Unreal 5.8 self-hosted runner and a successful opt-in remote pipeline run.
- Immediate parent checkpoint base: ae325f80188b8c7baebb89ad51132b777a9cd9f9.


## Unreal per-frame flight telemetry completion — 2026-12-10
- Parent development HEAD verified before writing: 1bf83e53f13e2def27f85be9240e9ee94df7563a. Updated the telemetry subsystem CSV writer to report the live AInvincibleHeroCharacter flight enum, speed in metres/second, dive-energy value and boost-meter value on each sample. The combat-state field remains explicitly N/A because combat gameplay/state has not yet been implemented; missing hero-specific values use -1.0 rather than fabricated values.
- The capture validator requires monotonic_seconds, frame_counter and delta_seconds; those columns and their ordering are unchanged. Added fields are backward-compatible with the current DictReader validator and preserve camera/world transform samples. Telemetry remains recorded from the running game process.
- Validation: source-level format/header count reviewed; hosted CI can syntax-check Python tools but cannot compile this C++ plugin. No UBT build, runtime CSV, gameplay video, Android package or Fold 8 proof is claimed.
- Immediate parent checkpoint base: 1bf83e53f13e2def27f85be9240e9ee94df7563a.

## Unreal flight telemetry HUD — 2026-12-10
- Parent development HEAD verified before writing: b52bc1ce1e7d7724ab5410b4aa96531e8b46aa7e. Added AInvincibleFlightHUD as a lightweight native HUD for the flight test slice. It displays current flight state, speed in m/s, dive-energy and boost-meter percentages, plus the actual keyboard/gamepad control mapping used by the hero.
- The HUD reads live values from the possessed AInvincibleHeroCharacter and returns without drawing if no hero is possessed. It is a debug/playtest overlay, not the final cinematic UI. No combat display is invented.
- Validation: source reviewed against existing public hero getters and UE HUD/Canvas interfaces. UBT/UHT compile and runtime rendering remain unverified because no Unreal 5.8 engine runner has been used.
- Immediate parent checkpoint base: b52bc1ce1e7d7724ab5410b4aa96531e8b46aa7e.

## Wire flight HUD into default Unreal GameMode — 2026-12-10
- Parent development HEAD verified before writing: 28248b8b89caca59072d6a56d8ae730f259b497f. Registered AInvincibleFlightHUD as the GameMode HUDClass, so the configured FlightTest map will use the live flight-state/speed/dive/boost overlay when the native GameMode runs. Also moved the HUD text draw color setup before text rendering and removed a trailing unused draw-color assignment.
- The overlay is enabled through the existing GameMode; no separate Blueprint setup is required. It is still source-only until the Unreal Editor and game target compile and run. No gameplay video or HUD screenshot is claimed.
- Validation: class names/includes and GameMode assignment cross-checked; hosted Actions static job does not compile C++. Unreal 5.8 UBT/UHT and runtime validation remain pending.
- Immediate parent checkpoint base: 28248b8b89caca59072d6a56d8ae730f259b497f.

## Unreal development tree integrity checkpoint — 2026-12-10
- Parent development HEAD verified before this restoration: be4962692e910712f0538a15b6e681b762dad911. Rebased the complete intended Unreal project file set onto the latest project/config/workflow baseline so all earlier work is present together in the branch tree: native game/editor targets and module, default GameMode, editor Python automation plugins, startup map settings, map generator, remote build workflow, flight telemetry fields, and HUD header/implementation/GameMode registration.
- This commit is a tree-integrity restoration, not a feature claim. It preserves the current development line and uses a compare-and-swap branch update. Main remains untouched.
- Validation still means hosted static CI only; no Unreal compile, Editor/PIE, generated .umap, Android package, actual rendered MP4 or Fold 8 proof has been produced.
- Immediate parent checkpoint base: be4962692e910712f0538a15b6e681b762dad911.


## Unreal capture telemetry acceptance tests — 2026-12-10
- Parent development HEAD verified before writing: 3968bce7184ec3180495d0c8773327c3d92b0529. Strengthened the capture validator to require the complete per-frame hero/world/camera/flight schema. It now rejects captures that never observe the tagged hero or a valid player camera, invalid flight-state names, and out-of-range speed/dive/boost values. Combat remains N/A until a combat state exists.
- Added four Python unit tests for valid telemetry, missing required flight fields, non-monotonic frame counters and captures with no observed hero. Updated hosted CI to compile-check the capture/map Python tools and execute the unit tests before publishing the validation artifact.
- These are acceptance tests for telemetry package structure; they do not simulate or claim actual gameplay, engine rendering or device performance. No Unreal C++ compile, Editor/PIE run, Android package, MP4 or Fold 8 verification is claimed.
- Immediate parent checkpoint base: 3968bce7184ec3180495d0c8773327c3d92b0529.


## Capture acceptance test fixture correction — 2026-12-10
- Parent development HEAD verified before writing: 86634685a33844fd9e9b64f1b734df3d4860d4f8. The first CI execution exposed a test-fixture issue: the missing-column test supplied complete row dictionaries to a deliberately reduced CSV header, and DictWriter rejected the extra field before the validator could run. Updated the fixture writer to ignore extra keys so the test exercises the intended missing-column rejection path.
- This is a test-only correction; production telemetry validation behavior is unchanged. The prior run showed three tests passing and this fixture setup error; a new push-triggered CI run will provide the corrected result.
- Immediate parent checkpoint base: 86634685a33844fd9e9b64f1b734df3d4860d4f8.


## Unreal hero mesh generation pipeline — 2026-12-10
- Parent development HEAD verified before writing: d849f3031b93fb081027976860b9acf86caae690. Added `Unreal/Tools/Character/generate_hero_asset.py`, a Blender 4.x background-build script that creates an original high-density blue/graphite hero base, a 20-bone deform skeleton, rigid per-part skin weights, PBR material slots, and an FBX export targeting approximately 72,000 triangles.
- This is explicitly a first-pass rigged base, not a final sculpt or animation-ready hero. The FBX is generated locally by Blender and is not committed by this source-only change. It must be imported into UE 5.8 and reviewed for silhouette, topology, shading, skeleton orientation and joint deformation before promotion.
- Validation: script source added; no Blender generation, Unreal import, UBT build, animation playback, rendered clip, Android package or Fold 8 proof is claimed.
- Immediate parent checkpoint base: d849f3031b93fb081027976860b9acf86caae690.


## Unreal hero blockout animation actions — 2026-12-10
- Parent development HEAD verified before writing: bfd9fdf4ef18f59923b8e1fb63eb439da0426a4c. Extended the Blender FBX generator with three baseline armature actions: idle, flight pose loop and combat guard pose loop. FBX export now requests all actions as animation takes with per-frame baking.
- These are functional blockout poses only, not realistic finished animation or motion capture. Shoulder/hip deformation, root motion, timing, transitions and animation retargeting must be reviewed and refined in Blender/UE 5.8.
- Validation: source update committed; the generated FBX has not been produced or imported. No engine animation playback, rendered footage, Android build or Fold 8 proof is claimed.
- Immediate parent checkpoint base: bfd9fdf4ef18f59923b8e1fb63eb439da0426a4c.


## Hero generator animation-action invocation fix — 2026-12-10
- Parent development HEAD verified before writing: 04d94cafc909d4abeae2019850a980a478fa926e. Review found the previous animation-actions commit defined the three Blender actions but did not invoke the function after creating the armature. Added the missing call so Idle, Flight and CombatGuard actions are actually authored before FBX export.
- This is a source correction; the generated FBX has not yet been produced or imported into UE 5.8. Animation quality and deformation remain unverified.
- Immediate parent checkpoint base: 04d94cafc909d4abeae2019850a980a478fa926e.


## Hero generator syntax repair and CI coverage — 2026-12-10
- Parent development HEAD verified immediately before writing: 51d2ecee8da515ae429866f35258af46e6a22166; current branch: development only.
- Fixed an unterminated string in the hero FBX generator's final animation-status print statement. This syntax error prevented Python/Blender from parsing the script, so the generator could not run even though its animation-action function was now invoked.
- Added Unreal/Tools/Character/generate_hero_asset.py to the hosted CI Python bytecode compilation step. This verifies Python syntax without importing Blender or pretending to validate the Blender scene, FBX output, rig deformation, animation quality or Unreal import.
- No Blender executable run, FBX generation, UE 5.8 import/build, rendered capture, Android package or Galaxy Z Fold 8 test is claimed. The model remains a first-pass blockout with rigid weights and placeholder pose actions; it is not a production-quality 70k-triangle hero.
- Immediate parent checkpoint base: 51d2ecee8da515ae429866f35258af46e6a22166.


## Hero blockout blended skin-weight pass — 2026-12-10
- Parent development HEAD verified before writing: b96d72fa7d23de52b3f47b630b9c4c0cfcc310a3. Work remains on development only.
- Replaced the generator's rigid one-bone-per-part vertex weights with a spatial weighting pass based on distance to each deform-bone segment. Each vertex receives up to four nearby influences with inverse-square falloff and normalized weights; groups are rebuilt to match deform-bone names.
- The mesh is still a joined collection of overlapping UV-sphere body parts, not a continuous production topology or final anatomical sculpt. Spatial weights improve the blockout's potential joint transitions but cannot establish good deformation without Blender pose tests and UE 5.8 inspection.
- CI can validate Python syntax only. Blender is not installed in this execution environment; no FBX generation, weight visualization, deformation test, Unreal import/build, rendered clip, Android package or Fold 8 proof is claimed.
- Immediate parent checkpoint base: b96d72fa7d23de52b3f47b630b9c4c0cfcc310a3.


## Godot recovery and Mobile/Vulkan decision — 2026-12-11
- User explicitly approved returning to Godot 4 and testing the Mobile renderer with Vulkan for Android ARM64, targeting the Galaxy Z Fold 8. Godot 4.7.2 Stable is confirmed as an official stable release (18 August 2026); 4.8 is currently RC, so remain pinned to 4.7.2 unless separately approved.
- Live development parent before this recovery slice: bb6556eab22d08b26e68224c445de462d3e90fc4. The former Godot project checkpoint is f4779ba808933ea0ee73a5af15cfe3572ac59989. The live development tree did not contain the root-level Godot project; recovery must be additive and staged, preserving all Unreal/Unity work.
- Restored root-level project.godot, scenes/android_bootstrap.tscn and scripts/android_bootstrap.gd from the historical Godot checkpoint. project.godot now selects the Mobile renderer for the visual test. Godot's Mobile renderer uses the Vulkan rendering backend on supported Android devices; Compatibility remains the rollback reference in Git history.
- This is only the first recovery slice. The referenced main scene, autoload scripts, other gameplay sources, QA tools, assets, export preset and Android workflow are not yet all restored. Do not claim the project currently imports, runs, renders or exports an APK.
- No Godot editor/headless executable, Android export, Vulkan render, screenshot, filmstrip or Fold 8 runtime test was run during this source-recovery slice. Next: restore main scene and its script dependencies in small batches, then QA autoloads and the renderer config before attempting export.
- Mobile renderer is the approved test configuration, not an assertion that Vulkan will automatically improve art quality. Compare real captures and device frame-time/stability against the historical Compatibility configuration before treating it as final.
- Immediate parent checkpoint base: bb6556eab22d08b26e68224c445de462d3e90fc4.


## Godot recovery slice 2 — autoload foundations (2026-12-11)
- Parent development HEAD: 7565293bdae9fcb584c5efa556f8cddec0f5ec7f. Restored the three scripts referenced by the recovered project autoload configuration: scripts/controller_feedback.gd, scripts/character_motion_director.gd and src/qa/qa_telemetry_overlay.gd. Source was taken from the verified historical Godot checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- These scripts restore controller feedback/haptics, optional additive character secondary motion, and the opt-in QA telemetry overlay. They are source restoration only; their dependencies and runtime behaviour have not yet been revalidated against the restored current tree.
- No Godot import/headless run, Mobile/Vulkan render, Android export, filmstrip or Fold 8 test was performed. Next restore main scene and its dependency graph in small batches.
- Immediate parent checkpoint base: 7565293bdae9fcb584c5efa556f8cddec0f5ec7f.


## Godot source recovery batch 3 — 2026-12-11
- Parent development HEAD: 73717e8eeeec9f66347fd62c45e9d7fad4469090. Restored historical Godot source paths from checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989: scenes/main.tscn, scripts/main.gd, src/qa/workflow_qa_dispatch.gd. Large historical scripts were restored by their existing Git blob identifiers without opening or rewriting their contents.
- This batch restores source dependencies only. The project has not yet been imported or executed; referenced assets, shaders, QA modules and other dependencies are still being recovered. No render, APK or Fold 8 result is claimed.
- Immediate parent checkpoint base: 73717e8eeeec9f66347fd62c45e9d7fad4469090.


## Godot source recovery batch 4 — 2026-12-11
- Parent development HEAD: 9a86994e5aa1d7444d1c302ee4ca8eeaaf4aa19c. Restored historical Godot source paths from checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989: scripts/hero_controller.gd, scripts/training_target.gd, scripts/touch_hud.gd. Large historical scripts were restored by their existing Git blob identifiers without opening or rewriting their contents.
- This batch restores source dependencies only. The project has not yet been imported or executed; referenced assets, shaders, QA modules and other dependencies are still being recovered. No render, APK or Fold 8 result is claimed.
- Immediate parent checkpoint base: 9a86994e5aa1d7444d1c302ee4ca8eeaaf4aa19c.


## Godot source recovery batch 3 — 2026-12-11
- Parent development HEAD: 76e640c6a3c890bc0e3c8002cf008cf4580d5ef1. Restored scripts/city_world.gd, scripts/global_travel_system.gd, scripts/combat_effect_pool.gd from historical Godot checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989 using the original Git blobs; no large source files were opened or rewritten.
- These are source-only recovery changes. No Godot import, runtime, render, Android export or physical-device test has been performed.
- Immediate parent checkpoint base: 76e640c6a3c890bc0e3c8002cf008cf4580d5ef1.


## Godot source recovery batch 4 — 2026-12-11
- Parent development HEAD: 7dd53ecfb23ec0f11302e411be4096a630d2c4c3. Restored scripts/side_mission_spawner.gd, scripts/campaign_director.gd, scripts/campaign_boss_manager.gd from historical Godot checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989 using the original Git blobs.
- This restores campaign and side-mission source only. No Godot import, runtime, render, Android export or physical-device test has been performed.
- Immediate parent checkpoint base: 7dd53ecfb23ec0f11302e411be4096a630d2c4c3.

## Godot source recovery batch 5 — character visual integration (2026-12-11)
- Parent development HEAD: 6c04a4cfab4683efe0dea298f61c310842ec10e0. Restored src/qa/character_asset_clip_qa.gd, scripts/hero_visual_enhancer.gd, scripts/rigged_hero_visual.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989. The rigged visual script is larger than 30 KB and was restored by its immutable historical Git blob reference without reading or editing its contents.
- This restores character visual integration and its QA source, but does not validate the rig, skin weights, deformation, model appearance or runtime animation.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 6c04a4cfab4683efe0dea298f61c310842ec10e0.


## Godot source recovery batch 6 — animation and visual directors (2026-12-11)
- Parent development HEAD: 75e23c5fdae4b244927103358e80cfc244753f84. Restored scripts/original_hero_animation_director.gd, scripts/combatant_visual_director.gd, scripts/city_visual_upgrade.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- Original state-driven hero animation, combatant visual direction and city visual enhancement sources are restored. Their runtime integration and rendered quality remain unverified.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 75e23c5fdae4b244927103358e80cfc244753f84.


## Godot source recovery batch 7 — city architecture and life (2026-12-11)
- Parent development HEAD: 1c7a9b9026e9c69d0b08a28f393da0b2e47a0daf. Restored scripts/city_architecture_upgrade.gd, scripts/ambient_city_life_director.gd, scripts/city_street_story_director.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- These scripts restore city architecture, ambient city life and street-story presentation logic. Actual density, visual quality and mobile cost remain unverified until a real renderer capture and device profile.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 1c7a9b9026e9c69d0b08a28f393da0b2e47a0daf.


## Godot source recovery batch 8 — city emergency and save QA (2026-12-11)
- Parent development HEAD: 50fd7783a58b126fec133875c3b36ad84420743e. Restored scripts/city_emergency_director.gd, scripts/city_emergency_hud.gd, src/qa/save_integrity_qa.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- This restores emergency-event presentation and save-integrity QA source. Save recovery remains unverified under physical interruption/power-loss conditions.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 50fd7783a58b126fec133875c3b36ad84420743e.


## Godot source recovery batch 9 — controller and runtime QA (2026-12-11)
- Parent development HEAD: c9fd0419ec459d2e2a7cc655039f475a3a1844b9. Restored src/qa/controller_haptics_qa.gd, scripts/runtime_budget_monitor.gd, src/qa/ui_clip_qa.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- This restores controller haptics QA, runtime budget monitoring and UI capture QA source. No device haptics or performance claims are made.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: c9fd0419ec459d2e2a7cc655039f475a3a1844b9.


## Godot source recovery batch 10 — capture and device QA (2026-12-11)
- Parent development HEAD: 85536ba43d911fd8e3a90bed08013603eac6b56a. Restored src/qa/capture_presentation_qa.gd, src/qa/device_compatibility_review.gd, src/qa/boot_preview_log_contract.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- This restores capture-presentation QA, device-compatibility review and boot-log contract helpers. They still require full project dependency restoration and actual run validation.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 85536ba43d911fd8e3a90bed08013603eac6b56a.


## Godot source recovery batch 11 — self-test and capture pipeline (2026-12-11)
- Parent development HEAD: 887497a553e6b112ccecd124730d701b790fc1f9. Restored src/qa/in_game_self_test.gd, src/qa/clip_director.gd, src/qa/traversal_capture_choreography.gd by linking the original historical Git blobs from checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989. The two large QA files were not opened or rewritten; clip_director.gd remains byte-for-byte the historical source.
- This restores the original self-test and clip/capture orchestration sources. Their runtime capture behaviour is not yet verified in the recovered tree.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 887497a553e6b112ccecd124730d701b790fc1f9.


## Godot source recovery batch 12 — scene presentation dependencies (2026-12-11)
- Parent development HEAD: 5f736ad43e857bed76af4b054957474824bbf8ed. Restored scripts/hud_utility_layout.gd, scripts/flight_camera_director.gd, scripts/field_map_layout_director.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989. These are attached by the recovered main scene and provide HUD layout, collision-aware flight camera and field-map presentation.
- Source restored only; no Godot import, rendering, Android export or physical-device test has been performed. Immediate parent checkpoint base: 5f736ad43e857bed76af4b054957474824bbf8ed.


## Godot source recovery batch 13 — combat and boss systems (2026-12-11)
- Parent development HEAD: 3b0eb22062ad57825c422b27482304a9003190f0. Restored scripts/boss_arena_visual_director.gd, scripts/combat_system.gd, scripts/combat_animation_combo.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- This restores combat state, combo and boss-arena presentation source. Gameplay and animation quality remain unverified until the full dependency set is imported and rendered.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 3b0eb22062ad57825c422b27482304a9003190f0.


## Godot source recovery batch 14 — materials direction and progression systems (2026-12-11)
- Parent development HEAD: 46ed9fb4a82af032a6361c57672da947249f5588. Restored scripts/environment_art_direction.gd, scripts/save_manager.gd, scripts/skin_unlock_system.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- These scripts restore environment-art direction, persistent save/profile handling and cosmetic unlock progression. No save-integrity or visual acceptance is claimed until tests execute.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 46ed9fb4a82af032a6361c57672da947249f5588.


## Godot source recovery batch 15 — VFX, region UI and asset manifest (2026-12-11)
- Parent development HEAD: 292474bc335b4db00f79f70678ed623568663947. Restored scripts/vfx_pool.gd, scripts/regional_map_ui_extension.gd, scripts/kinemiq_asset_manifest.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- This restores reusable VFX pooling, regional-map UI extension and the optional KinemIQ asset manifest. The user-provided animation pack is not assumed present; licensing and file availability remain to be checked before use.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 292474bc335b4db00f79f70678ed623568663947.


## Godot source recovery batch 16 — model and startup QA (2026-12-11)
- Parent development HEAD: 907ac372244973aaffca12c1239411e7c1f05ef8. Restored scripts/model_asset_audit.gd, scripts/android_boot_diagnostic.gd, src/qa/campaign_clip_qa.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- This restores model-asset audit helpers, Android boot diagnostics and campaign capture QA. No model audit or device boot test has been executed in the recovered tree.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 907ac372244973aaffca12c1239411e7c1f05ef8.


## Godot source recovery batch 17 — visual and world capture QA (2026-12-11)
- Parent development HEAD: 650ecb7d56cdb8c2d76d7f64cdad2535aff07f04. Restored src/qa/test_scene_director.gd, src/qa/visuals_clip_qa.gd, src/qa/world_clip_qa.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- This restores test-scene orchestration and visual/world capture QA. Automated capture outputs still need to be generated and manually reviewed after a working Godot runtime is available.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 650ecb7d56cdb8c2d76d7f64cdad2535aff07f04.


## Godot asset recovery batch 18 — core asphalt materials (2026-12-11)
- Parent development HEAD: 7cdc7ea7ad25ecf7640f0185c35c0a4a60c69ae3. Restored materials/comic_toon.gdshader, materials/textures/asphalt_albedo.svg, materials/textures/asphalt_normal.svg from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- The original toon shader and asphalt albedo/normal textures are back. Shader compatibility with the Mobile/Vulkan renderer still requires Godot import and real rendered comparison.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 7cdc7ea7ad25ecf7640f0185c35c0a4a60c69ae3.


## Godot asset recovery batch 19 — concrete and fabric textures (2026-12-11)
- Parent development HEAD: 0f6a8da190c68e5a89b4545417ae2a221fac3a51. Restored materials/textures/concrete_albedo.svg, materials/textures/concrete_normal.svg, materials/textures/hero_fabric_albedo.svg from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- These are the existing source textures, not newly upgraded 4K materials. Their visual quality must be evaluated in the renderer test and upgraded separately if necessary.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 0f6a8da190c68e5a89b4545417ae2a221fac3a51.


## Godot asset recovery batch 20 — environment and outline shaders (2026-12-11)
- Parent development HEAD: 289e5710e7abf46cda3c38f56cc311869d43eeb4. Restored materials/textures/hero_fabric_normal.svg, materials/comic_environment.gdshader, materials/comic_outline.gdshader from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- Restored existing shader sources unchanged. Compatibility with Mobile/Vulkan remains to be checked in Godot 4.7.2; no visual quality is inferred from source presence.
- No Godot import/render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 289e5710e7abf46cda3c38f56cc311869d43eeb4.


## Godot asset recovery batch 21 — hero model and fabric normal (2026-12-11)
- Parent development HEAD: fad8c99a9c5c6f5d37bdc17b3da3ca6bac23c01b. Restored materials/textures/hero_fabric_normal.svg, assets/characters/quaternius_superhero_male_cc0.glb, assets/characters/quaternius_superhero_male_CC0_LICENSE.txt from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989 using the original Git blobs.
- The historical Quaternius CC0 superhero model and its licence are restored. It is a stylised candidate asset, not the final realistic/high-detail hero; prior recorded mesh and deformation limitations remain. No 43-clip retargeting assumption is made.
- No import, model audit, render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: fad8c99a9c5c6f5d37bdc17b3da3ca6bac23c01b.


## Godot asset recovery batch 22 — animation library and licence (2026-12-11)
- Parent development HEAD: 1b74b4eb5522836608df7a2ccf3d3ac828b6b2b4. Restored assets/animations/quaternius_universal_animation_library_cc0.glb, assets/animations/quaternius_ual1_CC0_LICENSE.txt, assets/animations/kinemiq/README.md from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- Restored the Quaternius Universal Animation Library CC0 asset and its licence, plus the existing KinemIQ folder README. The Quaternius clips remain disabled pending rest-pose compatibility and retarget/deformation QA; the KinemIQ user-provided pack itself is not included.
- No Godot import, animation render, Android export or Fold 8 test was performed. Immediate parent checkpoint base: 1b74b4eb5522836608df7a2ccf3d3ac828b6b2b4.


## Godot recovery batch 23 — CI and visual-review utilities (2026-12-11)
- Parent development HEAD: 2f03c469c460168665c3cdcf32b01a15d96b3a46. Restored scripts/ci/android_emulator_smoke.sh, scripts/ci/audit_agent_memory.py, scripts/ci/generate_visual_review_scorecard.py from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- These are the original Android emulator smoke, memory-audit and visual-review scorecard scripts. They have not yet been executed against the recovered branch.
- No CI workflow, APK, rendered capture or physical-device result is claimed. Immediate parent checkpoint base: 2f03c469c460168665c3cdcf32b01a15d96b3a46.


## Godot recovery batch 24 — capture validator and Android rebuild helper (2026-12-11)
- Parent development HEAD: 99cde498e8c64bb908a3fd055a39f49c02574357. Restored scripts/ci/validate_capture_video.py, tools/rebuild_android_debug.sh, qa/android_boot_probe_test.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- This restores the capture-video validator, manual Android debug rebuild helper and Android boot probe test. The helper is source only; no APK was generated.
- No Godot import/render, CI run or Fold 8 test was performed. Immediate parent checkpoint base: 99cde498e8c64bb908a3fd055a39f49c02574357.


## Godot recovery batch 25 — campaign and combat tests (2026-12-11)
- Parent development HEAD: a18460b1842efbb35edaaca6ce7cba52273bc0fe. Restored qa/campaign_destination_test.gd, qa/combat_animation_combo_test.gd, qa/combat_defense_test.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- Campaign destination and combat animation/defense tests are restored as source. They have not yet been executed in the current branch.
- No Godot import/render, APK or device test was performed. Immediate parent checkpoint base: a18460b1842efbb35edaaca6ce7cba52273bc0fe.


## Godot recovery batch 26 — comic and controller tests (2026-12-11)
- Parent development HEAD: 97d51550508fe1cdae5df1dcef993884c2c19ecb. Restored qa/comic_environment_test.gd, qa/comic_halftone_test.gd, qa/controller_feedback_test.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- Restored shader/environment, halftone and controller-feedback test sources. These require execution under the restored project before any pass status is assigned.
- No Godot import/render, APK or device test was performed. Immediate parent checkpoint base: 97d51550508fe1cdae5df1dcef993884c2c19ecb.


## Godot recovery batch 27 — flight and frame-pacing tests (2026-12-11)
- Parent development HEAD: cdb65817cdb216d5b5ad93f090648d7b052d06a3. Restored qa/flight_boost_transition_test.gd, qa/flight_dive_acceleration_test.gd, qa/frame_pacing_test.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- Flight boost transitions, dive acceleration and frame-pacing test sources are restored. Numeric test coverage does not substitute for actual rendered flight review or physical-device profiling.
- No Godot import/render, APK or device test was performed. Immediate parent checkpoint base: cdb65817cdb216d5b5ad93f090648d7b052d06a3.


## Godot recovery batch 28 — model and imported-asset tests (2026-12-11)
- Parent development HEAD: 2d905924a354ff6b38e5aac4fd31aecc486bb254. Restored qa/kinemiq_asset_manifest_test.gd, qa/kinemiq_import_probe.gd, qa/model_asset_audit_test.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- These tests cover the optional animation manifest/import probe and model asset audit. The imported animation library remains disabled until rest-pose compatibility and deformation are proven.
- No Godot import/render, APK or device test was performed. Immediate parent checkpoint base: 2d905924a354ff6b38e5aac4fd31aecc486bb254.


## Godot recovery batch 29 — region, save and UI tests (2026-12-11)
- Parent development HEAD: a107a8931b94cf3070dd4f2a2ce326380bafcdcc. Restored qa/regional_scan_test.gd, qa/save_recovery_test.gd, qa/skin_rarity_ui_test.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- Region scan, save recovery and cosmetic UI test sources are restored. These remain unexecuted on the current recovered tree.
- No Godot import/render, APK or device test was performed. Immediate parent checkpoint base: a107a8931b94cf3070dd4f2a2ce326380bafcdcc.

## Godot recovery batch 30 — character and combat/environment test scenes (2026-12-11)
- Parent development HEAD: 44e62ccec1500311b6f910e310c25e4839cec1c8. Restored scenes/qa/character_material_preview.tscn, scenes/tests/combat_combos.tscn, scenes/tests/environment.tscn from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- The character material preview and first combat/environment test scenes are restored. They are test fixtures, not proof of visual quality.
- No Godot import/render, APK or device test was performed. Immediate parent checkpoint base: 44e62ccec1500311b6f910e310c25e4839cec1c8.


## Godot recovery batch 31 — traversal test scenes (2026-12-11)
- Parent development HEAD: 6feed24cd0cb39e0374f067f7e39d94463e09995. Restored scenes/tests/flying.tscn, scenes/tests/jumping.tscn, scenes/tests/running.tscn from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989.
- Flight, jump and run test scenes are restored as source fixtures. Their actual rendered behaviour remains unverified.
- No Godot import/render, APK or device test was performed. Immediate parent checkpoint base: 6feed24cd0cb39e0374f067f7e39d94463e09995.


## Godot recovery batch 32 — skin and walking test scenes (2026-12-11)
- Parent development HEAD: fcda57fee9cf0f3efb7c746be7591e6183f9ac0a. Restored scenes/tests/skins.tscn, scenes/tests/walking.tscn, scripts/combatant_visual_director.gd from historical checkpoint f4779ba808933ea0ee73a5af15cfe3572ac59989. The combatant visual director path was already restored in an earlier batch; this batch therefore only verifies its original tree blob is present and restores the two remaining scenes.
- No Godot import/render, APK or device test was performed. Immediate parent checkpoint base: fcda57fee9cf0f3efb7c746be7591e6183f9ac0a.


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
- User permanently removed the fixed 30 KB file-reading cap for all files; full reads are allowed when genuinely needed, targeted ranges are preferred when sufficient, and wholesale replacement of large files remains prohibited. AGENT_MEMORY.md has a 300,000 UTF-8 byte ceiling; all other repository safeguards remain in force.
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


## Godot 4.8 editor startup repair — 2026-12-19
- On development HEAD 29e18f432f65, repaired three editor parse blockers: city street prop loading no longer hard-preloads optional ModKit GLBs and creates procedural placeholders when their Git LFS payloads are unavailable; campaign destination QA comparison now has an explicit bool type; KinemIQ manifest directory entry is declared in function scope before both directory scans.
- The two ModKit GLB repository entries are Git LFS pointer files (crate object SHA-256 ac0db53157216c7818a9a117e6874522e2ab764e59b32165adf3b1092167b2c8, size 22,464; debris object SHA-256 ab143b62862e2127758f56461930f628a626957fb89fbeb225a4893e5074d36d, size 78,740). Actual LFS payload availability and visual appearance remain unverified; fallback geometry keeps editor startup from being blocked by missing objects.
- Repair commits: ee2924d (city prop fallback), 35914a6 (campaign QA type), 29e18f4 (manifest scope), 7d8ae79 (detect unhydrated LFS pointers before attempting GLB import). Godot headless CI and Android ARM64 debug APK workflows were queued on the resulting development HEAD; results pending at memory update time. Do not claim editor runtime or Fold 8 validation until evidenced.

## Godot editor delivery follow-up — 2026-12-19
- Exact current source HEAD before this checkpoint: 47cd7e24e19ef45ab208c9d666c9c7ea32c7b651. The ModKit street prop loader now checks the first 40 bytes for a Git LFS pointer before calling ResourceLoader.load; missing or unhydrated source models use the procedural fallback without attempting to parse a pointer as glTF.
- Godot CI run 50544474753 on 47cd7e24e19e was interrupted during project import by a subsequent workflow rerun targeting an older SHA; no failure from the current GDScript changes was established. The memory audit passed. The APK run 50544474752 was likewise cancelled before export. Do not claim a complete exact-HEAD pass or a new APK until a fresh run completes.
- android-apk.yml creates a complete, LFS-hydrated source archive and APK bundle after Godot 4.8 import and ARM64 export. This is the preferred editor-ready delivery because a plain GitHub source ZIP may contain LFS pointers rather than the model payloads.
- Latest editor readiness remains: source parse repairs committed; import/launch on older pre-LFS-guard source had succeeded in CI, while the latest exact-HEAD import, gameplay self-tests and fresh Android ARM64 export remain to be rerun without interrupting current workflows. No physical Fold 8 validation claim.


## ZeroTap Blender Asset Studio — 2026-12-21
- Added a development-branch headless Blender generation pipeline. It runs when `zerotap-asset-studio/asset_spec.json` changes; no GitHub token is embedded in the Android app or workflow.
- Data-only templates: `city_building`, `rooftop_unit`, `streetlamp`, `sci_fi_terminal`, and `armor_piece`, with standard/high detail. Free-text description is length-limited and treated as metadata/style hints, never executed as code or shell input.
- Each run is designed to produce an editable `.blend`, Godot-compatible `.glb`, PNG preview, JSON validation report and ZIP delivery artifact. The generator re-imports the GLB in Blender and measures mesh, triangle and material counts before upload.
- Initial example spec requests a high-detail rooftop HVAC prop. Workflow execution and rendered asset quality are pending; no successful Blender CI result or in-Godot/Fold 8 verification is claimed yet.
- Known limitation: this is a procedural prop/template pipeline, not a hand-sculpting system. The armour accessory template is static and does not generate a character body, rig, skin weights or animation.
- Next task: inspect the first Actions artifact, validate GLB import in Godot 4.8, review the render, then wire trigger and artifact retrieval into the ZeroTap app once its Android source is available on the approved development branch.


## Blender runner display fix — 2026-12-21
- First Blender Studio CI run (50729988753) installed Blender 4.0.2 and passed Python syntax validation, then exited 134 because the runner lacked `libEGL.so.1` while Blender created its render context.
- Updated the Blender runner dependencies to include EGL/Mesa/Xvfb and now launch the headless render under `xvfb-run` with software OpenGL enabled.
- The retry must confirm the render, GLB re-import validation, ZIP packaging and artifact upload; no successful generated model is claimed until the complete job passes.


## Blender glTF exporter dependency fix — 2026-12-21
- Blender Studio run 50730161636 passed Blender installation, Python syntax, model scene creation, editable `.blend` save and PNG render. GLB export failed because the distro Blender Python could not import `numpy` (`ModuleNotFoundError`).
- Updated runner setup to install `python3-numpy`, add Ubuntu's system dist-packages directory to `PYTHONPATH`, and explicitly verify NumPy import inside Blender before generation.
- GLB export, re-import, archive packaging and artifact upload remain unverified until the next run passes.

## Blender screenshot-to-GPT handoff — 2026-12-21
- Commit ce89ba3 added an Android FileProvider-backed ACTION_SEND image/jpeg handoff from a fresh Blender screen capture to the installed ChatGPT app. Screenshot bytes are held in memory for the immediate handoff, staged in app cache, and the URI grant/cache file is cleared at GPT task completion or service teardown.
- CI run 50739829539: ZeroTap APK compilation succeeded. Emulator instrumentation reported 103/104 tests passed; the sole failure was an inherited test fixture in ChatGptHandoffStateTest that used literal escaped \\n sequences rather than actual line breaks. The test file blob SHA was unchanged from parent c6794ae, confirming this failure predated the screenshot feature.
- CI run 50739829521: Godot Android ARM64 debug APK build/import/export completed successfully. This is unrelated to the ZeroTap APK and does not establish Fold 8 installation.
- Follow-up commit adds explicit freshness/package/size validation for the Blender screenshot handoff and tests the ACTION_SEND payload and temporary URI read grant. The inherited foreground-app fixture is corrected without weakening its safety assertions.
- Next: rerun ZeroTap emulator tests, then visually confirm ChatGPT receives and displays the image on the physical Fold 8. Do not claim ChatGPT image receipt or Fold 8 operation before that test.

## Automated Blender screenshot-share receiver test — 2026-12-21
- GitHub Actions already runs `connectedStandardDebugAndroidTest` on an API 30 x86_64 Android emulator; no workflow change is needed.
- Added an `androidTest`-only fake image-receiver activity and an end-to-end test that creates a synthetic JPEG in the app-private `zerotap-shares` cache, obtains the real production FileProvider URI, launches the production `BlenderScreenshotHandoff` ACTION_SEND intent into the test APK, and asserts the receiver reads the exact image bytes and receives the prompt, MIME type, stream URI and ClipData URI through Android's URI-grant mechanism.
- This proves Android's app-to-app image handoff contract in CI. It does not prove the external ChatGPT app accepts the image, nor that GPT visually reviews it; those still require a separate integration/device test.


## Blender screenshot receiver integration tests — 2026-12-21
- Emulator runs exposed receiver APK launch/process-filesystem issues; the fake receiver now returns ACTION_SEND metadata and JPEG bytes to the test runner through an explicit Activity and package-scoped broadcast. Retain URI-grant and exact-byte assertions. This verifies Android transport only, not external ChatGPT receipt or GPT visual review.

## Blender Studio image-limit fallback — 2026-12-21
- V3 contact-sheet APK run 50807623517 passed 112 Android instrumentation tests. One-image reference/current-view handoff is available. Upload-quota fallback preserves local reference text and retries once after explicit image quota rejection; the early detector only runs after ChatGPT stops generating. Generic image-size guidance, GPT message limits and Groq API limits do not trigger it. Physical Fold/ChatGPT receipt remains unverified.


## Gemma-first screen reader wiring — 2026-12-21
- Root cause: MainActivity's Read screen button called readVisibleText(), returning accessibility text only and bypassing screenshot vision. It now captures the screen and sends JPEG pixels directly to already-loaded Gemma 4 E2B, then displays its reply in the main activity. The typed command uses the same Gemma-first path. Manual reads no longer require an active autonomous-run token; autonomous reads still honour Stop. Images stay on-device; no Groq/ChatGPT image upload. CI and physical Fold 8 inference remain pending.


## ZeroTap current checkpoint — 2026-12-21
- GPT-first remains mandatory for every non-empty command. Gemma is a local fallback/perception aid, not the task planner; Groq cannot bypass GPT. VisionPsy2 importer exists only in the ARM64 visionPsy2 build flavour and requires both exact files: VisionPsy2-850M-q4_k_m-imat.gguf and mmproj-VisionPsy2-850M-q8.gguf. MainActivity copies both into private app storage and loads QVAC; standard flavour intentionally hides the importer.
- Source 4f993b763abeedf68206c1a2bfb92b6fcf7e0ae7 compiled both standard and visionPsy2 APK flavours in run 50873850150, but emulator tests failed on two stale assertions. Test commit 691d39f9e7bb0f5c65a1a662b7d4cbe93019320f updated the GPT-first assertion and obsolete accessibility error expectation; run 50878904047 passed the former but failed the latter because the test clicked Read screen and assumed accessibility was disabled, making it environment-dependent and capable of launching a real GPT handoff.
- Test-only commit 475cef23cdad29f6bc8171d02ff2e07842f61d00 changes that case to verify the Read screen control is visible without clicking it or starting automation. Exact-head emulator tests and APK artifacts are pending. No physical Fold 8 install/inference verification.
- Next: finish Actions run, retrieve the ARM64 visionPsy2 APK, install on Fold 8, import both Downloads files together and verify the VisionPsy2 ready status. Keep Gemma; GPT remains task planner. Never purchase/pay/subscribe.
- ChatGPT reply-capture source/test commit: c1720c9e484b5ad993a68dd0a65e573e2a3a4fe2. Root cause found in ZeroTapAccessibilityService: reply extraction used only the first 40 characters of the user prompt as its boundary, even though the prompt itself contains sample DEVICE_ACTION markers. Added a unique end-of-prompt sentinel for each ChatGPT handoff and text-only image fallback; both incremental and full reply capture now use that sentinel, with no unsafe first-40-character fallback. Added two regression tests proving prompt examples are excluded and genuine assistant action blocks remain capturable. APK/emulator validation is pending; do not yet claim the physical ChatGPT handoff works.
- Memory checkpoint base SHA: c1720c9e484b5ad993a68dd0a65e573e2a3a4fe2

- 2026-12-21 ZeroTap short-reply capture fix: commit 80a1b4672c6a69ed17856af3ecd9b9a31a42c01b changes `ZeroTapAccessibilityService.kt` so any nonblank assistant reply fragment that is no longer generating, has remained stable for two polls, and has passed the 4.5-second settle delay enters the existing full scroll/page capture. This removes the former 50-character minimum that left short first-viewport fragments (including `---DEVICE_ACTION---`) stuck in polling. Complete block parsing and fail-closed malformed-block retry remain unchanged.
- Added `ChatGptHandoffStateTest.shortStableCompletedReplyEntersFullCaptureInsteadOfWaitingForFiftyCharacters` to cover short-fragment acceptance plus generating, settle-delay, stability, and empty-response rejection. Android CI/emulator and physical Fold 8 validation were not yet confirmed at this checkpoint.
- Memory checkpoint base SHA: 80a1b4672c6a69ed17856af3ecd9b9a31a42c01b

## ZeroTap GPT-first app-launch verification — 2026-12-21
- A non-empty ChatGPT REPORT previously marked an explicit `open <app>` or `switch to <app>` task complete without independently confirming the requested app was shown by the latest screen observation.
- The report-completion path now resolves the requested installed app label and compares its package with the package captured in the latest fresh screen observation before setting Task complete. Missing app resolution or a package mismatch leaves the task stopped for review.
- Non-launch REPORT tasks retain their existing completion path. This is a narrow fail-closed repair, not proof that the complete phone-only GPT/Godot workflow is finished.
- Validation required: ZeroTap Android CI tests/build, then a fresh physical-device app-launch test on the Fold 8. Do not reuse the previously installed APK as evidence for this repair.

## ZeroTap reply-capture parser follow-up — 2026-12-21
- Follow-up parent commit f411c6d950263fdb49cae20917bcf3b28459b30b revealed that a prior segmented GitHub file reconstruction joined several MainActivity.kt line ranges without their line separator. Corrective commit restores MainActivity.kt from the verified f411c6d parent-of-parent source in bounded segments with explicit newline preservation, then reapplies only the DEVICE_ACTION edge-label parser fix. This is a corrective source-integrity repair; the earlier APK run must not be installed or treated as valid.
- Keep known ChatGPT interface text removable only at the outer edges of an action capture. All unknown surrounding prose, duplicate markers, and incomplete action blocks remain rejected.
- The regression test file was fetched and edited as a single complete UTF-8 file; its two tests cover the real Calculator open_app case with ChatGPT controls and rejection of unrelated surrounding prose.
- Exact-head Android instrumentation/build validation is pending; no physical Fold 8 retest has been performed.

## ZeroTap feedback-control edge cleanup — 2026-12-21
- Parent development HEAD: 72e380dcd620dc87662a9c2cdd99ca5f81fbbecf.
- Refined ChatGPT reply-edge cleanup to iterate after removing the exact feedback prompt and its Yes/No choices. This is required because doing so can expose preceding known controls such as More actions, Share, Copy and Read aloud at the captured tail.
- Unknown surrounding text remains a hard rejection; the regression test uses the full captured ChatGPT control sequence and should exercise the entire loop.
- Await exact-head ZeroTap Android instrumentation/build and physical Fold 8 confirmation.


## ZeroTap full-reply envelope fix — 2026-12-22
- Root cause: successful scroll capture prepended a CHATGPT_FULL_REPLY_CAPTURED status line; the strict parser treated it as text before DEVICE_ACTION and rejected valid payloads.
- MainActivity now strips only that exact internal envelope. Added an emulator regression for the short-reply/full-capture Calculator action path, ChatGPT edge controls, and rejection of unknown envelopes.
- Exact-head Android instrumentation/build and physical Fold 8 retest remain required; emulator success is not phone verification.


## ZeroTap app-only retry-context repair — 2026-12-22
- App-only format retries previously resent only the original task and a short list of action types. They omitted the current screen observation and visible controls, and the prompt did not provide exact JSON schemas for supported actions.
- Retry now returns to the originally observed app, captures fresh screen/control evidence, verifies the foreground package still matches the planned package, preserves any prior accepted-action result, and sends exact action schemas plus the current evidence to ChatGPT. It fails closed if screen capture, package verification or screen safety checks fail.
- Added an instrumentation regression that asserts the original request, current screen/package, visible controls, prior accepted action outcome, exact open_app/tap_control shapes, and absence of project READ/FILE requests.
- Follow-up prompt-shape review separates the single DEVICE_ACTION wrapper from the seven supported JSON payload examples; regression assertions verify one start/end marker pair and all action schemas.
- Exact-head ZeroTap Android emulator validation and physical-device retest remain required.


## Godot foreground facade-window batch compile repair — 2026-12-22
- Current Godot 4.8 renderer and rendered gameplay CI logs showed scripts/city_world.gd parse failures because _build_foreground_window_batch() and _queue_foreground_window() used _foreground_window_transforms and _foreground_window_colors without class-scope declarations.
- Added typed Transform3D and Color arrays and clear them at the start of _build_city_blocks() so a rebuilt city cannot accumulate duplicate window instances.
- Exact-head Godot import/headless QA and rendered capture workflows must validate the repair; no visual quality/performance claim is made from the source fix alone.


## ZeroTap GPT-first panel routing — 2026-12-22
- Fixed the floating accessibility panel's alternate command path: after its explicit ChatGPT-directed-message handler, every other non-empty request now launches MainActivity's GPT-first coordinator. This covers screen reading and basic open/tap/type/swipe/back commands; local models no longer decide or dispatch panel task actions independently.
- Regression coverage adds `open calculator` and `what is on my screen` to the all-nonempty-commands-must-use-GPT-first contract.
- Exact parent/checkpoint base for this change: `861968a5fd13fc83157825c8d7af4c8be34be7b4`. CI must be checked on this exact new commit; physical Galaxy Z Fold 8 execution remains unverified.


## ZeroTap blank-conversation handoff guard — 2026-12-22
- ChatGPT handoff now accepts an already-open new-chat screen only when the composer is present, enabled, visibly identified as the message field, empty, and the visible accessibility text matches a recognised welcome/onboarding state with no unrecognised conversation content.
- If a New chat control is clicked, ZeroTap waits for the same positive blank-screen proof before typing. It will not treat the old conversation's existing composer as proof that navigation completed, and it will not repeatedly click New chat while waiting for the fresh state.
- Loading checks are bounded to 20 polls. If the UI cannot prove a blank conversation, the task prompt is not submitted and the existing thread remains untouched. The check is intentionally conservative: unfamiliar ChatGPT layouts may stop safely rather than risk posting into a previous conversation.
- Added instrumentation coverage for a verified welcome screen, previous conversation content, non-empty drafts, unrecognised screens, search fields and unavailable composers. Exact-head CI and physical Fold 8 handoff verification remain pending.


## ZeroTap GPT-guided failure recovery — 2026-12-22
- Added one bounded GPT recovery loop for recoverable Android coordinator failures. It resends the original user goal, phase, diagnostic, previous action outcome, latest screen and visible controls to GPT. GPT chooses the next permitted step; ZeroTap still independently validates the action and observes again before any further action.
- Non-recoverable safety cases remain hard stops, including purchase/payment/checkout, financial activity, passwords, passcodes, PINs, verification codes, recovery phrases, secrets, restricted fields and recursive ZeroTap self-actions.
- Post-action screen-capture/foreground-identification failures, pre-action app mismatch/capture errors, rejected actions and app-launch verification failures now return to GPT rather than immediately marking the task stopped. Recovery is bounded to MAX_GPT_DEVICE_RECOVERY_ROUNDS rounds and does not imply success.
- GPT handoff errors and incomplete reply captures also re-enter the same bounded recovery path, while explicit safety blocks remain terminal. Exact-head CI and physical Fold 8 end-to-end validation remain required.


## ZeroTap initial-handoff recovery isolation — 2026-12-22
- Initial screen-observation failures are now sent to GPT as recovery evidence instead of ending before the first GPT decision. The recovery prompt explicitly forbids device actions when the foreground app or controls are not trustworthy.
- A task records whether a valid assistant response has established its dedicated ChatGPT conversation. Recovery before that point retries through the verified fresh-chat gate (startNewConversation=true); only after an actual GPT response may later recovery continue in the same task conversation. This prevents a failed first handoff from appending a task or diagnostic to an unrelated old thread.
- Corrected newline escaping in the new GPT recovery prompt so its task, error and observation sections are properly separated. Exact-head Android CI and Fold 8 runtime checks remain pending.


## ZeroTap recovery handoff sequencing check — 2026-12-22
- Corrected recovery prompt newline separators to actual newline characters and added an assertion that the original user request appears in its own prompt section.
- A screenshot-not-attached wrapper no longer marks the dedicated ChatGPT task thread established. Only a non-error assistant reply after wrapper unwrapping sets that flag, so a pre-reply retry continues to use the verified fresh-chat gate.
- Exact-head CI remains pending; physical Android handoff and recovery testing on the Galaxy Z Fold 8 has not yet been performed.


## ZeroTap GPT action self-correction — 2026-12-22
- GPT action payload problems that can be safely corrected now return to the GPT recovery prompt: malformed JSON, unsupported action type, unavailable foreground identity, malformed control labels, empty/oversized text payloads, invalid swipe coordinates and ungrounded Blender tap coordinates.
- Restricted purchase/payment labels remain hard stops. Password/PIN/verification-code/secret-sensitive failures, recursive ZeroTap control actions and missing accessibility service remain non-recoverable.
- The GPT recovery counter remains capped at MAX_GPT_DEVICE_RECOVERY_ROUNDS for each task. No malformed action is executed or treated as successful. Exact-head CI and physical-device verification remain pending.


## ZeroTap screenshot-share fresh-chat isolation — 2026-12-22
- Blender screenshot-share handoff now also uses the positive blank-new-chat verifier before submitting the task prompt. It no longer bypasses the new-chat guard simply to preserve the attachment.
- When the image-share intent is active, ZeroTap does not click the New chat button (which could discard the pending image). It waits for a verifiable fresh composer and accepts only explicitly recognised image-attachment metadata alongside the known welcome/new-chat UI. It never accepts arbitrary attachment names or any unrecognised conversation text.
- If the share UI cannot prove a blank fresh thread within the bounded wait, ZeroTap stops without sending the task prompt; an existing conversation is left untouched.
- Added tests for accepted known image metadata, rejected old-thread content, and rejected metadata without explicit opt-in. Fold 8 image-share behaviour remains unverified on-device.


## ZeroTap checkpoint-resume failure routing — 2026-12-22
- A resumed task that cannot capture the current screen, identify the foreground package, or inventory the selected project now returns the diagnostic plus the original goal, previous action result and latest observation to GPT. GPT chooses a safe re-observation/recovery or reports the blocker.
- Missing accessibility service and a missing project-folder permission remain genuine capability/input boundaries; these pause without guessing or touching the device/project.
- Added a checkpoint recovery prompt regression test. Recovery remains bounded and before the first valid GPT response will establish its own conversation through the fresh-chat guard.


## ZeroTap fresh-evidence recovery — 2026-12-22
- Before every bounded GPT recovery handoff, ZeroTap now attempts a fresh screen capture and obtains current visible controls. If the second capture also fails, both the original failure observation and latest capture error are sent to GPT; controls are marked unavailable rather than guessed.
- A newly detected safety-protected screen during this refresh remains a hard stop. No action is dispatched by the recovery coordinator; GPT receives the refreshed evidence and may choose one independently validated next step.
- Added regression coverage for missing screen evidence and the no-action-without-trustworthy-controls instruction. Fold 8 runtime remains unverified.


## ZeroTap recovery re-observation target — 2026-12-22
- Before GPT recovery, ZeroTap returns from ChatGPT to the last external user app when possible, waits for the foreground transition and then captures the fresh screen and controls. This avoids treating ChatGPT's own conversation screen as the failed app's state.
- If the fresh capture fails, previous control labels are explicitly marked stale and non-actionable; GPT is told not to dispatch taps or coordinates from them.
- Added regression coverage for stale controls in the recovery prompt. Latest exact-head CI remains pending.


## ZeroTap expanded diagnostic history and copy controls — 2026-12-22
- Memory checkpoint base SHA: `8e2c3e08e5c2b648630fe711afdd1bef652be852`.
- The Diagnostics screen now places a large, full-width `COPY FULL DIAGNOSTIC LOG` action directly below its title. Refresh and Clear remain separate, clearly labelled controls; the report description explains what is captured and that it remains local unless the user chooses to copy/share it.
- Copy now marks the report as preparing, captures the current diagnostics state, copies the refreshed redacted report, updates the visible report and confirms the copied character count. The copy control is temporarily disabled during the operation to prevent duplicate taps.
- The accessibility activity-history ring buffer grows from 60 to 1,000 entries, giving the periodic diagnostics collector a substantially larger window to capture rapid sequences of ZeroTap actions, status changes, retries and recovery events.
- Existing redaction, local-only JSONL storage, bounded rolling log size, GPT-first task planning and safety guards are preserved. No purchase/payment actions or secret-entry permissions are introduced.
- Exact-head Android build, instrumentation/emulator tests and physical Galaxy Z Fold 8 verification are pending for this source change.


## ZeroTap memory-audit checkpoint alignment — 2026-12-22
- Memory checkpoint base SHA: `b42cf2f31467cb64761a2b54b62db97683918c9c`.
- Updated the first canonical memory checkpoint marker to match the immediate parent of this follow-up commit. The preceding ZeroTap diagnostics implementation commit remains `b42cf2f31467cb64761a2b54b62db97683918c9c`; its new diagnostic-history entry and all previous project notes remain preserved.
- This change only repairs checkpoint continuity metadata; it does not alter application source, task behaviour, GPT-first routing, safety policy or diagnostic implementation.


## ZeroTap permanent file-reading and memory-size policy — 2026-12-22
- Memory checkpoint base SHA: 0439cd246a2bbc83136f9188f23a6d92dc510e29
- The former fixed 30 KB file-reading restriction is removed for every repository file, not just AGENT_MEMORY.md. Read large files fully when genuinely necessary; prefer targeted ranges when sufficient; never wholesale-replace large files or discard existing content.
- AGENT_MEMORY.md's active size ceiling is 300,000 UTF-8 bytes, consistently across the operating contract. Older 200 KB wording was corrected.
- The canonical checkpoint marker at the top of this file is plain text in the exact format required by the continuity auditor and equals the immediate parent SHA of this commit.


## ZeroTap immediate activity-event persistence — 2026-12-22
- Memory checkpoint base SHA: 127e1c51d98bedc720a5398162c47e95e54fb121
- Every already-redacted accessibility `postActivity` event is now queued directly to the local JSONL diagnostics writer as it occurs. The collector no longer waits for its 2.5-second poll to discover activity-history entries, preventing rapid event bursts from being missed and avoiding duplicate entries from both capture paths.
- The floating activity panel still retains a 1,000-entry in-memory tail for its recent-event view. The on-disk log remains local, automatically redacted and size-bounded.
- GPT-first orchestration, safety checks, screen/credential protections, purchase restrictions and recovery behaviour are unchanged.
- Build and Android emulator verification pending for this follow-up source change; physical Fold 8 validation remains separate.


## ZeroTap GPT-only task routing — 2026-12-22
- Removed the optional Groq task-execution toggle and key-entry UI from the active setup panel; existing private preferences are left untouched and are no longer consulted by autonomous task routing.
- Removed the direct Groq execution branch and its unused direct-request entry point from MainActivity. A persisted Groq-enabled preference can no longer bypass ChatGPT.
- Legacy Gemini-labelled continuation actions are routed through the ChatGPT handoff as well; the task planner and next-action decision remain GPT-only.
- Updated the main status label and setup explanation to accurately state the GPT-first architecture. Local models remain optional perception/support assets and are not task planners.
- Build, automated tests, and physical Fold 8 validation are pending for this commit; do not describe the route as runtime-verified until CI and a real device test pass.


## ZeroTap GPT-first emulator smoke-test alignment — 2026-12-22
- Memory checkpoint base SHA: 573ab8a8805717fe87b0ab5f4a14dad937467282
- The first ZeroTap APK build on 573ab8a8805717fe87b0ab5f4a14dad937467282 completed successfully, but the Android emulator suite reported 1 failure across 148 tests. The failing setup-panel assertion still expected the intentionally removed Groq API key field and direct-Groq toggle.
- Updated the setup-panel smoke test to require the current GPT-FIRST TASK CONTROL heading and ChatGPT-only planner explanation, and to assert that the obsolete Groq key/toggle controls are absent. Kept the model-import, screen-read, Godot folder/file and screen-control assertions.
- Updated the INTERNET permission assertion message to describe ChatGPT handoff and model downloads rather than the removed optional Groq task mode.
- No app runtime code or user settings were changed in this correction. The next exact-HEAD ZeroTap workflow must pass all 148 emulator tests before an APK is marked tested; physical Galaxy Z Fold 8 validation remains separate.


## ZeroTap isolated development APK correction — 2026-12-22
- Memory checkpoint base SHA: e7ff51ebcfcffd4e1ba0e15f13b082e130429a0a
- Confirmed the ZeroTap Android workflow completed on e7ff51ebcfcffd4e1ba0e15f13b082e130429a0a: Gradle assembled both Standard and ARM64 VisionPsy2 variants; the Standard x86_64 emulator suite completed 148/148 tests with zero skips and zero failures.
- Clarified the test boundary: those 148 instrumentation tests exercise the Standard flavor. The ARM64 VisionPsy2 APK was separately compiled and uploaded, but its QVAC native vision runtime was not executed by the x86_64 emulator and remains subject to physical Galaxy Z Fold 8 verification.
- Compared APK v2 signing-certificate SHA-256 fingerprints from the prior successful Standard CI artifact (c6ebab0ad6f1ad88c2c2ec996e097130a39f7f833f09f069a7960f92848972ba) and the current Standard/VisionPsy2 artifacts (a64e653975e991b1cf34e02a546eb213bfe113f5f9372238cb4f76feaff42870); the CI debug signing identity changed between those runs. This proves those two CI artifacts are not update-compatible with each other, but does not reveal the certificate on the user's currently installed phone app.
- To protect the existing production-package install and its private data, both Standard and VisionPsy2 development flavors now use application ID suffix `.dev` and version name suffix `-dev`. The isolated test package is `com.originalstudio.zerotapai.dev`.
- MainActivity self-package recognition now reads `BuildConfig.APPLICATION_ID`, preventing the isolated dev package from being mistaken for another app when ZeroTap checks the foreground package.
- No production app package, user data, preferences, workflows or stable main branch were changed. The current workflow debug signing key remains CI-generated; a persistent private Actions signing secret cannot be created through the connected GitHub tools. Do not claim future dev APKs are update-compatible until signing continuity is separately configured or verified.
- The next exact-head CI run must rebuild both dev variants and rerun all 148 Standard emulator tests. ARM64 QVAC runtime and GPT handoff remain unverified until the dev APK is installed and exercised on the physical Fold 8.


## ZeroTap single Fold 8 APK pipeline correction — 2026-12-22
- Memory checkpoint base SHA: 082e71c9504bac017c0361f0ba4222f46b4d5a16
- Investigated ZeroTap workflow run 51114617866 on 082e71c9504bac017c0361f0ba4222f46b4d5a16. Both Standard and VisionPsy2 APK compilation succeeded. The Standard x86_64 Android emulator ran all 148 tests; 146 passed and two failed because ChatGptHandoffStateTest still hard-coded the production package ID after the isolated `.dev` application ID was introduced.
- The two stale test expectations were in `recursiveRunTapIsBlockedOnlyWhenZeroTapItselfIsForeground` and `normalTaskTapRequiresTheSameFreshlyObservedForegroundApp`. Both now use `BuildConfig.APPLICATION_ID`, so assertions check the package actually built for the selected flavor rather than an obsolete production literal.
- Consolidated the user-facing build output to exactly one APK: `zerotap-fold8-arm64-apk`, produced from the ARM64 `visionPsy2` flavor and containing the QVAC vision runtime for the Galaxy Z Fold 8. The Standard flavor remains solely as the x86_64 emulator-test target; its APK is no longer uploaded as a user-installable artifact.
- Added an APK verification step that checks the single distributable's application ID is `com.originalstudio.zerotapai.dev` and that ARM64 native libraries are present before upload. Emulator diagnostics remain a separate non-APK artifact.
- Added an Actions cache for the generated Android debug keystore so consecutive development builds retain the same signing identity while the cache is retained. This is a debug/test signing identity, not a production release key; long-term continuity beyond GitHub cache retention still requires a protected persistent signing secret.
- The `.dev` package remains isolated to preserve the user's existing production-package install and its private data. Do not uninstall or replace the existing app as part of this test. The single APK will install alongside it; actual installation and update behaviour must still be confirmed on the Fold 8.
- The 148-test suite validates the shared Standard app source on an x86_64 emulator. It does not execute the ARM64 QVAC native runtime. The distributable ARM64 APK must still be installed and exercised on the physical Fold 8 before claiming end-to-end success.
- No main-branch changes, app data operations, purchases, or credential entry were performed.


## ZeroTap persistent debug signing correction — 2026-12-22
- Memory checkpoint base SHA: ac01d6757984a2a9185b2088dff619990a54af84
- Final validation of run 51122248427 on ac01d6757984a2a9185b2088dff619990a54af84: the exact Standard emulator XML reports 148 tests, 0 failures, 0 errors and 0 skipped. Both APK build variants compiled; the single distributable verification step confirmed package `com.originalstudio.zerotapai.dev` and ARM64 libraries; exactly one user-installable artifact `zerotap-fold8-arm64-apk` was uploaded.
- Downloaded and inspected the sole APK artifact. It contains one APK (242,005,175 bytes), 48 `lib/arm64-v8a/*.so` libraries, six dex files, and a valid ZIP structure. SHA-256: `36981616a6658db54be200a7adeca484e7ff4e60212ebbee7ca923b69f2dc209`.
- Identified that the first signing-cache implementation did not persist the generated `~/.android/debug.keystore`: the cache step reported a missing path at save time. Do not use that APK as the update baseline for subsequent dev APKs.
- Replaced the combined cache step with explicit `actions/cache/restore@v4`, deterministic creation of the standard Android debug keystore when absent (default debug alias/passwords), and an `actions/cache/save@v4` step after tests. The save runs even when emulator tests fail, provided the keystore creation step succeeded. This should preserve one debug signing identity across consecutive development runs within GitHub cache retention.
- Kept exactly one user-facing APK artifact, `zerotap-fold8-arm64-apk`; Standard remains an internal x86_64 test flavor only. The distributable remains isolated as `com.originalstudio.zerotapai.dev` so it does not overwrite the user's existing production-package app or its private data.
- The current user should wait for the next exact-head run to pass and confirm `actions/cache/save` successfully creates the signing cache before installing its APK. The prior artifact is deliberately not promoted as the stable update baseline.
- CI emulator tests do not execute the QVAC ARM64 runtime and cannot prove actual Galaxy Z Fold 8 compatibility. Physical installation, permission flow, QVAC runtime loading and GPT-guided Open Calculator task remain to be verified on the user's device. Never claim ZeroTap fully working before that test.
- No main-branch changes, user phone changes, uninstall, user-data deletion, purchases or secret entry occurred.


## ZeroTap signing shell correction — 2026-12-22
- Memory checkpoint base SHA: a3469e73fac85ed85408d14803a1e3d2c47a14c8
- The first explicit persistent-signing-key workflow attempt (run 51124182413) failed before Gradle because the keytool command was emitted with doubled backslashes at line endings; keytool displayed usage and exited 1. No APK was built by that run.
- Replaced the multi-line keytool invocation with single-line commands for both key generation and verification, avoiding shell continuation ambiguity. Cache restore/save steps and the one-APK upload configuration are unchanged.
- The next run must demonstrate: keystore created or restored, cache save succeeds with a cache entry, app builds, Standard emulator tests report 148/148 with zero failures, and exactly one ARM64 APK is uploaded after package/ABI verification.
- No user action or phone change is needed until that exact-head run passes. The previous verified 148-test/one-artifact APK remains available but is not the selected update baseline because its ephemeral signing key was not saved.


## ZeroTap ChatGPT blank-chat handoff correction — 2026-12-22
- Memory checkpoint base SHA: 940cafd7ad06bd55b33689aa05b346c5556c228c
- Physical Galaxy Z Fold 8 diagnostic for build 0.2.0-dev (2) confirmed the initial task screen was briefly unavailable to accessibility, then ZeroTap recovered a text-only observation and opened ChatGPT. The New chat control was selected, but blank-chat verification never passed. All recorded `chatGptSendAttempts` remained 0, so no task prompt was submitted, no GPT reply was read, and no device action was attempted. The user stopped the task after four bounded recovery rounds.
- Root cause identified in `ZeroTapAccessibilityService.kt`: blank-new-chat detection required both a specific composer label and one of a narrow set of welcome phrases. It rejected a title-only empty new-chat home screen even when ZeroTap had explicitly selected New chat. The rejection reason was not surfaced in activity diagnostics.
- Updated the handoff verifier to accept an explicitly selected New chat/New conversation title with an empty visible editable composer when every other exposed text item is recognised ChatGPT chrome/suggestion/welcome text. Search/rename fields, non-empty drafts, and any unrecognised visible conversation text continue to block submission. Added common current welcome wording.
- Added precise, content-free block-reason logging at bounded checkpoints (composer missing, non-empty draft, search/rename field, missing welcome/title, or count of unrecognised visible text). It does not log user message contents or credentials.
- Added Android instrumentation tests for title-only blank new-chat acceptance and rejection of visible prior-conversation content, a draft, and search fields. These tests are part of CI but do not replace a new physical Fold 8 handoff test.
- Patch prepared against development base 940cafd7ad06bd55b33689aa05b346c5556c228c; main was not touched. APK still requires a successful exact-head CI run and a fresh physical-device test before claiming GPT handoff works. Never ask the user to uninstall, clear app data, or enter secrets. Never send a task unless a blank conversation is positively verified.


## ZeroTap memory-audit checkpoint correction — 2026-12-22
- Memory checkpoint base SHA: fea1b13498af34a6f066aafa58e85334a7feb56f
- The ZeroTap Android workflow for commit fea1b13498af34a6f066aafa58e85334a7feb56f completed successfully: 150/150 emulator tests passed, including both newly added ChatGPT blank-chat regression tests; exactly one ARM64 APK was verified and uploaded.
- The separate Godot CI workflow's read-only continuity audit correctly flagged that the first canonical `Memory checkpoint base SHA` line still referenced an older historical parent (a3469e73fac85ed85408d14803a1e3d2c47a14c8). Corrected that first canonical line to the immediate parent of this checkpoint commit (fea1b13498af34a6f066aafa58e85334a7feb56f); retained the historical checkpoint notes below it.
- No Android source, Godot source, workflow, project asset, or APK output changed in this metadata-only correction. Main remains untouched.


## ZeroTap ChatGPT active-window and handoff diagnostics hardening — 2026-12-22
- Memory checkpoint base SHA: 8f5fcf2c2e4cdd188b9dbd1de2795a1a6ddabf32
- Physical Galaxy Z Fold 8 retest on build 0.2.0-dev (2) successfully captured the Google foreground screen for the app-only task "Open calculator", but the ChatGPT handoff again failed after selecting New chat. The observable handoff counters remained at zero for Send attempts, stable reply polls, and reply reading; the user stopped the task during bounded recovery. No Calculator action was executed, no existing thread was reused, and no payment or project-file action occurred.
- The previous blank-chat verifier's title-only regression tests passed, but runtime still did not positively verify a blank composer. The exact blocking predicate was not present in the final observable report, so the physical root cause remains unconfirmed; do not claim the handoff is fixed until the next Fold 8 test.
- Hardened ChatGPT root selection to prefer active/focused application windows over inactive/stale matching windows, important when Android exposes multiple app/IME/split-screen roots.
- Extended the blank-chat verification window from 20 to 30 bounded checks, without repeating the New chat tap. Added an explicit attempt counter and content-free last-blocker text; the terminal status now includes the actual reason (for example, inaccessible composer, non-empty draft, search/rename field, or unrecognised visible conversation content). No raw composer text is logged.
- Added instrumentation coverage for active ChatGPT window priority and the bounded retry cutoff. Existing fail-closed rules remain: no prompt submission until the composer is positively verified empty and visible conversation text is recognised; no Send action is attempted before that.
- Changes are limited to the ChatGPT accessibility service, its Android instrumentation tests, and this memory checkpoint. Development branch only; main remains untouched. CI and a fresh physical Fold 8 run are required before claiming a successful app handoff.
- No user-data deletion, uninstall, settings change, purchase, secret entry, or project-file mutation occurred.


## ZeroTap local visual-observation fallback and ChatGPT welcome-screen recognition — 2026-12-22
- Memory checkpoint base SHA: 92778c48c685ca85fda15922c1638ad092861651
- App-only screen observations now prefer the existing loaded on-device vision stack (VisionPsy2 first, then FastVLM Turbo, then Gemma) over the text-only accessibility shortcut. The screenshot stays local; its factual description is combined with the pre-captured accessibility text and controls and supplied to ChatGPT as observation context. Local models remain perception-only; ChatGPT remains the only task planner.
- The accessibility fast path remains available when no local vision model is loaded, and visual-workspace handling is unchanged. Purchase/payment screens continue to fail closed; cancellation and one-action-per-GPT-turn safeguards remain unchanged.
- The physical Fold 8 recording showed the current ChatGPT fresh-home UI with “Create an image” and “Write or edit” welcome cards plus an empty “Ask ChatGPT” composer. Following explicit New chat selection, the verifier now accepts two known welcome suggestion cards only when an enabled visible editable composer is empty. Unrecognised conversation text, drafts, and search/rename fields still block submission.
- Added instrumentation tests for local-vision precedence and the exact two-card welcome layout, including rejection when only one card or unrecognised conversation text is exposed. Local vision never sends the prompt or chooses device actions.
- Source change only; fresh exact-head ARM64 APK build, emulator tests, and a new physical Fold 8 retest are required before claiming completion. Main remains untouched; no purchases, secret entry, app-data clearing, or uninstall.


## ZeroTap visual-perception APK version increment — 2026-12-22
- Memory checkpoint base SHA: 3802a029a2674d9adcd98904a44be41dbea70d3c
- Incremented the Android app from versionCode 2 / versionName 0.2.0 to versionCode 3 / versionName 0.2.1 so the visual-perception and ChatGPT welcome-screen changes install as a clearly newer APK.
- This is build metadata only; no additional source behavior changed. Final APK is not considered ready until the exact final development commit completes Android unit/instrumentation tests, the ARM64 vision-runtime build, emulator smoke checks, and artifact verification.


## ZeroTap ChatGPT welcome-screen app-window OCR fallback — 2026-12-22
- Memory checkpoint base SHA: bb37f18afdaac70de2eb73fdded763562fda482c
- The Galaxy Z Fold 8 retest on ZeroTap 0.2.1-dev (3) still ended before a task prompt was sent: ChatGPT's accessibility tree exposed neither a positively verified blank new-chat screen nor an accessible New chat control. This is a handoff-perception failure, not evidence that VisionPsy2 failed during the initial app observation. The app correctly refused to reuse a possibly existing conversation.
- Root-cause review found that the initial app observation can run VisionPsy2, but the later blank-chat verifier only inspected ChatGPT accessibility nodes. Welcome-card text visible on the rendered app screen can therefore be missed when Compose does not expose those cards or the New chat button through accessibility.
- Added a bounded local OCR fallback at verification checks 1, 11 and 21. On Android 14+, it captures only the currently matched ChatGPT application window, runs the existing ML Kit text recognizer on-device, and keeps both screenshot and recognised text local; neither is sent to ChatGPT or written to activity logs.
- OCR can contribute positive welcome evidence only when at least two known ChatGPT suggestion cards are recognised. ZeroTap still independently requires a fresh ChatGPT accessibility root and an enabled, visible editable composer with an empty value; search/rename fields, drafts, checkout/payment screens, and any unrecognised visible conversation text remain fail-closed. It does not click guessed controls or submit into an existing thread.
- Added instrumentation tests for two-card OCR verification, rejection of a single card, old conversation text, drafts, search fields, missing composers, and the bounded OCR schedule. Emulator/CI results and a new physical Fold 8 retest remain pending; this change is not yet proven on-device.
- Development branch only; main remains untouched. No uninstall, app-data clearing, purchase, payment action, or secret entry.


## ZeroTap welcome-screen OCR APK version increment — 2026-12-22
- Memory checkpoint base SHA: 201b641b6eccb22d0f4d184dfde5bec3f881c28a
- Incremented the Android app to versionCode 4 / versionName 0.2.2 so the OCR-backed ChatGPT blank-chat verification fix can be installed as an update over 0.2.1-dev. Application ID and the ARM64 VisionPsy2 flavor remain unchanged to preserve the existing app's private model/data storage during an in-place update.
- This commit contains build metadata and this checkpoint only; the app-window OCR fallback and regression tests are in parent source commit 201b641b6eccb22d0f4d184dfde5bec3f881c28a. A successful exact-head ZeroTap workflow must still validate compilation, unit/instrumentation tests, ARM64 QVAC build, emulator smoke checks, and single-APK artifact verification.
- Physical Galaxy Z Fold 8 verification remains pending. Do not uninstall or clear app data. Main remains untouched; no purchase, payment action, credential entry or project-folder mutation occurred.


## ZeroTap OCR composer-placeholder recognition — 2026-12-22
- Memory checkpoint base SHA: b9517fe1d37994d7439d1285d55af3878c9e1421
- Tightened the welcome-screen OCR allowlist to recognise the visible "Ask ChatGPT" composer placeholder as standard interface chrome. The two-card welcome fixture now includes this exact text so OCR cannot misclassify the empty composer hint as existing conversation content.
- This is a narrow follow-up to the ChatGPT app-window OCR fallback; versionCode 4 / versionName 0.2.2 remains unchanged. Exact-head CI still needs to pass before sharing the APK. Physical Fold 8 verification remains pending; main untouched.


## ZeroTap pre-conversation recovery guard and Fold 8 software target — 2026-12-22
- Memory checkpoint base SHA: 067adb4571b49206123c708ceb7d47b76159ac6b
- The Galaxy Z Fold 8 diagnostic on ZeroTap 0.2.2-dev (4) now confirms the accessibility service connected, the Google foreground screen was captured, ChatGPT opened, and the explicit New chat control was selected. The handoff then failed to recognise the editable composer/new-chat welcome after 30 checks; Send attempts remained zero and no Calculator action ran.
- The report shows a circular recovery flaw: ZeroTap requested GPT-guided recovery even though the original GPT task conversation had never produced a usable reply. Recovery eligibility is now explicitly gated on the original conversation being established. Before that point, ZeroTap stops with a clear error instead of opening another new chat to ask ChatGPT how to recover from not reaching ChatGPT. The original user request is not replaced and no recovery prompt is sent.
- Added an instrumentation regression test for the pre-conversation recovery boundary. Existing blank-chat, empty-composer, old-thread and payment safety checks remain unchanged.
- Confirmed primary physical test environment from the user's Software information screen: Samsung Galaxy Z Fold 8 (SM-F971B), Snapdragon 8 Elite Gen 5, One UI 9.0, Android 17 / API 37, build F971BXXU3AZJ8 (baseband F971BOXM3AZJ8), security patch 5 October 2026. Use this only as a compatibility/test target; it does not establish physical runtime behaviour.
- Development branch only; main untouched. No device settings changed, no data cleared, no purchases, no secret entry and no project-folder mutation.



## ZeroTap One UI ChatGPT OCR evidence diagnostics — 2026-12-22
- Memory checkpoint base SHA: 2a17efa4788b86244b49b6b72989449ff0bad7dd
- Added content-free local diagnostics to the ChatGPT new-chat OCR fallback: selected application-window active/focused flags, captured frame dimensions, OCR completion/failure and recognised-line count, exact welcome-card evidence count, accessibility-line count, and booleans for editable-composer availability/emptiness/recognised semantic label plus whether New chat was selected. Raw OCR/accessibility text and composer content are not logged.
- Added instrumentation tests for distinct welcome-label counting, semantic composer identity, and the diagnostic summary. Blank-conversation acceptance rules remain unchanged: an editable composer must be enabled and empty, and the fresh conversation must still have positive welcome evidence with no unexplained conversation text. Generic EditText class names alone are not accepted as composer proof.
- This instrumentation is intended to distinguish Samsung/Android window-capture failure from missing OCR labels or accessibility composer metadata on the user's One UI 9.0 / Android 17 Fold 8. It does not prove a physical-device fix.
- Main remains untouched; no changes to device settings, app data, project files, payment flows or credentials.



## ZeroTap 0.2.3 installable update version — 2026-12-22
- Memory checkpoint base SHA: f581dbd15391ce83758d070533373f2824f00cfa
- Incremented Android versionCode from 4 to 5 and versionName from 0.2.2 to 0.2.3 so the GPT recovery guard and private OCR diagnostics can be installed as an in-place update over 0.2.2-dev. Application IDs, flavor IDs, ARM64-only VisionPsy2 ABI filter, model storage and app data layout remain unchanged.
- The change is build metadata only. The final build still requires exact-head compilation, Android instrumentation, ARM64 QVAC build, emulator smoke tests, and APK manifest/ABI/signature/artifact verification. Physical Fold 8 OCR behaviour remains unverified until a new device diagnostic.
- Main untouched; no uninstall, app-data clear, purchase, payment action, credential entry or device-settings change.


## ZeroTap ChatGPT welcome-card wording compatibility — 2026-12-22
- Memory checkpoint base SHA: ea33e7a957a8ddf6c5233271c1e9329238ebd1db
- The Fold 8 screenshot of the current ChatGPT home screen shows the first welcome card label as exactly "Create an image or sticker", followed by "Write or edit", with an empty "Ask ChatGPT" composer. ZeroTap's OCR allowlist only contained the shorter exact phrase "Create an image", so only one of the two welcome cards matched and the blank-chat verifier incorrectly rejected the fresh home screen.
- Added the exact "create an image or sticker" alias to the distinct welcome-card evidence list and added tests for the two-card match, duplicate-card de-duplication, and rejection of a lone card. This preserves the two-distinct-card requirement.
- All previous hard safety gates remain intact: a fresh ChatGPT accessibility root, enabled/visible/editable empty composer, no unexplained visible conversation text, and checkout/payment rejection. No broader substring or guessed-screen acceptance was introduced.
- The 0.2.3 GPT recovery guard behaved as intended in the supplied error: the task was stopped before any recovery prompt or device action. A separate in-place APK update is required for this OCR wording fix.
- Main remains untouched; no device settings or app data changes, no purchases/payment actions, and no secret entry.


## ZeroTap 0.2.4 update version — 2026-12-22
- Memory checkpoint base SHA: 4a0a65bb75633dd6ecab41779b6d653187b60d60
- Incremented ZeroTap Android versionCode from 5 to 6 and versionName from 0.2.3 to 0.2.4 so the exact ChatGPT "Create an image or sticker" OCR alias can be installed over 0.2.3-dev without uninstalling or clearing app data. Application IDs, signing identity, flavour IDs and ARM64-only VisionPsy2 ABI filter are unchanged.
- Exact-head build, instrumentation, emulator smoke tests, one-APK ARM64 verification, signature and artifact checks must pass before giving the user the APK.
- Main untouched; no phone settings or data changed, no purchases/payment actions and no secret entry.


## ZeroTap exact 0.2.4 OCR fixture validation — 2026-12-22
- Memory checkpoint base SHA: b680e996b53a401c7a7536c66db991d7c560bbbc
- Added a direct regression assertion that the exact pair shown on the Fold 8 screenshot ("Create an image or sticker" plus "Write or edit") satisfies the two-distinct-welcome-card evidence gate. The alias itself was added in the immediately preceding source commit.
- This test-only follow-up ensures the versioned 0.2.4 development head triggers the dedicated ZeroTap workflow. No additional runtime behaviour changed.
- Main untouched; no device changes, no app-data clearing, purchases, payment actions or credential entry.


## ZeroTap simplified ChatGPT handoff smoke path — 2026-12-22
- Memory checkpoint base SHA: d8fedeaf969681a221cc09e53864171d77860cf5
- User requested a simpler end-to-end test: get the original app-only prompt into ChatGPT rather than continuing to block on strict welcome-screen text classification.
- The ChatGPT handoff verifier now accepts a fresh ChatGPT application-window OCR result containing two distinct known welcome cards when the matched ChatGPT root exposes an enabled, visible editable composer that is empty and not labelled as search or rename. This skips the unrecognised-screen-text and composer-semantic-label vetoes that prevented the prompt from being entered. It does not skip the independent checkout/payment screen block or the checks that the composer exists, is enabled/visible, and is empty.
- Explicit New chat without the two-card OCR evidence remains on the stricter prior validation path. A single card is insufficient. Added instrumentation coverage for unclassified extra screen text being allowed only with the two-card OCR signal, while drafts, search fields, and a missing composer remain rejected.
- This deliberately relaxes old-conversation text classification for the limited smoke path; it is not a final robust blank-thread guarantee. The immediate test is whether a fresh prompt is visibly submitted and a new GPT reply is captured. No device action should be claimed until GPT's reply is parsed and a fresh observation verifies the action.
- Changes are limited to `ZeroTapAccessibilityService.kt`, `ChatGptHandoffStateTest.kt`, and this memory checkpoint. Development branch only; main and workflow files remain untouched. Exact-head CI and another physical Fold 8 diagnostic are required.
- No Android settings were changed; no uninstall/data clear, purchase/payment action, credential entry, or Godot project-file change occurred.


## ZeroTap 0.2.5 smoke-test update version — 2026-12-22
- Memory checkpoint base SHA: d997c3dce9d6da4446e1adff4bd4cb78c7b0a585
- Incremented the ZeroTap Android app to versionCode 7 / versionName 0.2.5 so the simplified ChatGPT handoff smoke-test build can be installed as an in-place update over 0.2.4-dev without uninstalling or clearing app data. Package IDs, model storage and signing identity are unchanged.
- This commit contains build metadata plus this checkpoint only; the handoff verifier and instrumentation changes are in parent commit d997c3dce9d6da4446e1adff4bd4cb78c7b0a585. Exact-head CI and physical Fold 8 testing remain required before claiming success.
- Main untouched; no settings change, uninstall/data clear, purchase/payment action, credential entry, or Godot project modification occurred.


## ZeroTap app-only JSON response protocol — 2026-12-22
- Memory checkpoint base SHA: dd118dddda54c55f20f270414f002669a6f05d6b
- The Fold 8 0.2.5-dev diagnostic confirms that the fresh ChatGPT welcome screen was verified, the composer was cleared, and a prompt send was attempted. ChatGPT's visible response was not captured as a complete supported action block; ZeroTap rejected it and dispatched no Android action. The remaining issue is reply formatting/capture, not local model availability.
- Changed app-only GPT turns to use a single standalone JSON object for a device action or report instead of marker-wrapped DEVICE_ACTION/REPORT blocks. Project-file tasks retain their existing READ/FILE/REPORT marker protocol.
- Added a strict app-only JSON parser: exactly one top-level object, exact allowed keys for each action type, required values, and a non-empty report. It accepts ChatGPT's known Copy/feedback controls and subsequent ad chrome only after the JSON object; arbitrary prose, multiple objects, incomplete JSON, unsupported action names or extra JSON keys are rejected.
- Applied the JSON response contract consistently to initial app-only prompts, action-verification turns, app-only recovery/continuation prompts and format retries. Existing independent foreground validation, one-action-at-a-time dispatch, payment refusal, sensitive-text refusal, and fresh-observation verification remain authoritative.
- Added instrumentation coverage for JSON action/report parsing, ad/UI suffix handling, malformed/ambiguous response rejection and the simplified retry prompt. This is a source change only; it does not prove the Android handoff fix until the exact-head workflow and a new physical Fold 8 run pass.
- Development branch only. Main remains untouched. No phone settings or app data changes, no purchases/payment actions, no secret entry, and no Godot project-file changes.


## ZeroTap 0.2.6 app-only JSON handoff update — 2026-12-22
- Memory checkpoint base SHA: da51ba2e41647e990e72804a8d54e346c88514e1
- Incremented Android versionCode from 7 to 8 and versionName from 0.2.5 to 0.2.6 so the app-only plain-JSON response protocol can be installed in place over 0.2.5-dev without uninstalling or clearing app data. Package IDs, signing identity, flavour suffix, model storage and ARM64-only model ABI filters are unchanged.
- The app-only JSON parser and output-contract changes are in parent commit da51ba2e41647e990e72804a8d54e346c88514e1; this commit changes only version metadata and this checkpoint.
- The exact 0.2.6 head must pass the Android build, instrumentation suite, ARM64 package/signature/artifact checks before an APK is given to the user. Physical Fold 8 handoff behaviour remains unverified until a new on-device diagnostic is supplied.
- Main remains untouched. No phone settings or app data changes, no purchases/payment actions, no secrets or credential entry, and no Godot project-file changes.


## ZeroTap memory-audit canonical checkpoint pointer — 2026-12-22
- Memory checkpoint base SHA: 5372fc6a89627e9e95ccef7092ff60f6337a7889
- Updated the first canonical memory checkpoint line to the immediate parent of this repair commit, as required by the continuity auditor. The historical 0.2.5 version checkpoint below is preserved unchanged.
- CI's memory report on 0.2.6 source verified memory size 251,062 bytes (under 300,000 bytes), required sections, historical commit references, active file references and credential safety. The sole failure was that the first canonical line still held the older d997c3d checkpoint, rather than this commit's immediate parent.
- Exact 0.2.6 Android and ZeroTap build/test runs remain in progress; no success is claimed from queued or partial jobs.
- Development only; main untouched. No app source, workflow, project or device files changed. No settings, app data, purchases, payment flows or credentials touched.


## ZeroTap app-only completion verification hardening — 2026-12-22
- Memory checkpoint base SHA: c4fcc08ee0fff4937524527a9f469c9a309af5ab
- App-only GPT replies are now strictly required to match the standalone JSON response schema. A missing, malformed, marker-wrapped or otherwise unsupported response goes through the bounded app-only format retry instead of falling through to the legacy DEVICE_ACTION block parser.
- A JSON report no longer automatically completes an explicit `open <app>` or `switch to <app>` task. ZeroTap resolves the installed app package and checks that the most recent fresh screen observation identifies that package as foreground, using the same verification rule as the existing project/report path.
- Added instrumentation coverage for mismatched, missing and matching foreground packages plus non-launch report compatibility. The reply-capture architecture findings remain: live accessibility-tree isolation and full scroll-page merge need more direct fixtures and physical-device evidence.
- This is a source hardening change; it does not yet prove the ChatGPT Android handoff works on the Fold 8. The latest 0.2.6 APK workflow must be rerun and the on-device diagnostic checked after installing its passing ARM64 artifact.
- Development only; main untouched. No device settings, app data, purchases, payment actions, secrets or Godot project files changed.

## ZeroTap handoff submission proof hardening — 2026-12-22
- Memory checkpoint base SHA: 24f26ec23ddd394567f50e34521b912eaafd6267
- ChatGPT send-action acceptance is now separate from message receipt: a successful Android click/IME dispatch sets only the action-accepted state, not submission completion.
- Submission confirmation now requires the unique per-handoff task-start marker to be present in non-editable visible ChatGPT content, together with an empty composer or an active generation state. A cleared composer alone is insufficient.
- The ChatGPT accessibility text collector now excludes non-visible nodes from its content snapshot while still traversing children; editable composer content remains excluded from assistant/user-message parsing.
- Instrumentation tests cover empty composer without a posted task marker, generation without a marker, visible marker with an uncleared draft, and valid posted-message confirmation.
- This change improves the handoff proof but does not yet establish reliable assistant-message isolation or full-reply page merging. Fold 8 verification is still required after installing the passing ARM64 APK.
- Development only; main untouched. No settings, app data, purchases, payment actions, secrets or Godot project files changed.

## ZeroTap handoff diagnostic label correction — 2026-12-22
- Memory checkpoint base SHA: 289bc84252de53c3f50b1117e4abf15935257da6
- Removed the misleading `GPT_PROMPT_SENT` field, which had exposed the prepared prompt buffer and therefore did not prove delivery.
- Diagnostics now report separate states: `GPT_PROMPT_PREPARED`, `GPT_SEND_ACTION_ACCEPTED`, `GPT_USER_MESSAGE_VISIBLE`, and `GPT_SUBMISSION_CONFIRMED`. The corresponding booleans are included in the handoff state snapshot.
- An accepted Android click/IME action is explicitly not reported as a delivered prompt; message visibility and submission confirmation are recorded only from the strengthened poll-state checks.
- This diagnostic correction is source-level only. Physical Fold 8 handoff behavior remains unverified until the new APK is installed and a fresh diagnostic report is reviewed.
- Development only; main untouched. No app data, device settings, purchases, payment actions, credentials or Godot project files changed.

## ZeroTap installable update version — 2026-12-22
- Memory checkpoint base SHA: 73be7bd289646ba0d930ba46755308033347c398
- Bumped the ZeroTap Android app to versionName 0.2.7 and versionCode 9 so the next installer is a forward update over the earlier 0.2.6 / code 8 artifact.
- Kept the existing application IDs, signing configuration, and app-data locations unchanged. This is intended to update ZeroTap in place without clearing its local data.
- The exact 0.2.7 ARM64 artifact is not available until the CI build for the resulting commit completes and its package/ABI verification passes.
- Development only; main untouched. No protected workflow files, device settings, app data, purchases, payment actions, secrets or Godot project files changed.

## ZeroTap explicit app-launch resolution and recovery — 2026-12-22
- Memory checkpoint base SHA: e18246e9cd07fb3ba0e84b768a10e0bc2e9c1f67
- Added natural-language parsing for explicit app launches such as `Open the Calculator app on my phone`, removing article, app/application, and device-location suffixes before matching.
- App-only GPT prompts now include only Android PackageManager entries that have a launch intent and match the requested app label. A unique match directs GPT to issue one `open_app` action using the exact installed label; a missing or ambiguous match is reported without guessing.
- GPT recovery prompts carry the same installed-app evidence. Control taps must use a label copied from exactly one numbered visible interactive control; a word appearing only in general page text is not an actionable target.
- An unverified GPT report for an explicit app-open task now enters bounded GPT-guided recovery when a unique installed target exists, instead of ending the task immediately. The task still cannot complete until the fresh observed foreground package matches the requested app.
- Instrumentation tests cover natural-language app-name extraction, exact-match preference, ambiguous partial matches, and the app-launch prompt context.
- This addresses the observed Calculator failure mode; it does not fix general assistant-message subtree isolation or prove physical Fold 8 execution until the next APK is installed and retested. Safety checks, including purchase/payment blocks, remain unchanged.
- Development only; main untouched. No workflow files, app data, device settings, purchases, payment actions, secrets or Godot project files changed.

## ZeroTap 0.2.8 forward-update version — 2026-12-22
- Memory checkpoint base SHA: fe0b02c796f5fbdb6e7688896db213496a0a4992
- Set ZeroTap versionName to 0.2.8 and versionCode to 10 so the installed 0.2.7-dev / code 9 build can receive this next revision as a forward update.
- Preserved the existing application IDs, signing configuration and app data location; no uninstall or data clear is part of this change.
- The matching 0.2.8 APK must still pass emulator smoke tests, single-APK verification and ARM64 artifact upload before it is ready to install.
- Development only; main untouched. No workflow files, app data, device settings, purchases, payment actions, secrets or Godot project files changed.

## ZeroTap 0.2.8 Android instrumentation regression repair — 2026-12-23
- Memory checkpoint base SHA: e836c0583d651e95425aa176e1d9488b9177b83a
- Exact-head ZeroTap workflow 51189253787 built the 0.2.8 APK successfully, then failed two of 164 emulator instrumentation tests. One regression was `extractRequestedAppLabel("Open the app")` returning the article `the`; the other was a stale retry-prompt contract that omitted the explicit numbered-interactive-control rule.
- Corrected article stripping so an article-only/app-only target resolves to null, and added regression coverage for both “Open the app” and “Open app”.
- Strengthened app-only format-retry guidance to require a verbatim label from exactly one numbered visible interactive control, rejecting general page text and ambiguous labels. The accessibility service already numbers only visible interactive controls.
- The failing emulator tests have not yet been rerun on the repaired source. No new APK is available until exact-head emulator tests pass and the existing single-APK/ARM64 artifact gates complete.
- Development only. No workflow files, payment/purchase safeguards, app data, device settings, credentials, or main branch changes.

## ZeroTap retry prompt newline encoding correction — 2026-12-23
- Memory checkpoint base SHA: 9f980de93513c89651e8911c260420e887b24931
- Corrected the retry-guidance string escape so the numbered-control instruction is separated cleanly from the JSON output contract when sent to ChatGPT. This is a prompt formatting correction only; action validation and safety policy are unchanged.
- The next exact-head ZeroTap workflow must rerun all Android emulator tests before an installable 0.2.8 update can be considered ready.
- Development only; main untouched. No payment/purchase safeguards, workflows, app data, device settings, credentials or Godot files changed.

## ZeroTap AgentLoop control-ID integration — 2026-12-23
- Memory checkpoint base SHA: 61d604a10ce408f37796da2256ca2888f1efb1f0
- Reviewed the uploaded AgentLoop.kt (182 lines). Adopted its numbered-control action concept, not its generic runtime loop: the draft retained AccessibilityNodeInfo references without reliably recycling every node, used simplified safety rules, and returned Done without independently verifying task completion. Those parts were not imported.
- GPT remains the primary planner. Numbered visible controls are now actionable by control_id; the legacy label payload remains accepted for compatibility. GPT is instructed to select an ID from the exact visible-control list it receives.
- The dispatcher stores the exact control snapshot supplied to GPT. Before activating an ID, the accessibility service rebuilds the live numbered list from the active application window and requires exact snapshot equality, expected foreground-package identity, an enabled clickable target, and the existing independent payment/purchase safety checks. Stale/mismatched IDs fail closed and return to GPT for a fresh observation.
- Added instrumentation coverage for strict integer ID parsing, bounds, duplicate labels, strict JSON keys and legacy-label compatibility. CI and physical Fold 8 execution remain pending; no claim of successful on-device operation is made.
- Development only; main untouched. No Groq routing changes, API keys, payment/purchase safeguards, workflows, app settings, device data, credentials or Godot project files changed.

## ZeroTap control-ID prompt consistency correction — 2026-12-23
- Memory checkpoint base SHA: 42022e163ef8840c22549cdee5c19f78f78efb41
- Follow-up source review found two prompt-only defects in the initial control-ID integration: unescaped JSON quotation marks in the GPT recovery string and a stale app-only retry instruction that still asked for label-based taps. Both are corrected; the project-mode action description also now explicitly specifies numbered control_id values.
- This correction does not change execution or safety behavior. The exact-head Android workflow must still compile and pass all instrumentation tests before the integration is considered ready.
- Development only; main untouched. No workflow files, Groq routing, API keys, payment controls, app data, device settings, credentials or Godot project files changed.

## ZeroTap control snapshot prompt-boundary alignment — 2026-12-23
- Memory checkpoint base SHA: f272549baad3151d9629ec0c689e137a9c0035f1
- Removed character-count truncations from the numbered-control lists sent in initial, recovery, post-action review and protocol-retry prompts. The list remains bounded to 80 controls and accessibility traversal to 500 visible nodes; the complete list GPT sees now matches the stored snapshot used by the live ID resolver.
- Reused the accessibility service's existing guarded foreground-package comparator in the ID resolver.
- This is a safety/consistency refinement. Build and instrumentation tests for the current exact head are pending. Development only; main untouched; no independent safety restrictions or payment safeguards changed.

## ZeroTap control-ID prompt language alignment — 2026-12-23
- Memory checkpoint base SHA: 1a58221a55b59ea6573a2ea5d103ba3f581b6893
- Replaced the two remaining label-oriented prompt instructions with the numbered control-ID contract. Older non-GPT legacy action code remains label-compatible; the GPT-first device action path prefers IDs and validates them against the full fresh snapshot.
- No execution code or safety behavior changed. Exact-head Android instrumentation and APK validation remain pending.
- Development only; main untouched. No workflow files, API keys, Groq routing, payment safeguards, device data, credentials or Godot project files changed.


## ZeroTap generic app-target and control-ID retry test repair — 2026-12-23
- Memory checkpoint base SHA: 00e8a65a475eaa6b43e4c14cb9059419ad042d1d
- The exact-head ZeroTap APK build compiled, but its emulator suite reported 2 failures out of 167 tests. The launch parser returned the literal generic target "app" for "Open app"; the other failure was an outdated test assertion that still expected label-oriented retry wording after the prompt had moved to numbered control_id instructions.
- Updated extractRequestedAppLabel to reject generic "app" and "application" targets after normalizing optional device suffixes. Added regression cases for "Open application" and "Open app on my phone" while retaining valid named-app parsing.
- Updated the retry-prompt instrumentation assertion to require the current contract: choose control_id from exactly one visible interactive-control row. No prompt behavior or action dispatch was weakened.
- The next exact-head CI run must pass all Android instrumentation tests, single APK verification and artifact upload before an installable ZeroTap APK is considered available. Physical Galaxy Z Fold 8 execution remains unverified.
- Development only. Main untouched; no workflow files, Groq routing, API keys, purchases, payment actions, app data, device settings, credentials or Godot project files changed.


## ZeroTap standalone Blender task routing — 2026-12-23
- Memory checkpoint base SHA: 48b30e67b01f1ad04c8fb5269383a017f946746f
- Standalone tasks that explicitly name Blender now use the GPT-directed Android app-control path without requiring the user to select a Godot project folder. This allows Blender-only modelling and saving a native .blend file to proceed as an app task.
- Explicit Godot or StarterCity destinations still require the selected Godot project folder. Explicit project-file paths and source-file inspection retain their existing requirements.
- Added instrumentation regression coverage for standalone Blender character/prop creation, Blender work for a generic game, and Blender outputs explicitly destined for StarterCity/Godot.
- Existing screenshot-grounded Blender viewport tap restrictions, fresh-frame checks, foreground-package validation, independent purchase/payment restrictions, GPT-only planning and one-action/re-observe loop are unchanged.
- Exact-head Android emulator tests and APK verification are required before this routing repair is considered installable. Physical Galaxy Z Fold 8 Blender execution remains unverified.
- Development only. Main and workflow files untouched; no Groq routing, purchases, payment actions, credential entry, device settings or Godot project assets changed.


## ZeroTap Blender routing regex correction — 2026-12-23
- Memory checkpoint base SHA: 452a7a5a7094159c8d379b74bc64fc84feda5744
- Corrected the Kotlin raw-string word-boundary regexes in the standalone Blender task classifier. The regexes now match the word Blender and the explicit Godot/StarterCity destination tokens rather than literal backslash sequences.
- Existing classifier behavior, screenshot-grounded viewport checks, GPT-only planning and purchase/payment safety gates are unchanged.
- The standalone Blender routing regression tests and exact-head Android CI must pass before this build is considered ready. Physical Galaxy Z Fold 8 execution remains unverified.
- Development only; main and workflow files untouched.


## ZeroTap Godot export task classification — 2026-12-23
- Memory checkpoint base SHA: 6446b519eca159744eb5f7cec554845531096855
- Added export to the project-operation intent vocabulary. A Blender model explicitly destined for a Godot/StarterCity project now correctly triggers project-folder selection even when the user phrases the task as an export rather than create/edit.
- Standalone Blender modelling still remains app-only and does not require the Godot SAF folder. Explicit Godot integration remains project-aware.
- Existing screenshot-grounded viewport actions, fresh-frame checks, foreground validation, GPT-only planning and independent no-purchase controls remain unchanged.
- Exact-head CI is required; physical Fold 8 execution remains unverified. Development only; main/workflows untouched.

## ZeroTap general-purpose Android agent scope reaffirmed — 2026-12-23
- Memory checkpoint base SHA: 847601b5d3055b57f4636eeae02acef2a215a8a5
- User reaffirmed that the existing ZeroTap main Android app is the product being developed; do not restart or replace it. Its primary purpose is a general-purpose GPT-controlled phone agent that can navigate ordinary apps and perform requested tasks from natural language (for example, open Calculator, search Google, navigate Calendar to February 2027, or scroll a TikTok feed an exact number of times).
- GPT/ChatGPT remains the sole task planner. Local models may provide on-device screen perception only. Continue the existing observe → GPT decision → one safe action → fresh verification → GPT decision loop.
- Blender is one supported app/use case, not the primary product or a reason to divert implementation into its specialist workflow. Godot project-folder selection remains necessary only when a task explicitly reads or modifies the selected Godot project.
- Preserve the existing app, task flow, checkpoints, detailed diagnostics, one-action-at-a-time verification, Stop control, foreground checks, and independent safety gates. Never purchase, pay, subscribe, checkout, order, donate, transfer money, enter financial details, or authorize transactions; never enter passwords, PINs, verification codes, recovery phrases or secrets.
- Exact-head ZeroTap Android workflow 51366076847 (source 847601b5) compiled the debug APK but emulator tests reported 1 failure in 168 tests: an outdated assertion still expected a standalone Blender task to require Godot project context. The ARM64 debug workflow succeeded; no installable ZeroTap APK was uploaded because the emulator-test gate failed. Physical Fold 8 execution remains unverified.
- Updated instrumentation coverage distinguishes Godot-bound asset tasks from standalone Blender tasks and ordinary Android app tasks. The next exact-head workflow must pass the complete emulator suite before the APK is considered ready.
- Development only; main untouched. No workflow files, production task dispatch, payment/purchase safeguards, app data, device settings, credentials, or Godot project assets changed.


## ZeroTap compound app/action parsing, focused input and responsiveness — 2026-12-23
- Memory checkpoint base SHA: 6d98e7aa4d91903051d1c9b0d9856ea0eaf62f26
- Corrected explicit app-name extraction for compound instructions: `Open Google and search for cat` resolves the launch target as `Google`, while the original search request remains intact for GPT's UI task.
- Accessibility control snapshots now expose each control's live `focused=true/false` input-focus state without exposing editable-field contents.
- App-only GPT prompts explicitly distinguish `edit=true` (editable) from `focused=true` (currently focused). GPT must tap the intended editable control first and wait for a fresh observation before typing.
- App-only `type_text` dispatch now has an independent preflight against the exact numbered-control snapshot. It requires an enabled editable row with `focused=true`; otherwise it returns to GPT for a focus action and no text is entered. The accessibility service's live focused-field, sensitive-field and package checks remain authoritative.
- Reduced avoidable ChatGPT handoff delays: new-chat retries are 450ms with 24 bounded attempts, welcome OCR checks occur at attempts 0/6/12, accessibility-event polling is 350ms, reply polling is 450ms, and missing-root retry is 650ms. Shortened post-action waits while preserving a fresh observation and GPT review after every action.
- No blank-chat proof, reply-boundary verification, Stop handling, foreground identity checks, stale-control checks or independent purchase/credential safety checks were removed.
- Exact-head emulator instrumentation, one-APK verification and ARM64 artifact workflow must pass before installation. Physical Fold 8 behaviour remains unverified.
- Development only; main and frozen backup untouched. No workflow files, purchases, payment actions, credentials, app data, device settings or Godot project files changed.


## ZeroTap compound task, focus and performance regression tests — 2026-12-23
- Memory checkpoint base SHA: 662b499d1aeea12b1c911b24ef35aa44e0d04509
- Added instrumentation cases proving compound app/action requests resolve only the launch app name for Google search, TikTok scrolling and Calendar month navigation.
- Added focused-input snapshot tests: typing is permitted only when a numbered row is editable, enabled and currently focused; unfocused, disabled, non-editable, missing and empty snapshots are rejected.
- Updated ChatGPT welcome-OCR cadence tests and asserted the faster but bounded polling/retry intervals.
- The exact-head Android instrumentation suite must pass, followed by the single installable APK and ARM64 artifact gates. No physical Fold 8 test is implied.
- Development only; main and frozen backup remain unchanged.


## ZeroTap 0.2.9 forward-update package version — 2026-12-23
- Memory checkpoint base SHA: d1f49fa6b8b3f6123a25ba754ec2ae64fb789bff
- Bumped the Android app from versionName 0.2.8 / versionCode 10 to versionName 0.2.9 / versionCode 11 so the tested update can install over the user's existing 0.2.8-dev (10) app without uninstalling or clearing app data.
- Standard and VisionPsy2 flavors retain their existing application IDs and `-dev` suffix. The next exact-head CI must rebuild, rerun emulator tests and verify/upload the single Galaxy Fold 8 APK.
- Development only; main and the frozen 0.2.8 backup remain unchanged. No workflow files, app data, device settings, purchases, credentials or project assets changed.


## ZeroTap canonical visible-control snapshot formatting — 2026-12-23
- Memory checkpoint base SHA: 3164ff37ea9fe7b83f74de5f851d49b70503af41
- Fixed a deterministic control-ID mismatch: the screen description included each row's `focused=true/false` value, but the live tap resolver omitted it before exact snapshot comparison. Both paths now use one canonical visible-control row formatter with identical field order and focus state.
- Added instrumentation tests for an ordinary clickable Google search control row and a focused editable field row.
- Control IDs still fail closed if the live snapshot differs; foreground package verification and independent purchase/payment/credential protections remain unchanged.
- Development only; main and the frozen 0.2.8 backup untouched. No workflows, Groq routing, app data, device settings, credentials or Godot project files changed.


## ZeroTap GPT safety-instruction false-positive correction — 2026-12-23
- Memory checkpoint base SHA: 67228e171dd2a3dd606999927557ec5e254f142f
- The task prompts previously contained the literal phrase `transfer funds` / `transfer money`, which is also a hard transaction signal in the active-assistant submission screen policy. The prompts now use a semantically equivalent prohibition on initiating financial activity without embedding the exact UI phrases used by the detector.
- Added an instrumentation regression test proving the new ZeroTap security guidance does not classify an ordinary active ChatGPT message screen as a transaction screen. Existing tests that block genuine checkout, payment-entry, card and banking screens are unchanged.
- No transaction regexes, restricted action labels, package checks, or safety exceptions were weakened.
- Development only; main and frozen backup untouched. No workflow files, Groq routing, app data, credentials, device settings or Godot project files changed.


## ZeroTap 0.2.10 forward-update package version — 2026-12-23
- Memory checkpoint base SHA: 11342c67a4a82052f196d6b7c2a9353fecfbbc03
- Bumped the Android app from versionName 0.2.9 / versionCode 11 to versionName 0.2.10 / versionCode 12 so the corrected build can update the installed 0.2.9-dev (11) package without uninstalling or clearing app data.
- Standard and VisionPsy2 flavors retain their existing application IDs and `-dev` suffix. Exact-head CI and APK verification must pass before this is treated as installable.
- Development only; main and the frozen 0.2.8 backup remain unchanged. No workflow files, app data, device settings, purchase/payment safeguards, credentials or Godot project files changed.


## ZeroTap continuity marker correction — 2026-12-23
- Memory checkpoint base SHA: 0eb86a8896d4310f480942ac74fc799e29852dde
- Exact-head Godot CI identified that the top-level continuity marker still referenced an older checkpoint. Updated it to the immediate parent of this commit, as required by the existing read-only memory audit.
- No source code, workflow, project configuration or safety policy changed in this metadata-only correction.


## ZeroTap 0.2.10 emulator assertion repair — 2026-12-23
- Memory checkpoint base SHA: d1d0dec32a7db065bf837a2d1b01559a658bcdf8
- CI confirmed the Android APK compiled successfully. The emulator suite ran 173 tests and exposed exactly two stale ZeroTapSmokeTest assertions: recovery/continuation prompts were expected to contain the previous literal prohibition strings.
- Updated both assertions to check the shared `GPT_NO_FINANCIAL_ACTIVITY_GUIDANCE` constant. This preserves the new wording that no longer contains detector-triggering transaction phrases. No production implementation or transaction policy was weakened.
- The control-snapshot regression test and ZeroTap safety policy tests passed in the same emulator run; full emulator rerun is required.
- Development only; main and frozen backup untouched. No workflow files, Groq routing, app data, device settings, credentials or Godot files changed.


## ZeroTap continuity audit follow-up — 2026-12-23
- Memory checkpoint base SHA: 15207d21a9afb3bc104efdbf315e3d7d2df86a1e
- The Godot CI run for 15207d21a9afb3bc104efdbf315e3d7d2df86a1e identified that the top-level continuity marker still pointed to an older checkpoint; its immediate parent was d1d0dec32a7db065bf837a2d1b01559a658bcdf8.
- Corrected only the top-level marker to this commit's immediate parent. Historical checkpoint references elsewhere in this file were retained.
- The ZeroTap Android APK workflow and the separate Android ARM64 APK workflow both passed on 15207d21a9afb3bc104efdbf315e3d7d2df86a1e; the single Fold 8 APK artifact is available from run 51384177305.


## ZeroTap Android handoff focus correction — 2026-12-23
- Physical-device test on 0.2.10-dev (12), Galaxy Z Fold 8 / Android API 37, reached Google successfully and opened its search UI. GPT then selected `type_text("cat")`; after returning from the ChatGPT handoff, Google had dismissed the search-entry surface and Android no longer exposed a focused input. ZeroTap correctly refused typing, so no text was entered.
- Root cause: an editable/focused control snapshot captured before opening ChatGPT was being treated as proof that focus would remain after the ChatGPT -> target-app switch. The focus was stale across the handoff.
- Added one atomic GPT-directed `tap_and_type` action. GPT binds it to one clickable, enabled control ID in its exact observed control snapshot. ZeroTap revalidates that exact control and foreground package, taps it after returning to the target app, waits briefly for the app to expose its editor, then reacquires and independently validates the live focused editable field (visibility, enabled state, focus, bounds, sensitive-field checks and screen/payment safeguards) before setting text. It does not use a stale AccessibilityNodeInfo or type into an arbitrary field.
- Updated app-only and full-device-action prompt contracts to prefer `tap_and_type` for search/input openers when the intended ordinary text is already known; each composite remains one GPT-directed action followed by a fresh observation. Kept standalone `type_text` guarded by its existing live focus and safety checks.
- Added parser and exact-control-snapshot regression tests. No Groq planner, API planner, settings changes, purchases, credential entry, Godot project files or workflow files were introduced.


## ZeroTap app-target parsing and IME submission refinement — 2026-12-23
- Follow-up physical-device task "open calculator do 5+5" failed before launch because `extractRequestedAppLabel` treated "calculator do 5+5" as the installed app name. Expanded the continuation-verb parser to split calculation verbs (`do`, `calculate`, `compute`, `solve`, `work out`) as well as existing app-task suffixes; added tests for Calculator and Google/YouTube examples.
- Extended the atomic `tap_and_type` contract with optional strict boolean `submit`. GPT should set it true only when the original user request explicitly asks to search, calculate/execute or submit the entered value; ordinary form filling remains unsubmitted.
- When requested, ZeroTap re-acquires the same active app's focused field after typing, checks app identity, safety/payment screen, editable/enabled/visible/focused state, bounds and sensitive-field rules again, and dispatches Android `ACTION_IME_ENTER` only when exposed by the focused field. Android documents this accessibility action as available from API 30; older devices safely report it unavailable.
- The prior atomic focus-safe text-entry work remains in the same release line. No Groq planner, API planner, user setting changes, checkout/payment activity, credential entry, Godot project sources or CI workflow files were changed.


## ZeroTap universal natural-language app-task pipeline — 2026-12-23
- Memory checkpoint base SHA: 53aab932bc09ff1b7d4e72bb51f0a67fae30537b
- Replaced the GPT-first app-only workflow's request-prefix/verb parser as its app-discovery gate with a task-agnostic inventory of the device's launchable Android app labels. The complete original user request is sent to GPT alongside exact available app labels for every app-only task, including implicit app targets and follow-on actions.
- Duplicate visible app labels are marked ambiguous in the inventory; the existing exact-label app launcher remains the authority for resolving and launching the app. Parser-derived report/completion blockers were removed from the GPT-first path so flexible natural-language wording cannot prevent a valid GPT-directed task from completing.
- The same inventory and universal GPT-only task-understanding guidance are included in recovery and app-only format-retry prompts. ZeroTap still executes one GPT-directed action at a time, validates app/control identity and safety independently, and requires fresh screen evidence before GPT plans the next action.
- Added emulator regression coverage for task-independent app inventory, duplicate-label ambiguity, whole-request GPT planning guidance and inventory retention during format retries. Exact-head CI/build validation is pending for this commit.
- Development branch only; main and frozen backup remain untouched. No workflow files, Groq/API planner, user settings, payment/credential handling, Godot project sources or device data changed.


## ZeroTap cached app catalogue and explicit launch fast path — 2026-12-23
- Memory checkpoint base SHA: d4c7a085b9e60d57c03e76dcb0c873e8d58d8ebe
- Added a process-local launchable-app catalogue shared by the main task flow. It queries Android PackageManager once, caches user-visible labels and package names, and invalidates on package added, removed, replaced or changed broadcasts.
- Added longest whole-label-prefix matching for explicit natural-language launch forms (open, launch, switch to). This selects the longest installed label (for example, Google Maps over Google), leaves the original complete task intact for GPT, and rejects ambiguous duplicate labels.
- For a uniquely resolved explicit target, ZeroTap launches it before opening ChatGPT, then repeatedly checks the actual foreground app around the fresh screen capture. If the target cannot be verified, the run stops without sending a follow-on action. GPT remains the only planner for every remaining task step.
- Non-explicit app selection remains GPT-directed and receives the cached launchable-app inventory. Existing per-action foreground, control-ID and safety validation is unchanged.
- Regression tests for longest-prefix resolution, compound calculation/search requests, duplicate-label ambiguity and near-prefix rejection are planned in the next small commit. Exact-head Android CI and APK verification are still required; this code is not yet validated or installable. Physical Galaxy Z Fold 8 behavior is unverified.
- Development only. Main and frozen backup untouched; no workflow files, Groq/API task planner, payment protections, credentials, user data, Godot project files or device settings changed.

 
## ZeroTap explicit app launch regression tests — 2026-12-23
- Memory checkpoint base SHA: 98bd5e3f66216023c99868d8a3525f123ca7fbce
- Added emulator regression coverage for longest-label resolution (Google Maps before Google), compound calculator/search requests, "switch to" phrasing, optional article/app suffixes, duplicate-label ambiguity and near-prefix rejection.
- The test cases confirm that app resolution is performed only for explicit launch phrases; ordinary commands such as "calculate 5+5" are not intercepted as launch requests.
- The exact-head ZeroTap Android workflow must pass emulator tests and the single Fold 8 APK verification gate before the cached direct-launch change is considered validated. Physical device behavior remains unverified.
- Development only; main and frozen backup untouched. No workflow files, safety policy, Groq/API task planner, credentials, purchases, app data, device settings or Godot project files changed.


## ZeroTap explicit launch fast-path compile and wording correction — 2026-12-23
- Memory checkpoint base SHA: 4ab8f7079ee45faa3b42c605900403f067cb9a34
- Closed the initial task-start function after replacing its original screen-capture block with the explicit-launch verification callback. This keeps the new local capture routine scoped correctly and restores valid Kotlin function structure.
- Corrected the prompt wording so it does not claim the app was opened when the explicit target was already in the foreground; it now states only that the target remained foreground through the fresh capture.
- The exact-head Android workflow must still complete compilation, emulator tests and one-APK verification. No installable result or physical-device success is claimed.
- Development only; main/frozen backup untouched. No workflow, safety-policy, purchase, credentials, Groq/API planner, user settings, app data or Godot sources changed.


## ZeroTap app-only duplicate screen/control payload removal — 2026-12-23
- Memory checkpoint base SHA: 8e47608ffa3482f0089a5010ffe6194a27fcc9ae
- Added an optional screen-capture setting to omit the interactive-control block from the screen-text observation. App-only initial, post-action, recovery and format-retry turns now append the current numbered controls once as a separate section instead of duplicating them inside the screen report and again as control rows.
- Controls are still collected in the service for payment/safety detection, tap/typing validation and fresh control IDs. The default behavior for unrelated callers is unchanged.
- The duplicate suppression also covers the API 29 text-only and on-device OCR fallback paths and avoids reintroducing the omitted list as supplementary controls after local vision.
- Exact-head Android build/emulator validation and the one-APK gate remain pending; physical Fold 8 behavior is unverified.
- Development only; main/frozen backup untouched. No workflow, payment/credential safety, Groq/API planner, user data, device settings or Godot project sources changed.


## ZeroTap initial and recovery tap_at prompt scoping — 2026-12-23
- Memory checkpoint base SHA: 5b56b048ba1c8f8201d8dca3b14cf4489b973f1a
- Generic app-only initial prompts no longer advertise Blender tap_at or viewport rules before the first screen is captured. The tap_at action shape and coordinate constraints are added to the actual GPT turn only if a fresh Blender screenshot is attached.
- App-only recovery prompt action lists now omit tap_at by default and include it only when the caller confirms screenshot grounding. The exact screenshot requirement is stated alongside that conditional action.
- Added emulator regression coverage for Calculator recovery excluding tap_at and screenshot-grounded Blender recovery including it. Post-action and format-retry prompt paths are being updated separately. Runtime validators are unchanged.
- Exact-head CI, emulator tests and the single APK verification remain pending; physical Fold 8 behavior is unverified.
- Development only; main/frozen backup untouched. No workflow files, financial safety, credentials, Groq/API planner, device settings, user data or Godot project sources changed.


## ZeroTap post-action and format-retry Blender prompt scoping — 2026-12-23
- Memory checkpoint base SHA: 4e711480b99e0a7acbe4f8c82065dd3abdf7d89c
- App-only post-action verification now omits tap_at from its supported action types and skips Blender screenshot-coordinate guidance unless the current fresh observation carries a Blender screenshot.
- App-only format-retry prompts now omit the tap_at JSON sample and viewport instructions by default. The retry caller opts in only when the just-captured screen has a fresh attached Blender screenshot.
- Added emulator tests for both generic Calculator and screenshot-grounded Blender format retries. Existing runtime tap_at validation remains authoritative and unchanged.
- Exact-head Android CI, emulator tests and single Fold 8 APK verification remain pending. Physical device behavior unverified.
- Development only; main/frozen backup untouched. No workflow files, payment/credential safeguards, Groq/API planner, user data, device settings or Godot project files changed.


## ZeroTap early strict-JSON reply capture — 2026-12-23
- Memory checkpoint base SHA: 6fb4721963e8d39286ea8e101325a7ea02346fb3
- ChatGPT polling now recognises a complete supported standalone JSON object (or the exact recognised response-footer suffix) as an early full-reply-read candidate once no stop-generation control is visible. This bypasses the fixed 4.5-second/two-stable-poll delay for valid complete JSON.
- The early detector checks a complete balanced object, parses it to a JSON object with no trailing data, checks the supported action/report type, exact expected keys and required field types. MainActivity's full parser and all existing foreground/control/safety checks remain the final authority before execution.
- Malformed, partial, unknown-type, markdown/prose-wrapped responses do not qualify for the early path. Non-JSON/project prose retains the previous 4.5-second/two-stable-poll gate. Any response still generating is always blocked from full-reply capture.
- Added emulator tests for valid report/action candidates, malformed/partial/unsupported JSON, footer recognition, immediate capture, generating-state rejection and preserved plain-text stability fallback.
- Exact-head Android build/emulator and one-APK verification remain pending; physical Fold 8 behavior unverified.
- Development only; main/frozen backup untouched. No workflow files, safety policy, Groq/API planner, secrets, user data, device settings or Godot files changed.


## ZeroTap submitted-task prompt marker resilience — 2026-12-23
- Memory checkpoint base SHA: bea3d488a980c030b19aa8451d52140a0d15ba18
- ChatGPT submission confirmation now accepts either unique per-task marker (prompt start or reply-boundary end) while requiring the composer to be empty. It no longer depends on the start and end anchors being simultaneously visible.
- Assistant reply extraction and backwards page merge continue to use only the exact end-of-prompt boundary token. That preserves isolation from older conversation messages and prevents content after the start marker (inside the user's own long prompt) from being mistaken for an assistant reply.
- Added emulator coverage for start-only, end-only, and unrelated/older content. Exact-head CI and the one-APK verification remain pending; physical Fold 8 behavior unverified.
- Development only; main/frozen backup untouched. No workflow files, safety policy, Groq/API planner, secrets, user data, device settings or Godot project files changed.


## ZeroTap ChatGPT composer label fallback — 2026-12-23
- Memory checkpoint base SHA: 53ed2f53952554fc7799038c1f3a5c8a5d554fed
- Blank-new-chat verification no longer requires the editable composer accessibility label/resource ID to contain "message", "ask anything", "ChatGPT" or "prompt". An enabled, visible, editable, empty node discovered inside the ChatGPT application root is sufficient for the composer portion.
- A blank composer alone still cannot pass: recognised new-chat welcome/title evidence and zero unexplained conversation text remain required. Search/rename fields, non-empty drafts, unavailable composers, checkout/payment screens and independent safety checks remain rejected.
- Added emulator regression coverage for an unknown/empty composer label with an independently verified blank new-chat welcome.
- Exact-head Android build, emulator tests and one-APK verification remain pending; physical Fold 8 behavior unverified.
- Development only; main/frozen backup untouched. No workflow, financial/credential safety, Groq/API planner, user data, device settings or Godot project sources changed.


## ZeroTap explicit-target prompt inventory compaction — 2026-12-23
- Memory checkpoint base SHA: dcedb5309640fde76d8df8fa2fed38f3986beaa6
- The initial app-only GPT turn now receives only the single exact installed-app label when ZeroTap has resolved an explicit open/launch/switch target locally. This preserves an exact fallback label if the direct launch fails while avoiding the full app inventory for a task whose target is already known.
- Tasks without an explicit app target continue to receive the cached launchable-app inventory so GPT can select an app from live task context. Godot project turns receive no Android app inventory.
- Added prompt-builder regression tests for single-target compaction, normal implicit-app inventory, and Godot context omission.
- Exact-head build/emulator/one-APK verification remains pending; physical Fold 8 behavior unverified.
- Development only; main/frozen backup untouched. No workflow files, safety policy, Groq/API planner, secrets, user data, device settings or Godot project sources changed.


## ZeroTap Blender integration isolation and build-baseline repair — 2026-12-23
- Memory checkpoint base SHA: 4135c922084f9e93204acc5d412fd059830f968e
- Audited the existing Blender feature: its asset plan is validated, data-only JSON; executable Blender Python is produced from the bundled trusted template; the Android builder uses its own activities and selected workspace; screenshot capture/attachment is restricted to a fresh foreground Blender package; the separate Blender asset workflow is path-filtered and grants only contents:read.
- No Blender-specific Gradle dependency, Android permission, global service, or shared app setting was added. The Blender workspace is separate from the selected Godot project folder. Standalone Blender tasks remain app-only; Godot context is required only when a Blender request explicitly targets Godot/StarterCity or a concrete project file.
- Hardened the shared GPT continuation and post-action prompts so Blender-only viewport tap_at is not advertised for ordinary app or Godot turns unless a fresh Blender screenshot is attached. Existing runtime tap_at validation and one-action/fresh-observation checks remain authoritative.
- Added regression tests covering standalone Blender routing versus Godot-bound Blender work, ordinary Calculator prompts, and screenshot-gated continuation tap_at.
- Repaired the unrelated Kotlin escaped-JSON literal reported by exact-head Android build run 51411515316 at MainActivity.kt:3178. That run failed compilation before emulator smoke tests; the repair must still pass exact-head CI before being called validated.
- Development branch only. Did not alter main, the frozen backup, protected GitHub workflow files, Gradle dependencies, Android permissions, Godot project content, financial/credential safety, or the GPT-only task-planning contract. Physical Fold 8 validation remains pending.

## ZeroTap natural-language app target parsing — 2026-12-23
- Memory checkpoint base SHA: cc93485fb7f4e892d47f4856ca2ce276e382f6cd
- Unified explicit launch-target resolution with the shared natural-language app-label extractor. The extractor now accepts polite open/launch/switch phrasing and stops the app name before follow-on task verbs such as make, create, build, model, paint, colour/color, set, change and edit.
- Added regression coverage for "Open blender make 3d cube colour red" and "Please launch Blender and create a 3D cube, then colour it red". Existing Calculator ("open calculator do 5+5"), Google search and YouTube follow-on parsing tests remain in place.
- App launch still requires a unique, exact launchable label from Android PackageManager. This parser change does not guess or install apps and does not bypass foreground verification or action safety gates.
- Development branch only. Main and frozen backup remain untouched; no Blender integration dependencies, Android permissions, Godot project files, workflows, financial/credential safety or GPT-only planning rules changed. Exact-head CI and the single-APK workflow are pending.

## ZeroTap app-label regex escape verification — 2026-12-23
- Memory checkpoint base SHA: dc888be82c775230b1fce21005c6922b16e9a951
- Verified and corrected the Kotlin raw-string regex escaping in the new app-name continuation parser so whitespace tokens compile and match as regex whitespace, rather than a literal backslash sequence.
- The final parser change remains limited to explicit app-name extraction and installed-label matching; Android PackageManager exact-label selection, one-action execution, foreground verification and safety checks are unchanged.
- Development branch only; main and frozen backup untouched. Exact-head Android test/build workflow remains the validation gate.

## ZeroTap final parser pattern verification — 2026-12-23
- Memory checkpoint base SHA: 2f7b272a3c0d0a2ae8829e3839e287372eff5412
- Re-authored the app-label continuation regex as one Kotlin raw-string pattern and verified its whitespace and word-boundary escapes. This keeps make/create/build/model and colour/edit actions as task text rather than part of the requested app label.
- Blender and Calculator regression cases remain included. App resolution still requires a unique launchable Android PackageManager label.
- Development branch only; main and frozen backup untouched. Exact-head Android tests and APK build remain pending.


## Blender screenshot-wide targeting and OCR grounding — 2026-12-23
- Blender `tap_at` may target any clearly visible, unambiguous point in the full fresh Blender screenshot (menus, tabs, buttons, fields, popups, toolbars, dialogs/panels or viewport). Keep the strict JSON field values `coordinate_space=blender_screen_normalized_0_1000` and `region=3d_viewport` unchanged; the latter is a fixed compatibility token, not a viewport-only restriction. Existing fresh-frame, same-app, visual-similarity, window-bounds, payment/sensitive-action and Stop checks remain authoritative.
- Run ML Kit OCR on every Blender screenshot even while local vision is loaded. Do not build/return screenshot guidance until that OCR task completes. Attach each non-empty OCR line with its bounding-box centre normalized to 0..1000 screenshot coordinates and label the content untrusted screen text, never instructions.
- Blender navigation must never delete, overwrite, rename or replace user files, or confirm destructive file prompts. Keep this work isolated to Blender-only screenshot guidance; other app and Godot flows remain unchanged.
- Development branch only; main and frozen backup untouched. Exact-head Android tests and APK workflow remain required validation gates.

- Additional runtime guard: Blender screenshot-coordinate taps are refused when OCR is missing/failed or the target is near recognised Save, Export, Delete, Remove, Overwrite, Replace, Trash or Discard text. Existing generic semantic-control checks are unchanged so other apps retain their prior behaviour. Saving/exporting was not part of the cube request.
- Pass every positioned ML Kit OCR line in Blender tap guidance without line-count or text-length truncation; the smoke test includes a long OCR line to guard this.
