"""Red Magic Blender material builder (Blender 4.3).

Run this file from Blender's Text Editor or import build_materials() from it.
The returned materials are [base paint/trim, emission]. The mesh attribute named
TRIM_LAYER_NAME is a FACE-domain float mask: 0 = crimson paint, 1 = obsidian trim.
"""

import bpy
from math import sin


# ---------------------------------------------------------------------------
# Artist controls
# ---------------------------------------------------------------------------
CRIMSON_HEX = "#B5122B"
OBSIDIAN_HEX = "#10131B"
EMISSION_HEX = "#FF173D"
EMISSION_CORE_HEX = "#FFB6C5"

TRIM_LAYER_NAME = "RedMagic_Trim"
FACET_VARIATION_SCALE = 38.0

COAT_WEIGHT = 0.32
COAT_ROUGHNESS = 0.18
PAINT_ROUGHNESS = 0.24
TRIM_ROUGHNESS = 0.31
PAINT_METALLIC = 0.72
TRIM_METALLIC = 0.58

EMISSION_STRENGTH = 4.0
EMISSION_STRENGTH_TWEAK = 1.5
PULSE_PERIOD = 2.0
PULSE_MINIMUM = 0.15


def hex_to_linear(hex_color: str) -> tuple[float, float, float, float]:
    """Convert an sRGB hex colour to Blender's linear RGBA colour space."""
    value = hex_color.strip().lstrip("#")
    if len(value) != 6:
        raise ValueError(f"Expected a six-digit hex colour, got {hex_color!r}")

    rgb = [int(value[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    linear = [
        channel / 12.92 if channel <= 0.04045
        else ((channel + 0.055) / 1.055) ** 2.4
        for channel in rgb
    ]
    return (linear[0], linear[1], linear[2], 1.0)


def get_mix_sockets(node: bpy.types.ShaderNodeMix, socket_type: str):
    """Return Factor, A, B and Result sockets for Blender 4.3 ShaderNodeMix."""
    socket_type = {"VALUE": "FLOAT"}.get(socket_type, socket_type)
    node.data_type = socket_type
    factor = node.inputs.get("Factor")
    socket_a = node.inputs.get("A")
    socket_b = node.inputs.get("B")
    result = node.outputs.get("Result")
    if any(socket is None for socket in (factor, socket_a, socket_b, result)):
        raise RuntimeError(
            f"Blender ShaderNodeMix is missing {socket_type} sockets. "
            "This script targets Blender 4.3."
        )
    return factor, socket_a, socket_b, result


def build_materials() -> list[bpy.types.Material]:
    mat_base = bpy.data.materials.get("Mat_RedMagic_Base")
    if mat_base is None:
        mat_base = bpy.data.materials.new("Mat_RedMagic_Base")
    mat_base.use_nodes = True
    nt = mat_base.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (650, 0)

    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (350, 0)
    bsdf.inputs["Specular IOR Level"].default_value = 0.65
    bsdf.inputs["Coat Weight"].default_value = COAT_WEIGHT
    bsdf.inputs["Coat Roughness"].default_value = COAT_ROUGHNESS

    attr = nt.nodes.new("ShaderNodeAttribute")
    attr.location = (-560, 120)
    attr.attribute_type = "GEOMETRY"
    attr.attribute_name = TRIM_LAYER_NAME

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-780, -180)

    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.location = (-560, -180)
    vor.feature = "F1"
    vor.inputs["Scale"].default_value = FACET_VARIATION_SCALE
    nt.links.new(tex_coord.outputs["Object"], vor.inputs["Vector"])

    crim_lin = hex_to_linear(CRIMSON_HEX)
    crim_dark = (
        crim_lin[0] * 0.68,
        crim_lin[1] * 0.68,
        crim_lin[2] * 0.72,
        1.0,
    )

    mix_paint = nt.nodes.new("ShaderNodeMix")
    mix_paint.data_type = "RGBA"
    mix_paint.location = (-280, -40)
    p_fac, p_a, p_b, p_res = get_mix_sockets(mix_paint, "RGBA")
    p_a.default_value = crim_lin
    p_b.default_value = crim_dark
    nt.links.new(vor.outputs["Distance"], p_fac)

    mix_col = nt.nodes.new("ShaderNodeMix")
    mix_col.data_type = "RGBA"
    mix_col.location = (30, 180)
    c_fac, c_a, c_b, c_res = get_mix_sockets(mix_col, "RGBA")
    c_b.default_value = hex_to_linear(OBSIDIAN_HEX)
    nt.links.new(attr.outputs["Fac"], c_fac)
    nt.links.new(p_res, c_a)
    nt.links.new(c_res, bsdf.inputs["Base Color"])

    mix_rough = nt.nodes.new("ShaderNodeMix")
    mix_rough.data_type = "FLOAT"
    mix_rough.location = (30, -20)
    r_fac, r_a, r_b, r_res = get_mix_sockets(mix_rough, "VALUE")
    r_a.default_value = PAINT_ROUGHNESS
    r_b.default_value = TRIM_ROUGHNESS
    nt.links.new(attr.outputs["Fac"], r_fac)
    nt.links.new(r_res, bsdf.inputs["Roughness"])

    mix_metal = nt.nodes.new("ShaderNodeMix")
    mix_metal.data_type = "FLOAT"
    mix_metal.location = (30, -220)
    m_fac, m_a, m_b, m_res = get_mix_sockets(mix_metal, "VALUE")
    m_a.default_value = PAINT_METALLIC
    m_b.default_value = TRIM_METALLIC
    nt.links.new(attr.outputs["Fac"], m_fac)
    nt.links.new(m_res, bsdf.inputs["Metallic"])

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # Red Magic emission
    mat_emit = bpy.data.materials.get("Mat_RedMagic_Emission")
    if mat_emit is None:
        mat_emit = bpy.data.materials.new("Mat_RedMagic_Emission")
    mat_emit.use_nodes = True
    ent = mat_emit.node_tree
    if ent.animation_data is not None:
        ent.animation_data_clear()
    ent.nodes.clear()

    e_out = ent.nodes.new("ShaderNodeOutputMaterial")
    e_out.location = (560, 0)

    e_bsdf = ent.nodes.new("ShaderNodeBsdfPrincipled")
    e_bsdf.location = (260, 0)
    e_bsdf.inputs["Roughness"].default_value = 0.12
    e_bsdf.inputs["Metallic"].default_value = 0.05

    emission_strength = e_bsdf.inputs["Emission Strength"]
    emission_strength.default_value = EMISSION_STRENGTH * EMISSION_STRENGTH_TWEAK

    pulse_drv = emission_strength.driver_add("default_value").driver
    pulse_drv.type = "SCRIPTED"
    for vname, data_path in (("fps", "render.fps"), ("fps_base", "render.fps_base")):
        var = pulse_drv.variables.new()
        var.name = vname
        var.type = "SINGLE_PROP"
        var.targets[0].id_type = "SCENE"
        var.targets[0].id = bpy.context.scene
        var.targets[0].data_path = data_path

    safe_period = max(PULSE_PERIOD, 0.01)
    pulse_drv.expression = (
        f"{EMISSION_STRENGTH} * {EMISSION_STRENGTH_TWEAK} * "
        f"({PULSE_MINIMUM} + (1.0 - {PULSE_MINIMUM}) * "
        f"(0.5 + 0.5 * sin(frame * 6.28318530718 / "
        f"({safe_period} * fps / fps_base))))"
    )

    e_coord = ent.nodes.new("ShaderNodeTexCoord")
    e_coord.location = (-520, -40)

    e_noise = ent.nodes.new("ShaderNodeTexNoise")
    e_noise.location = (-300, -40)
    e_noise.inputs["Scale"].default_value = 7.5
    e_noise.inputs["Detail"].default_value = 2.0
    ent.links.new(e_coord.outputs["Object"], e_noise.inputs["Vector"])

    e_mix = ent.nodes.new("ShaderNodeMix")
    e_mix.data_type = "RGBA"
    e_mix.location = (-40, 40)
    ef, ea, eb, eres = get_mix_sockets(e_mix, "RGBA")
    ea.default_value = hex_to_linear(EMISSION_HEX)
    eb.default_value = hex_to_linear(EMISSION_CORE_HEX)
    ent.links.new(e_noise.outputs["Fac"], ef)

    ent.links.new(eres, e_bsdf.inputs["Base Color"])
    ent.links.new(eres, e_bsdf.inputs["Emission Color"])
    ent.links.new(e_bsdf.outputs["BSDF"], e_out.inputs["Surface"])

    return [mat_base, mat_emit]


def install_on_active_mesh() -> list[bpy.types.Material]:
    """Build both materials and add them to the active mesh's material slots."""
    obj = bpy.context.object
    if obj is None or obj.type != "MESH":
        raise RuntimeError("Select the Red Magic car mesh before running this script.")

    materials = build_materials()
    for material in materials:
        if material.name not in obj.data.materials:
            obj.data.materials.append(material)

    # Create a zeroed FACE mask if the mesh does not yet have one.
    # Set selected face values to 1.0 in the mesh's Attributes panel for trim.
    mesh = obj.data
    if mesh.attributes.get(TRIM_LAYER_NAME) is None:
        mask = mesh.attributes.new(
            name=TRIM_LAYER_NAME,
            type="FLOAT",
            domain="FACE",
        )
        for item in mask.data:
            item.value = 0.0

    return materials


if __name__ == "__main__":
    install_on_active_mesh()
    print("Red Magic materials installed on the active mesh.")
