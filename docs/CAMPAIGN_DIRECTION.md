# Campaign Direction — Full-Length 3D Superhero Saga

## Player-facing promise
Build a fully 3D, third-person, open-world superhero action-adventure with the scope and continuity of a long-running graphic-novel saga. This is story-first: exploration, relationships, missions, discoveries, escalating threats and consequences advance one connected campaign. It must not become an arena-only fighter.

## Source-material boundary
The ambition is a complete, multi-arc comic-book-style experience. Unless an adaptation licence is obtained, the project uses an original universe and does not reproduce Invincible's protected characters, names, designs, dialogue, scenes, villains, factions or plot events. Invincible and Invincible VS remain high-level visual/gameplay references only. Personal use does not itself grant adaptation rights.

## Format and structure
- Fully 3D gameplay, characters, environments, animation, lighting, physics and cinematic cutscenes.
- A continuous chronological campaign divided into major arcs, chapters and missions.
- Each arc has a beginning, escalating middle, turning point, climax and aftermath.
- The protagonist, supporting cast, rivals and antagonists evolve across the whole timeline.
- Earlier choices, injuries, destroyed locations, alliances and unlocked abilities can affect later missions.
- Main story missions are supported by optional rescues, investigations, character missions, training, world events and traversal challenges.
- Boss encounters are story set-pieces with readable mechanics and narrative consequences, not disconnected tournament matches.
- The world changes as the story progresses: public trust, faction influence, damaged districts and available activities can change.

## Original universe requirements
Before implementing campaign content, define a canonical story bible containing:
1. Original world history, city districts and timeline.
2. Protagonist identity, origin, motivation, flaws, power rules and growth.
3. Supporting cast with relationships, motivations and long-term arcs.
4. Original hero organisations, rival groups and antagonistic factions.
5. Power scale, limitations, costs and consequences.
6. Campaign chronology, chapter summaries, mission dependencies and continuity notes.
7. Character/location state that persists between chapters and save files.

Do not create thinly disguised one-to-one copies of existing comic characters. Use broad genre themes only: legacy, responsibility, family conflict, public trust, power imbalance, sacrifice, betrayal and the cost of superhero violence.

## Production order
1. Finish and verify the playable movement foundation: responsive ground traversal, flight acceleration/steering/altitude/boost/braking/landing and mobile controls.
2. Build a proper rigged original hero with animation states and combat reactions.
3. Replace the training-only loop with a small authored district containing one story mission, dialogue/cutscene beats, an enemy encounter, objective tracking and a save/reload path.
4. Prove a complete mini-arc from opening scene through mission climax and aftermath.
5. Expand the district, supporting cast, enemy variety, side content and persistent world state.
6. Scale into a multi-arc campaign only after the vertical slice is stable and measurable on target Android hardware.

## Acceptance criteria for a real story milestone
- The player can start, pause, resume and complete a mission.
- Objectives and mission state survive scene transitions and save/reload.
- Dialogue/cutscene events trigger in a deterministic authored order.
- Mission completion changes at least one persistent world or character state.
- QA covers success, failure/retry, interruption and save restoration.
- A recorded gameplay capture shows the mission being played; a passing headless test alone does not prove story quality.

## Mobile and visual target
Keep the comic-book 3D art direction: strong readable silhouettes, expressive poses, controlled toon/PBR shading, ink accents, bold colour scripting, cinematic framing and impactful but scalable effects. Profile on the actual target device before making performance claims.