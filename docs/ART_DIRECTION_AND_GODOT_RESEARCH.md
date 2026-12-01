# Visual Reference & Godot 4 Development Research

Project: Original comic-book 3D open-world superhero game  
Branch: `development`  
Purpose: visual/technical research reference only. These links point to third-party and official copyrighted material; they are not game assets and must not be copied into the project as textures, meshes, characters, logos, audio, story, or animations. The shipped game remains original IP.

## 1. Visual target distilled from Invincible VS

Use the *production principles*, not the protected designs:
- **3D characters with graphic comic-book readability:** strong silhouettes, clear muscle/armor forms, bold colour blocking, controlled surface detail and readable facial/helmet shapes.
- **Stylised physically based materials:** preserve the graphic colour language while adding believable material response, edge highlights, roughness variation and convincing lighting. Avoid simply applying a flat 2D toon shader to every surface.
- **Strong pose and animation silhouettes:** readable anticipation, impact, recoil, follow-through and aerial poses; make attacks understandable at gameplay camera distance.
- **Cinematic action presentation:** dramatic camera framing, hit-stop, controlled shake, speed trails, debris, impact flashes and environmental response.
- **Destructible-looking environments:** damaged streets, fractured pavement, broken facades, dust, smoke, sparks and scattered debris; use layered effects rather than expensive full-scene destruction.
- **Colour and lighting contrast:** saturated hero accents against more grounded urban environments; warm daylight and dramatic night lighting as distinct scene moods.
- **High-quality 3D adaptation, not literal 2D copying:** adapt proportions, materials and details so the character works from every angle and deforms correctly.

Important: Invincible VS is a 3v3 arena fighter, not an open-world game. Borrow visual presentation and combat readability only. Our game needs its own traversal scale, city density, camera language, mission staging and exploration systems.

## 2. Curated screenshot references

Official publisher/platform galleries are the preferred sources. The direct screenshot links below are for visual study in the browser; retain source attribution and do not redistribute them as game assets.

### Official PlayStation gallery
- [Invincible VS — PlayStation UK gallery and game page](https://www.playstation.com/en-gb/games/invincible-vs/)
- Gallery subjects include ground combat, aerial combat, character damage, energy attacks and character close-ups.

### Official Xbox gallery
- [Invincible VS — Xbox UK game page and media gallery](https://www.xbox.com/en-gb/games/invincible-vs)
- Gallery subjects include ruined-city staging, characters in motion, projectile attacks and environmental destruction.

### Selected screenshot examples (third-party editorial captures)
![Rooftop combat, warm light, debris and strong silhouettes](https://media.vandal.net/i/1200x900/4-2026/9/2026499301018_1.jpg)
Source: [Vandal screenshot gallery/article](https://vandal.elespanol.com/)

![Ruined urban street, character contrast and environmental damage](https://img.xboxachievements.com/images/monthly_2025_06/screenshots/13020/invincible_vs_combat_thulabp_0bbe9f90-a212-4fd3-9e00-b56f13f98a8a.jpg)
Source: [XboxAchievements screenshot gallery](https://www.xboxachievements.com/game/invincible-vs/screenshots/)

![Snowy stage, dramatic character posing and readable combat framing](https://images.pushsquare.com/screenshots/163476/large.jpg)
Source: [Push Square review](https://www.pushsquare.com/reviews/ps5/invincible-vs)

![Night-time ruined street, projectile lighting and debris](https://xboxwire.thesourcemediaassets.com/sites/2/2025/10/Screenshot-3-48bbbbfa46cda3b041d9.jpg)
Source: [Xbox Wire](https://news.xbox.com/en-us/2025/10/09/invincible-vs-intelligence-agent-cecil-stedman-joins-the-roster/)

## 3. Video and production references

- [Official Invincible VS website — trailers and gameplay features](https://invinciblevs.com/)
- [Official gameplay reveal trailer announcement](https://invinciblevs.com/es/announcement/invincible-vs-gameplay-reveal-trailer)
- [Official story trailer announcement](https://invinciblevs.com/announcement/invincible-vs-official-story-trailer)
- [PlayStation official Angstrom Levy gameplay trailer](https://www.youtube.com/watch?v=JaKAttSHlcQ)
- [Xbox Wire — Invincible VS: A Brutal, Stylish, Accessible Fighting Experience](https://news.xbox.com/en-us/2025/06/10/invincible-vs-fighting-game-preview-xbox-games-showcase/)

Study footage for timing and visual language: take-off anticipation, acceleration, flight turns, punch wind-up, impact pause, knockback arcs, camera shake, debris timing, aerial follow-ups and landing recovery. Do not extract or reuse footage, audio or animations in the game.

## 4. Art-direction interview — particularly useful

- [Game Informer: Invincible VS art director discusses creating the visual style](https://gameinformer.com/exclusive-interview/2026/04/03/invincible-vs-art-director-talks-creating-the-games-visual-style)

Key lesson from the interview: the team did not simply copy a 2D show look into 3D. They adapted designs for 3D anatomy, deformation, camera angles and physically based materials, adding detail where flat surfaces would not hold up. This is directly relevant to our own original hero: create a coherent material library, build a silhouette that reads from gameplay distance, and make every part work under lighting and animation.

## 5. Godot 4 technical research

Use the stable Godot 4 documentation as the implementation authority. Our project currently targets Godot 4.7.2 and the Mobile renderer; check compatibility before using features from newer/unstable docs.

### Character, movement and animation
- [Character input and CharacterBody3D player setup](https://docs.godotengine.org/en/stable/getting_started/first_3d_game/02.player_input.html)
- [AnimationTree: blend spaces, state machines, transitions and root motion](https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html)
- [AnimationTree class reference](https://docs.godotengine.org/en/stable/classes/class_animationtree.html)
- [Godot animation tutorials](https://docs.godotengine.org/en/stable/tutorials/animation/index.html)

Implementation direction:
1. Replace the current procedural limb posing with a proper rigged humanoid model and AnimationPlayer/AnimationTree when a suitable original or properly licensed model is ready.
2. Build locomotion states: idle, walk, run, sprint, jump, fall, hover, forward flight, boost, turn, brake, land, combat idle, light/heavy attacks, hit reactions and knockdown.
3. Blend locomotion by movement speed and direction; use one-shot animation layers for attacks, impacts and special moves.
4. Keep physics movement authoritative in CharacterBody3D; animations should follow movement state and not create accidental movement drift.
5. Add dedicated automated checks for transitions and flight pose, then record footage for visual review.

### Models, rigs and asset pipeline
- [Supported 3D formats and glTF import pipeline](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html)
- [Godot 3D introduction and generated geometry](https://docs.godotengine.org/en/stable/tutorials/3d/introduction_to_3d.html)

Preferred character interchange format: rigged GLB/glTF 2.0 with embedded PBR textures and named animation clips. Keep source files and licence/attribution notes alongside imported assets. Avoid relying on OBJ for characters that need skeletons and animation.

### Rendering, shaders and mobile performance
- [Godot renderer overview](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)
- [Godot rendering feature list, including Toon shading](https://docs.godotengine.org/en/stable/about/list_of_features.html)
- [Mobile rendering limitations](https://docs.godotengine.org/en/3.6/tutorials/rendering/rendering_limitations.html)
- [Optimizing 3D performance](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html)

Implementation direction for Snapdragon/Adreno:
- Keep the Mobile renderer unless measured device tests justify a change.
- Use stylised PBR/toon materials with controlled specular response; test shader features on Android, not only desktop CI.
- Budget real-time shadow casters and dynamic lights; bake static environment lighting where appropriate.
- Use LODs, occlusion, distance-based effect reduction and limited on-screen debris.
- Use MultiMesh for repeated city props/vegetation where appropriate.
- Stream city blocks/districts in manageable chunks; do not load the entire future open world into memory at once.
- Profile GPU, CPU, memory, draw calls and thermal behaviour on the actual target phone. CI frame rates are not device performance evidence.

## 6. Project-specific visual acceptance checklist

- [ ] Hero silhouette reads clearly at close, medium and distant gameplay camera distances.
- [ ] Original costume, emblem, colours, powers and proportions; no Invincible character or costume copy.
- [ ] High-quality 3D materials with visible form, subtle roughness variation and consistent highlights.
- [ ] Rigged locomotion, flight, landing and combat animation with smooth blends.
- [ ] Flight has convincing acceleration, banking, braking, hover and landing transitions.
- [ ] Combat impacts communicate weight through animation, VFX, audio, camera and environmental response.
- [ ] City scenes have strong composition and layered detail without exhausting mobile GPU/memory.
- [ ] Android footage and profiling are captured on the target Snapdragon device before performance claims.

## 7. Next implementation sequence

1. Finish and inspect the current exact-commit CI/APK/capture runs before changing gameplay code.
2. Replace the current articulated primitive hero with an original rigged GLB character; preserve the current controller and QA contract.
3. Add an AnimationTree locomotion/flight state machine.
4. Build a flight test route and capture a dedicated flight clip.
5. Upgrade combat presentation with staged anticipation/impact/recovery, hit reactions and scalable VFX.
6. Create the first city block using modular buildings, road props, lighting and streaming boundaries.
7. Validate each change in CI and on the physical Android device.

---
Reference sources last reviewed: 2026-11-28. Links are pointers to external material, not a claim that media files have been downloaded or archived locally.
