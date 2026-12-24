# Red Magic — Solaris-standard showcase (Godot 4.8 Mobile)

Open this folder directly in Godot 4.8 Stable. It is isolated from the main superhero game.

## Included stages

1. **Bodywork and silhouette:** faceted chassis, segmented wheel arches, layered side skirts, front splitter/canards, bonnet extractors, diffuser fences, spoiler, cockpit canopy, structural rails, LED blades and twin exhaust bezels.
2. **Mechanical assemblies:** four rotating five-spoke wheel overlays, titanium rim lips, rotor hats, centre-lock hubs, gold fasteners, rotor vents, fixed calipers, upper/lower control arms, damper cores and suspension pivots.
3. **Material system:** crimson metallic clearcoat, obsidian ceramic, carbon composite, dedicated low-gloss rubber, machined titanium, gold hardware, brake steel, tinted canopy glass and separate emissive elements.
4. **Showroom:** dark polished floor/plinth, machined rings, architectural halo, light pylons, ACES tonemapping, restrained glow, depth fog, one shadow-casting key, three non-shadow accent lights and one one-shot reflection probe.
5. **Animation and energy:** pulsing body emissives, spinning wheels, optional turntable, camera orbit/zoom, paired exhaust particle systems, sparks and visible exhaust cores.
6. **Mobile budget:** Godot 4.8 Mobile renderer, 2× MSAA, 12-segment tyres, batched body surfaces, MultiMesh wheel details, capped particle counts, one-shot reflections, no volumetric fog or screen-space reflections.

## Controls

- Drag with mouse or one finger to orbit.
- Mouse wheel or on-screen zoom controls to move closer/further away.
- **AUTO ROTATE** toggles the turntable.
- **BOOST / EXHAUST** or keyboard **B** triggers flames, particles and sparks.
- Keyboard **R** toggles turntable rotation.
- **RESET CAMERA** restores the hero three-quarter view.

## Validation

On launch, the scene asserts four wheel assemblies plus paired exhaust and spark systems, then logs:

`RED_MAGIC_SHOWCASE_READY=PASS|WHEELS=4|EXHAUST=2|SPARKS=2|RENDERER=MOBILE`

This structural check is not a visual or performance sign-off. Run the project in Godot 4.8 and review the render before treating it as visually approved or Fold 8 validated.
