"""Generate the original Helion hero asset for the Invincible project.

Run with:
  blender --background --python Art/Blender/generate_helion_hero.py

Outputs:
  Art/Generated/Helion_Hero.blend
  Art/Generated/Helion_Hero.fbx

This generator creates an original stylized-realistic superhero mesh, PBR
materials, a deform rig, two starter actions and a decimated LOD. The output
must still pass visual, deformation, topology and in-engine mobile QA.
"""
from pathlib import Path
import bpy
import math
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "Art" / "Generated"
OUTPUT.mkdir(parents=True, exist_ok=True)

def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.materials, bpy.data.armatures):
        for block in list(datablocks):
            if block.users == 0:
                datablocks.remove(block)

def make_material(name, color, metallic=0.0, roughness=0.45):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat

def ellipsoid(name, location, scale, material, rotation=(0.0, 0.0, 0.0), segments=48, rings=32):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rotation
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj

def add_bone(arm, name, head, tail, parent=None, connected=False):
    bone = arm.edit_bones.new(name)
    bone.head = head
    bone.tail = tail
    bone.parent = parent
    bone.use_connect = connected
    return bone

def build_rig():
    arm_data = bpy.data.armatures.new("Helion_Rig")
    arm_obj = bpy.data.objects.new("Helion_Rig", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")

    root = add_bone(arm_data, "root", (0, 0, 0.02), (0, 0, 0.82))
    pelvis = add_bone(arm_data, "pelvis", (0, 0, 0.82), (0, 0, 1.02), root)
    spine = add_bone(arm_data, "spine_01", (0, 0, 1.02), (0, 0, 1.22), pelvis)
    chest = add_bone(arm_data, "spine_02", (0, 0, 1.22), (0, 0, 1.48), spine)
    neck = add_bone(arm_data, "neck", (0, 0, 1.48), (0, 0, 1.64), chest)
    add_bone(arm_data, "head", (0, 0, 1.64), (0, 0, 1.94), neck)

    for side, sign in (("L", -1), ("R", 1)):
        clav = add_bone(arm_data, f"clavicle_{side}", (0, 0, 1.42), (sign * 0.34, 0, 1.42), chest)
        upper = add_bone(arm_data, f"upperarm_{side}", (sign * 0.34, 0, 1.42), (sign * 0.49, 0, 1.10), clav)
        lower = add_bone(arm_data, f"lowerarm_{side}", (sign * 0.49, 0, 1.10), (sign * 0.55, 0, 0.80), upper)
        add_bone(arm_data, f"hand_{side}", (sign * 0.55, 0, 0.80), (sign * 0.56, 0, 0.62), lower)
        thigh = add_bone(arm_data, f"thigh_{side}", (sign * 0.15, 0, 0.86), (sign * 0.16, 0, 0.49), pelvis)
        calf = add_bone(arm_data, f"calf_{side}", (sign * 0.16, 0, 0.49), (sign * 0.16, 0, 0.14), thigh)
        add_bone(arm_data, f"foot_{side}", (sign * 0.16, 0, 0.14), (sign * 0.16, -0.18, 0.08), calf)

    bpy.ops.object.mode_set(mode="OBJECT")
    arm_obj.show_in_front = True
    return arm_obj

def bind_hero_with_segment_weights(hero, rig):
    """Create deterministic, normalized skin weights from the rest-bone segments.

    The joined hero is made from separate sculpted forms. Automatic heat weights
    can fail on this topology, so use the nearest deform-bone segments instead
    of exporting an armature modifier with empty vertex groups.
    """
    # The mesh origin must match the armature origin so mesh and bone coordinates
    # are evaluated in the same rest space.
    bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.objects.active = hero
    hero.select_set(True)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")

    for group in list(hero.vertex_groups):
        hero.vertex_groups.remove(group)
    for modifier in list(hero.modifiers):
        if modifier.type == "ARMATURE":
            hero.modifiers.remove(modifier)

    deform_bones = [bone for bone in rig.data.bones if bone.use_deform and bone.name != "root"]
    if not deform_bones:
        raise RuntimeError("Helion rig has no deform bones")

    groups = {bone.name: hero.vertex_groups.new(name=bone.name) for bone in deform_bones}
    sigma = 0.22
    for vertex in hero.data.vertices:
        influences = []
        point = vertex.co
        for bone in deform_bones:
            start = bone.head_local
            end = bone.tail_local
            segment = end - start
            length_sq = segment.length_squared
            if length_sq > 1e-10:
                t = max(0.0, min(1.0, (point - start).dot(segment) / length_sq))
                closest = start + segment * t
            else:
                closest = start
            distance_sq = (point - closest).length_squared
            influences.append((distance_sq, bone.name))

        influences.sort(key=lambda item: item[0])
        selected = influences[:4]
        raw = [(name, math.exp(-distance_sq / (2.0 * sigma * sigma)))
               for distance_sq, name in selected]
        total = sum(weight for _, weight in raw)
        if total <= 1e-12:
            raise RuntimeError(f"Could not calculate skin weights for vertex {vertex.index}")
        for name, weight in raw:
            groups[name].add([vertex.index], weight / total, "REPLACE")

    # Validate complete, normalized skinning before export.
    for vertex in hero.data.vertices:
        total = sum(group.weight(vertex.index) for group in hero.vertex_groups
                    if any(item.group == group.index for item in vertex.groups))
        if not math.isfinite(total) or abs(total - 1.0) > 1e-4:
            raise RuntimeError(f"Invalid skin weight sum on vertex {vertex.index}: {total:.6f}")

    hero.parent = rig
    modifier = hero.modifiers.new("Helion_Armature", "ARMATURE")
    modifier.object = rig
    modifier.use_vertex_groups = True
    hero.matrix_parent_inverse = rig.matrix_world.inverted()
    print(f"HELION_SKIN_WEIGHTS=PASS vertices={len(hero.data.vertices)} groups={len(groups)}")


def make_animation(rig, name, frames):
    bpy.context.view_layer.objects.active = rig
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new(name=name)
    bpy.ops.object.mode_set(mode="POSE")
    for frame, poses in frames:
        bpy.context.scene.frame_set(frame)
        for bone_name, rotation in poses.items():
            bone = rig.pose.bones.get(bone_name)
            if bone:
                bone.rotation_mode = "XYZ"
                bone.rotation_euler = rotation
                bone.keyframe_insert(data_path="rotation_euler", frame=frame, group=bone_name)
    if rig.animation_data and rig.animation_data.action:
        rig.animation_data.action.name = name
    bpy.ops.object.mode_set(mode="OBJECT")

def main():
    clear_scene()
    navy = make_material("Suit | Midnight Navy", (0.018, 0.045, 0.105), 0.16, 0.48)
    blue = make_material("Suit | Cobalt Panels", (0.035, 0.19, 0.42), 0.18, 0.43)
    red = make_material("Accent | Signal Red", (0.58, 0.045, 0.065), 0.18, 0.38)
    graphite = make_material("Armour | Graphite", (0.055, 0.075, 0.10), 0.38, 0.42)
    skin = make_material("Skin | Warm Neutral", (0.42, 0.24, 0.17), 0.0, 0.52)
    dark = make_material("Hair | Carbon", (0.012, 0.016, 0.022), 0.0, 0.72)

    parts = []
    # Core anatomy and torso armour.
    parts += [ellipsoid("Pelvis", (0, 0, 0.86), (0.25, 0.17, 0.20), navy)]
    parts += [ellipsoid("Abdomen", (0, 0, 1.08), (0.235, 0.15, 0.255), navy)]
    parts += [ellipsoid("Chest", (0, 0, 1.34), (0.335, 0.19, 0.285), navy)]
    parts += [ellipsoid("Chest_Cobalt_Inset", (0, -0.194, 1.34), (0.205, 0.014, 0.165), blue)]
    parts += [ellipsoid("Upper_Chest_Armour", (0, -0.205, 1.48), (0.225, 0.018, 0.065), graphite)]
    parts += [ellipsoid("Neck", (0, 0, 1.57), (0.105, 0.105, 0.15), skin)]
    parts += [ellipsoid("Head", (0, -0.005, 1.78), (0.155, 0.15, 0.205), skin, segments=64, rings=48)]
    parts += [ellipsoid("Hair_Cap", (0, 0.005, 1.91), (0.16, 0.15, 0.095), dark)]
    parts += [ellipsoid("Jawline", (0, -0.075, 1.70), (0.118, 0.09, 0.085), skin)]

    # Facial landmarks: subtle eyes, brows, nose, ears and mouth make the hero readable
    # at gameplay distance without relying on a flat texture.
    eye_white = make_material("Face | Eye Ivory", (0.78, 0.83, 0.86), 0.0, 0.24)
    iris = make_material("Face | Deep Blue Iris", (0.018, 0.075, 0.14), 0.12, 0.22)
    mouth = make_material("Face | Mouth Shadow", (0.075, 0.025, 0.028), 0.0, 0.72)
    for side, s in (("L", -1), ("R", 1)):
        parts += [ellipsoid(f"Eye_{side}", (s*0.057, -0.139, 1.805), (0.032, 0.018, 0.019), eye_white, segments=32, rings=20)]
        parts += [ellipsoid(f"Iris_{side}", (s*0.057, -0.155, 1.804), (0.010, 0.006, 0.012), iris, segments=24, rings=16)]
        parts += [ellipsoid(f"Brow_{side}", (s*0.058, -0.139, 1.839), (0.039, 0.018, 0.010), dark, rotation=(0, 0, s*0.10), segments=24, rings=16)]
        parts += [ellipsoid(f"Ear_{side}", (s*0.151, -0.005, 1.765), (0.027, 0.045, 0.055), skin, segments=24, rings=16)]
    parts += [ellipsoid("Nose_Bridge", (0, -0.145, 1.765), (0.021, 0.027, 0.046), skin, segments=24, rings=16)]
    parts += [ellipsoid("Nose_Tip", (0, -0.164, 1.746), (0.028, 0.025, 0.018), skin, segments=24, rings=16)]
    parts += [ellipsoid("Mouth", (0, -0.151, 1.716), (0.040, 0.010, 0.006), mouth, segments=24, rings=12)]
    # Layered collar and forearm plates break up the single-piece toy silhouette.
    parts += [ellipsoid("Neck_Collar", (0, -0.015, 1.535), (0.145, 0.125, 0.055), graphite)]
    for side, s in (("L", -1), ("R", 1)):
        parts += [ellipsoid(f"Forearm_Armour_{side}", (s*0.525, -0.092, 0.965), (0.078, 0.035, 0.145), graphite, rotation=(0, s*0.10, 0))]
        parts += [ellipsoid(f"Glove_Cuff_{side}", (s*0.545, -0.012, 0.795), (0.112, 0.12, 0.035), blue)]

    # Original split-comet chest insignia, built as a raised two-part relief.
    parts += [ellipsoid("Crest_Left", (-0.035, -0.232, 1.39), (0.035, 0.014, 0.095), red, rotation=(0, -0.22, -0.18), segments=32, rings=20)]
    parts += [ellipsoid("Crest_Right", (0.045, -0.232, 1.34), (0.028, 0.014, 0.075), red, rotation=(0, 0.28, 0.18), segments=32, rings=20)]

    # Shoulder shells, arms, gauntlets and hands.
    for side, s in (("L", -1), ("R", 1)):
        parts += [ellipsoid(f"Shoulder_{side}", (s*0.37, 0, 1.42), (0.125, 0.145, 0.13), blue)]
        parts += [ellipsoid(f"UpperArm_{side}", (s*0.445, 0, 1.20), (0.105, 0.115, 0.225), navy, rotation=(0, s*0.10, 0))]
        parts += [ellipsoid(f"Forearm_{side}", (s*0.52, -0.005, 0.94), (0.105, 0.115, 0.205), navy, rotation=(0, s*0.08, 0))]
        parts += [ellipsoid(f"Gauntlet_{side}", (s*0.535, -0.015, 0.82), (0.11, 0.12, 0.09), graphite)]
        parts += [ellipsoid(f"Hand_{side}", (s*0.55, -0.005, 0.70), (0.085, 0.07, 0.11), skin)]

    # Legs, knee protection and boots.
    for side, s in (("L", -1), ("R", 1)):
        parts += [ellipsoid(f"Thigh_{side}", (s*0.15, 0, 0.58), (0.145, 0.155, 0.30), navy)]
        parts += [ellipsoid(f"Knee_{side}", (s*0.155, -0.012, 0.37), (0.12, 0.145, 0.105), graphite)]
        parts += [ellipsoid(f"Calf_{side}", (s*0.16, 0, 0.205), (0.11, 0.125, 0.20), blue)]
        parts += [ellipsoid(f"Boot_{side}", (s*0.16, -0.055, 0.075), (0.13, 0.22, 0.105), graphite)]
        parts += [ellipsoid(f"Boot_Accent_{side}", (s*0.16, -0.19, 0.105), (0.105, 0.025, 0.035), red)]

    # Belt and segmented waist details.
    parts += [ellipsoid("Utility_Belt", (0, -0.005, 0.91), (0.265, 0.18, 0.045), graphite)]
    parts += [ellipsoid("Belt_Core", (0, -0.185, 0.91), (0.055, 0.018, 0.045), red)]

    # Join the sculpted components into one weighted mesh while preserving material slots.
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    hero = bpy.context.object
    hero.name = "Helion_Hero_High"
    hero.data.name = "Helion_Hero_Mesh"
    for poly in hero.data.polygons:
        poly.use_smooth = True

    # Smart UVs are deliberately generated here; texture painting and authored maps remain a later art pass.
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(island_margin=0.012)
    bpy.ops.object.mode_set(mode="OBJECT")

    rig = build_rig()
    bind_hero_with_segment_weights(hero, rig)

    # A lightweight LOD is included for in-editor review; verify its deformation after import.
    lod = hero.copy()
    lod.data = hero.data.copy()
    lod.name = "Helion_Hero_LOD1"
    bpy.context.collection.objects.link(lod)
    decimate = lod.modifiers.new("LOD1_Decimate", "DECIMATE")
    decimate.ratio = 0.45
    lod.hide_render = True
    lod.hide_viewport = True

    make_animation(rig, "Helion_Idle", [
        (1, {"spine_01": (0.0, 0.0, 0.0), "spine_02": (0.0, 0.0, 0.0)}),
        (24, {"spine_01": (0.018, 0.0, 0.0), "spine_02": (-0.012, 0.0, 0.0)}),
        (48, {"spine_01": (0.0, 0.0, 0.0), "spine_02": (0.0, 0.0, 0.0)})
    ])
    make_animation(rig, "Helion_Flight", [
        (1, {"upperarm_L": (0.0, 0.0, -0.85), "upperarm_R": (0.0, 0.0, 0.85),
             "thigh_L": (0.15, 0.0, 0.0), "thigh_R": (0.15, 0.0, 0.0)}),
        (24, {"upperarm_L": (0.0, 0.0, -0.95), "upperarm_R": (0.0, 0.0, 0.95),
              "thigh_L": (0.12, 0.0, 0.0), "thigh_R": (0.12, 0.0, 0.0)})
    ])

    # Neutral studio setup for the first review render.
    bpy.ops.object.camera_add(location=(3.2, -5.8, 1.25))
    camera = bpy.context.object
    camera.name = "Hero_Review_Camera"
    direction = Vector((0, 0, 0.98)) - camera.location
    camera.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = 58
    bpy.context.scene.camera = camera

    for name, location, energy, size in (
        ("Key", (3.5, -4.0, 4.0), 950, 4.0),
        ("Fill", (-3.0, -2.0, 2.5), 500, 3.0),
        ("Rim", (0.5, 3.0, 3.5), 1200, 2.5)
    ):
        bpy.ops.object.light_add(type="AREA", location=location)
        light = bpy.context.object
        light.name = name
        light.data.energy = energy
        light.data.shape = "DISK"
        light.data.size = size
        light.rotation_euler = (Vector((0, 0, 1.0)) - light.location).to_track_quat("-Z", "Y").to_euler()

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1200
    scene.render.resolution_y = 1600
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(OUTPUT / "Helion_Hero_Review.png")

    # Render genuine multi-angle review images before export; these are asset QA,
    # not gameplay captures. Front/side/back views expose silhouette and proportion
    # defects that a single three-quarter render can hide.
    review_views = (
        ("Helion_Hero_Review.png", (0.0, -5.8, 1.05)),
        ("Helion_Hero_Review_Side.png", (5.8, 0.0, 1.05)),
        ("Helion_Hero_Review_Back.png", (0.0, 5.8, 1.05)),
    )
    for filename, camera_location in review_views:
        camera.location = camera_location
        direction = Vector((0, 0, 0.98)) - camera.location
        camera.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(OUTPUT / filename)
        bpy.ops.render.render(write_still=True)

    # Export only the high-detail mesh and armature. Keep the LOD and review rig in the .blend.
    bpy.ops.object.select_all(action="DESELECT")
    hero.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.fbx(
        filepath=str(OUTPUT / "Helion_Hero.fbx"),
        use_selection=True,
        apply_unit_scale=True,
        bake_space_transform=False,
        add_leaf_bones=False,
        use_armature_deform_only=True,
        mesh_smooth_type="FACE"
    )
    bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT / "Helion_Hero.blend"))
    print("HELION_HERO_GENERATION=COMPLETE")
    print("NOTE: Generated geometry, rig weights and animation quality require visual QA.")

if __name__ == "__main__":
    main()
