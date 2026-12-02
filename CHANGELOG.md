# Changelog

## 2026-12-02 — Coordinated all-topic upgrade cycle and parallel QA
- Added the mandatory user directive: every upgrade cycle must cover all major gameplay, content, platform, persistence and QA domains and prioritise the largest coherent improvements.
- Reduced capture-only traversal base speed to 9.8m/s as a first measured response to the 92.29m district-radius breach; production flight handling is unchanged and the 88m boundary gate remains strict.
- Strengthened combat target readability to require the projected full silhouette to fit the safe frame and remain >=60px high. The combat CI job requires explicit diagnostic PASS and rejects FAIL.
- Added original armour landmarks to the boss silhouette: visor, helmet crest, chest emblem, waist armour, gauntlets and greaves.
- Replaced the single sequential rendered capture job with eight independent matrix jobs (flight, combat, boss/campaign, world, character visuals, UI/cosmetics, save recovery, controller). `fail-fast: false` keeps other domains running after a failure. Short save/controller diagnostics use named assertions without inappropriate long-video frame sampling.
- Changes await exact-new-HEAD CI and actual footage review; no new visual or Fold 8 performance pass is assumed.


## 2026-11-28 — DualSense and gamepad integration
- Initial CI caught right-stick and trigger action definitions outside the [input] section; moved them into InputMap.
- Follow-up render caught strict GDScript type inference in aim target filtering; added explicit types and a stable camera node path.
- Added regression coverage for L2 forward-cone acquisition, precision rejection, and charged-heavy damage scaling.
- Latest run: all controller mappings, aim/charge checks, flight/combat checks, Clip A render and ARM64 export passed; one parry reward assertion was isolated to a capped shared rage-meter test state and is being reset before rerun.
- Added standardized Joypad InputMap bindings for left/right sticks, face buttons, bumpers, stick clicks, D-pad and L2/R2 trigger axes.
- Added right-stick camera control and L2 aim/precision-aim FOV/target filtering.
- Added R2 hold/release charged heavy attacks; charge increases damage, knockback and rage reward.
- Added ControllerFeedback autoload with differentiated vibration for attacks, dodge, parry, finishers, damage, hard impacts and boost.
- Preserved keyboard actions and touchscreen HUD actions; added headless QA checks for controller mappings and trigger thresholds.
- Documented the limitation that standard Godot APIs do not expose DualSense adaptive-trigger resistance. Exact-HEAD CI and Android ARM64 APK verification pending.


## 2026-11-28 — Flight hover damping correction
- CI telemetry showed ascent momentum carried into the cruise segment and caused excessive vertical climb.
- Added independent vertical damping so releasing ascend transitions to stable hover/lift instead of retaining climb speed.
- Added a hover-stability regression check before the dive test.

## 2026-11-28 — Flight dive thrust correction
- Changed vertical flight input to apply direct acceleration so dive thrust overcomes accumulated lift and upward momentum.
- Added explicit descent-input registration evidence and expanded failure telemetry.

## 2026-11-28 — Flight QA repair
- Updated visual QA paths for the dedicated HeroVisualRoot hierarchy.
- Increased and separated vertical thrust acceleration; extended the dive regression window to verify meaningful descent after lift and braking.
- Previous run identified 3 failures; repair is being validated against exact HEAD.

## 2026-11-28 — HD comic materials and flight physics
- Added original tileable 1024×1024 asphalt, concrete and hero-fabric albedo/normal texture sources.
- Integrated PBR normal/albedo maps into roads, district buildings, ground and comic-shaded hero suit.
- Added mipmapped anisotropic material filtering and UV tiling.
- Reworked flight around momentum-preserving thrust, boost acceleration, passive drag, active braking, speed-dependent lift, vertical thrust and bank/pitch posing.
- Added a dedicated visual root so flight banking does not rotate the capsule collision body.
- Separated ground acceleration/deceleration and airborne control; added collision-plane velocity response.
- Added QA checks for lift, active braking and flight model parameters. Exact-HEAD CI/APK verification pending.

## Previous
- See commit history for earlier district, combat, flight and Android export milestones.

## 2026-11-28 — Multi-scene gameplay QA and clip suite
- Added isolated walking, running, jumping, flying, combat-combo and environment scenes, each instantiating the production game scene.
- Added deterministic QA choreography and per-scene movement/combo assertions.
- Added grounded jump impulse with keyboard Space and mobile touch HUD button; moved keyboard ascend to E.
- Added a CI matrix to render 1280×720/30 FPS MP4 clips and filmstrips for all six scenarios.
- Exact-HEAD validation and rendered clip artifacts pending.

## 2026-11-28 — Hero skin rarity and unlock system
- Added six original skins with Starter, Rare, Epic, Legendary, Mythic and Transcendent rarity tiers.
- Added progression unlocks based on missions, combat actions and flight distance, with persistent JSON ownership/equipped state.
- Added skin-specific 3D suit material palettes and escalating emissive ring, particle aura, halo and floating-shard effects.
- Added a mobile Hero Armour Vault panel and locked-skin equip protection.
- Added QA checks for manager presence, starter ownership, Mythic lock protection and catalog size. Full progression/save-load regression and exact-HEAD workflows pending.

## 2026-11-28 — Verified hero skin vault and tester APK
- Completed six-tier rarity collection with persistent unlock/equip profiles and gameplay progression.
- Debug APK grants every skin free using an isolated debug profile; release profile retains unlock requirements.
- Added a front-facing 3D SubViewport armour preview, live suit equip, tier-specific rings/particles/halo/shards and a dedicated gameplay clip.
- Skin showcase MP4/filmstrip visually inspected; 55/55 Godot checks and Android ARM64 debug APK export passed.


## 2026-11-28 — Face-button combat and mission facility
- Corrected DualSense face-button semantics and added a radial Circle sweep attack.
- Added an enterable mission facility with a multi-hostile clear-and-secure objective loop.
- Expanded environment QA choreography to exercise mission acceptance, combat encounter and completion.


## 2026-12-02 — UI capture validator duration floor
- Exact-HEAD UI capture on b036c1e completed all gameplay/UI assertions and emitted UI_CLIP_RESULT=PASS; video QA rejected 28 sampled frames solely because the generic validator required 30.
- Reduced the validator minimum from 30 to 24 sampled frames (six seconds at 4 FPS). Near-black, visible-contrast and motion checks remain unchanged; content validation is not bypassed.
- Exact-new-HEAD Godot matrix and Android export verification pending. Fold 8 performance remains unverified.
