# Red Magic car material — Godot 4.8

This is the Godot-native replacement for the Blender `build_materials()` node setup.

## Files

- `redmagic_car.gdshader` — one spatial shader for paint, trim and pulsing light.
- `redmagic_car.tres` — ready-to-assign ShaderMaterial using that shader.

## Assign it

1. Open the Godot project and select the car's `MeshInstance3D`.
2. In the Inspector, expand **Geometry > Material Override** (or the relevant surface material slot).
3. Load `res://materials/redmagic_car.tres`.
4. The default material displays the crimson metallic paint. No Blender runtime or Python is needed.

## Mark trim and emissive parts

The shader optionally reads mesh vertex colours. In Blender, create a colour attribute on the car mesh and export it through glTF:

- Red channel: `0` = crimson paint, `1` = obsidian trim.
- Green channel: `0` = no glow, `1` = full emission.

Use intermediate values for soft blends. Enable `use_vertex_masks` on the ShaderMaterial in Godot after the vertex colours have been exported. Paint the red channel on trim faces and the green channel on light strips, badges, vents or other emissive geometry. For crisp boundaries, keep the values at 0 or 1 and ensure the mesh has suitable vertex splits.

If the mesh has no vertex-colour data, leave `use_vertex_masks` disabled: it safely renders the body paint without accidentally turning the whole mesh into trim or glow.

## Pulse and bloom

The glow pulses in-game using Godot's `TIME`, with a default two-second period and 15% minimum intensity. To see a soft halo around bright parts, enable **Glow** in the scene's `WorldEnvironment` environment. Emission remains visible without Glow; Glow adds the bloom halo.

## Important differences from Blender

- Blender's FACE-domain `RedMagic_Trim` attribute does not automatically become a Godot vertex-colour mask. Export the red/green vertex-colour channels described above.
- The cellular paint variation is a lightweight 2D UV approximation of the Blender Voronoi node, selected to be more suitable for mobile rendering.
- The shader uses Godot's real-time clock, so the emission pulse runs during gameplay without animation drivers.
