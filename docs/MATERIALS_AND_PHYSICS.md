# HD Comic Materials and Flight Physics

## Original generated texture set
The six SVG source textures in `materials/textures/` are original, tileable 1024×1024 vector patterns generated for this project:
- Asphalt albedo and tangent-space normal map for roads and ground.
- Concrete albedo and tangent-space normal map for district architecture.
- Hero suit fabric albedo and tangent-space normal map for the original costume.
They are original procedural assets; no third-party licence dependency. They are imported by Godot and rasterized at their source dimensions. Materials use repeating UVs and mipmapped anisotropic filtering where supported.

## Flight model
- Horizontal thrust accelerates toward the requested velocity while preserving momentum during steering.
- Passive air drag slows released controls; dedicated brake input applies stronger deceleration.
- Boost raises the speed cap and thrust acceleration.
- Vertical thrust controls ascent/descent; active lift counters gravity during flight and increases with horizontal speed.
- Visual bank and pitch are applied to a dedicated visual root, leaving the capsule collision body upright.
- Collision response removes velocity into contacted planes while preserving tangential movement.
- Ground acceleration, ground deceleration and airborne steering are independently tuned.

## Validation boundaries
Godot CI validates parsing, scene startup and deterministic in-game checks. CI capture uses software rendering. Actual texture sharpness, Adreno driver behavior, sustained FPS, thermal throttling and physical collision feel still require testing on the target Android phone.
