# Invincible — Canonical Roadmap

## Mandatory all-topic upgrade cycles (effective 2026-12-02)
Every upgrade cycle audits and improves all active pillars together rather than advancing only one narrow feature:
- Flight, movement, traversal and camera.
- Combat, powers, enemy reactions and boss encounters.
- Hero/enemy character models, rigging, animation and shaders.
- City/environment art, regional travel, map and streaming.
- Campaign structure, missions, objectives, cutscenes and persistence.
- HUD, controls, cosmetics, progression and accessibility.
- Android export, Fold 8 performance, frame pacing, memory and thermals.
- Save/load recovery, controllers and haptics.
- Build, CI, recovery archives and per-domain QA.

Parallelise independent capture/test suites with fail-fast disabled. Noncritical polish issues can be logged for the next iteration; import/parse/runtime crashes, data loss, save corruption and broken export failures are stop-ship. Preserve GL Compatibility and never infer Fold 8 performance from desktop software rendering.

## Latest exact-HEAD evidence — c538ddd (2026-12-02)
- Godot headless: PASS, 154/154 gameplay self-tests; import and main-scene launch passed.
- Memory audit: PASS, no errors/warnings.
- Android ARM64 debug APK: export/upload PASS.
- Rendered QA: flight capture FAIL because radius reached 92.29m against the 88m cap; other route telemetry (flight, boost, dive, steering, 79.83m displacement, 186.64m route, 5.51rad heading, 29.08m altitude gain) passed.
- Sequential capture stopped after this flight failure, so combat/boss/world footage was not produced.
- Fold 8 sustained FPS, thermal and memory performance remain UNVERIFIED; user-confirmed basic launch/run is not a performance pass.


## Visual identity — Comic-book 3D
- [x] Original tileable 1024×1024 asphalt, concrete and hero-fabric albedo/normal texture sources added; material and shader integration in current pass.
- [x] Separate visual root for bank/pitch animation without rotating the hero capsule collision body.
- Original comic-book silhouettes, toon lighting, ink outlines, vivid controlled palette, rim highlights and readable dimensional action.
- All characters, costumes, symbols, powers, villains, factions, locations and story remain original or properly licensed.
- [x] Toon shader, hero outline and stylised blockout palette; 13/13 self-test on SHA 245c7245a7d157561918053b1fb4bb2999095efa, CI 46190432233.
- [x] Curated Invincible VS visual/Godot research references saved in docs/ART_DIRECTION_AND_GODOT_RESEARCH.md (linked external media, not locally copied assets).

## Campaign direction — full-length 3D story saga
- [x] Story-first direction recorded: fully 3D open-world action-adventure, connected multi-arc campaign, evolving cast, consequential missions and persistent world state.
- [x] Original-IP boundary and story-bible requirements documented in docs/CAMPAIGN_DIRECTION.md.
- [ ] Create the original universe story bible: setting, protagonist, supporting cast, factions, power rules and complete campaign chronology.
- [ ] Build a playable vertical-slice district with one complete authored story mission, dialogue/cutscene beats, objectives, encounter, aftermath and save/reload.
- [ ] Expand into multiple connected campaign arcs after the vertical slice and Android performance are verified.

## Gameplay QA scene suite
- [x] Separate walking, running, jumping, flying, combat-combo and environment test scenes created.
- [x] Deterministic scene director with movement/combo assertions and timed input choreography.
- [x] Jump action added to keyboard and mobile touch HUD; flight ascent key moved to E to avoid conflict.
- [ ] Exact-HEAD CI matrix: all six MP4 clips, filmstrips and scene assertions.

## Controller support
- [x] Standardized DualSense/gamepad InputMap: left/right sticks, face buttons, bumpers, stick clicks, D-pad and analogue L2/R2 thresholds.
- [x] L2 aim/precision aim and flight brake; R2 boost and hold/release charged heavy attack.
- [x] Optional haptics service for combat, impacts and boost; preserves keyboard and touch controls.
- [ ] Physical DualSense USB/Bluetooth and vibration verification on Android; adaptive-trigger resistance requires a separate native extension.

## Infrastructure and Android delivery
- [x] Godot 4.7.2 GL Compatibility renderer prototype, headless runtime/self-test and recovery ZIP pipeline.
- [x] Android ARM64 export preset and independent workflow implemented.
- [x] Android ETC2/ASTC import configured; ARM64 debug APK export and metadata verification passed on SHA ddea3d971586cd96a18abd4f544986f6067e5ec5 (workflow 46191810455).
- [x] Exact-HEAD game CI passed: runtime/self-test, Clip A capture and recovery archive (workflow 46190432233).
- [ ] Install and launch the verified APK on the physical Android device.
- [ ] Install and launch on physical Snapdragon 8 Elite Gen 5 device.
- [ ] Independent second backup and rolling recovery release.

## Playable foundation
- [x] Training arena, placeholder hero and touch HUD.
- [x] Self-test 13/13 on SHA 245c7245a7d157561918053b1fb4bb2999095efa.
- [x] Clip A 1280x720/30 FPS/10s, 10.969m measured movement; CI 46190432233.
- [x] Original 21-part comic-book hero blockout verified on SHA 36237a9c9a75de24379e3fa3675b62d057a17fc3; 14/14 checks passed.
- [x] Procedural running and forward-flight poses implemented; 16/16 checks passed on SHA 7dd707856702ed3b75e4ffff0bfc8e8a68f4f534.
- [x] Responsive flight pass: horizontal/vertical acceleration, speed caps, boost and air-braking; exact-HEAD QA verified altitude, travel, boost, braking, descent and landing (22/22).
- [x] QA verifies controlled descent and gravity-driven landing after flight is disabled.
- [ ] Add deterministic Clip B capture and verify obstacle collision and full flight choreography.
- [ ] Android gameplay/touch verification.

## Next gameplay milestones
- [x] Momentum-based flight thrust, passive air drag, dedicated braking, speed-dependent lift, boost acceleration, bank/pitch pose and collision-plane response implemented; expanded QA in current pass.
- [ ] Record dedicated flight Clip B and verify obstacle collision choreography.
- Character: replace primitive mesh assembly with an original rigged GLB and AnimationTree.
- Combat: combos, hit detection, hit-stop, knockback, enemy reactions and Clip C.
- Powers: data-driven abilities, costs, cooldowns and mobile-safe VFX.
- [x] First procedural Meridian district, road grid, collision buildings, landmarks, map, pulse scan and repeatable incident loop implemented.
- [ ] Expand district art with original modular props, traffic, crowds, destruction and streaming/LOD; record Clip D.
- Campaign: original factions, bosses, dynamic events, destruction, missions, upgrades and versioned saves.

## Guardrail ledger
| Check | Status |
|---|---|
| Research-document commit exact-HEAD CI | PASS on 10bee25235962d899e48caee5af259717cc64712; workflow 46192967401 |
| Research-document commit Android ARM64 export workflow | PASS on 10bee25235962d899e48caee5af259717cc64712; workflow 46192967338 |
| 16/16 procedural pose self-test | PASS on 7dd707856702ed3b75e4ffff0bfc8e8a68f4f534; older gameplay HEAD |
| Clip A movement/video | PASS on 36237a9c9a75de24379e3fa3675b62d057a17fc3; 11.029m |
| Android APK artifact inspection | PASS on 36237a9c9a75de24379e3fa3675b62d057a17fc3; ARM64, ZIP integrity, v2/v3 signature |
| Flight QA on df14b1ee583d15f5ba2dca261aadc74bf8df33db | PASS 22/22; CI 46193860498 |\n| Android ARM64 APK on df14b1ee583d15f5ba2dca261aadc74bf8df33db | PASS; workflow 46193860488; v2/v3 signature |\n| Physical Android and Adreno performance | UNVERIFIED |

CI capture uses software rendering; it is not Snapdragon performance evidence.

## Phase 2 — Freeflow Combat & Rage Finishers
- [x] Four-stage escalating light-combo chain and heavy attack.
- [x] Timed dodge invulnerability and parry counter window.
- [x] Training-target telegraph, attack resolution and parry stagger.
- [x] Air-to-ground slam with landing-area damage.
- [x] Three selectable abilities and full-rage finisher.
- [x] Touch HUD and keyboard mappings.
- [ ] Exact-HEAD CI, Android export and gameplay capture review.

## Hero cosmetics and unlock progression
- [x] Six rarity tiers from Starter through Transcendent, with Rare/Epic/Legendary/Mythic/Transcendent skins.
- [x] Unlock conditions tied to completed missions, combat actions and accumulated flight distance.
- [x] Persistent ownership/equipped profile in user://hero_skin_profile.json.
- [x] Skin-specific suit palettes, emissive rings, particle auras and high-tier 3D signature effects.
- [x] Touchscreen Hero Armour Vault UI for browsing and equipping owned skins.
- [ ] Exact-HEAD save/load, unlock progression and Android APK verification.

## Hero cosmetic collection — verified
- [x] Six rarity tiers and mission/combat/flight unlock progression.
- [x] Free unlocks in debug builds with a separate test profile; release progression remains locked behind gameplay.
- [x] Mobile Armour Vault with 3D animated suit preview and independent Equip action.
- [x] Rarity-specific palettes, animated energy rings, aura particles and Transcendent halo/shards.
- [x] Automated gameplay showcase renders the menu and live suit/effect progression.
- [x] Godot self-test 55/55 and Android ARM64 debug APK workflow passed at `8b5dec449f41bbf38e45729c088a1be24f2f5d86`.


## Combat controls and mission-building vertical slice — current pass
- PlayStation face-button layout: Cross jump, Circle radial sweep, Square combo, Triangle charged heavy.
- L1/R1 dodge/parry; right-stick click activates the selected ability; touchscreen equivalents are provided.
- Enterable Meridian Response Facility with interior consoles, objective beacon and three-hostile clear-and-secure encounter.
- Exact-HEAD Godot self-test, isolated gameplay clips, mission assertions and Android ARM64 debug APK verification pending.
- Production high-detail modular city assets and on-device Snapdragon 8 Elite Gen 5 performance profiling remain future work; CI software rendering is not device evidence.
