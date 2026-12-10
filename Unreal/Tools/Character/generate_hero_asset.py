"""Generate an original, rigged first-pass hero FBX using Blender 4.x.

Run:
  blender --background --factory-startup --python Unreal/Tools/Character/generate_hero_asset.py

Output: Unreal/Content/Characters/InvincibleHero/InvincibleHero.fbx
This is a high-density base mesh, not a final sculpt. Validate deformation and
materials in UE 5.8 before using it as the production hero.
"""
from pathlib import Path
import bpy

OUT = Path(__file__).resolve().parents[2] / "Content/Characters/InvincibleHero/InvincibleHero.fbx"
TRIANGLE_TARGET = 72000
PARTS = [
    ("pelvis", (0,0,.98), (.23,.15,.17), "dark"),
    ("spine_01", (0,0,1.20), (.20,.14,.24), "dark"),
    ("spine_02", (0,0,1.43), (.28,.17,.23), "blue"),
    ("neck_01", (0,0,1.60), (.085,.085,.10), "skin"),
    ("head", (0,0,1.77), (.135,.13,.17), "skin"),
    ("head", (0,-.12,1.80), (.025,.018,.014), "glow"),
    ("head", (.052,-.12,1.80), (.025,.018,.014), "glow"),
    ("clavicle_l", (.245,0,1.50), (.14,.15,.14), "blue"),
    ("upperarm_l", (.31,0,1.38), (.105,.11,.19), "dark"),
    ("lowerarm_l", (.43,0,1.14), (.09,.095,.17), "blue"),
    ("hand_l", (.49,0,.99), (.085,.09,.10), "dark"),
    ("clavicle_r", (-.245,0,1.50), (.14,.15,.14), "blue"),
    ("upperarm_r", (-.31,0,1.38), (.105,.11,.19), "dark"),
    ("lowerarm_r", (-.43,0,1.14), (.09,.095,.17), "blue"),
    ("hand_r", (-.49,0,.99), (.085,.09,.10), "dark"),
    ("thigh_l", (.14,0,.77), (.125,.13,.245), "dark"),
    ("calf_l", (.14,0,.36), (.105,.115,.20), "blue"),
    ("foot_l", (.14,.075,.12), (.12,.205,.105), "dark"),
    ("thigh_r", (-.14,0,.77), (.125,.13,.245), "dark"),
    ("calf_r", (-.14,0,.36), (.105,.115,.20), "blue"),
    ("foot_r", (-.14,.075,.12), (.12,.205,.105), "dark"),
    ("spine_02", (0,-.16,1.43), (.09,.018,.11), "glow"),
    ("pelvis", (0,-.14,1.02), (.205,.025,.045), "glow"),
]
BONES = {
 "root":((0,0,.92),(0,0,1.0),None),
 "pelvis":((0,0,.88),(0,0,1.08),"root"),
 "spine_01":((0,0,1.02),(0,0,1.30),"pelvis"),
 "spine_02":((0,0,1.30),(0,0,1.55),"spine_01"),
 "neck_01":((0,0,1.55),(0,0,1.67),"spine_02"),
 "head":((0,0,1.64),(0,0,1.88),"neck_01"),
 "clavicle_l":((.04,0,1.52),(.20,0,1.51),"spine_02"),
 "upperarm_l":((.20,0,1.51),(.39,0,1.27),"clavicle_l"),
 "lowerarm_l":((.39,0,1.27),(.48,0,1.04),"upperarm_l"),
 "hand_l":((.48,0,1.04),(.50,0,.94),"lowerarm_l"),
 "clavicle_r":((-.04,0,1.52),(-.20,0,1.51),"spine_02"),
 "upperarm_r":((-.20,0,1.51),(-.39,0,1.27),"clavicle_r"),
 "lowerarm_r":((-.39,0,1.27),(-.48,0,1.04),"upperarm_r"),
 "hand_r":((-.48,0,1.04),(-.50,0,.94),"lowerarm_r"),
 "thigh_l":((.12,0,.98),(.14,0,.57),"pelvis"),
 "calf_l":((.14,0,.57),(.14,0,.16),"thigh_l"),
 "foot_l":((.14,0,.16),(.14,.17,.08),"calf_l"),
 "thigh_r":((-.12,0,.98),(-.14,0,.57),"pelvis"),
 "calf_r":((-.14,0,.57),(-.14,0,.16),"thigh_r"),
 "foot_r":((-.14,0,.16),(-.14,.17,.08),"calf_r"),
}

def material(name, color, metal, rough):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1)
    m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*color,1)
    p.inputs["Metallic"].default_value=metal
    p.inputs["Roughness"].default_value=rough
    return m

def create_animation_actions(rig):
    """Create importable baseline loops/poses; these are blockout actions, not mocap."""
    rig.animation_data_create()
    poses = {
        "AN_Invincible_Idle": {
            1: {}, 12: {"spine_02": (0.025, 0.0, 0.0)}, 24: {},
        },
        "AN_Invincible_Flight": {
            1: {"spine_02": (0.10, 0.0, 0.0), "upperarm_l": (0.0, 0.0, -0.32),
                "upperarm_r": (0.0, 0.0, 0.32), "lowerarm_l": (0.0, 0.0, -0.16),
                "lowerarm_r": (0.0, 0.0, 0.16)},
            12: {"spine_02": (0.08, 0.0, 0.0), "upperarm_l": (0.0, 0.0, -0.38),
                 "upperarm_r": (0.0, 0.0, 0.38)},
            24: {"spine_02": (0.10, 0.0, 0.0), "upperarm_l": (0.0, 0.0, -0.32),
                 "upperarm_r": (0.0, 0.0, 0.32), "lowerarm_l": (0.0, 0.0, -0.16),
                 "lowerarm_r": (0.0, 0.0, 0.16)},
        },
        "AN_Invincible_CombatGuard": {
            1: {"spine_02": (0.0, 0.0, 0.0), "upperarm_l": (0.0, 0.0, -0.62),
                "upperarm_r": (0.0, 0.0, 0.62), "lowerarm_l": (0.0, 0.0, -0.85),
                "lowerarm_r": (0.0, 0.0, 0.85)},
            8: {"spine_02": (0.0, 0.04, 0.0), "upperarm_l": (0.0, 0.0, -0.70),
                "upperarm_r": (0.0, 0.0, 0.70)},
            16: {"spine_02": (0.0, -0.04, 0.0), "upperarm_l": (0.0, 0.0, -0.58),
                 "upperarm_r": (0.0, 0.0, 0.58)},
            24: {"spine_02": (0.0, 0.0, 0.0), "upperarm_l": (0.0, 0.0, -0.62),
                 "upperarm_r": (0.0, 0.0, 0.62), "lowerarm_l": (0.0, 0.0, -0.85),
                 "lowerarm_r": (0.0, 0.0, 0.85)},
        },
    }
    for action_name, frames in poses.items():
        action = bpy.data.actions.new(action_name)
        rig.animation_data.action = action
        for frame, rotations in frames.items():
            for bone in rig.pose.bones:
                bone.rotation_mode = "XYZ"
                bone.rotation_euler = rotations.get(bone.name, (0.0, 0.0, 0.0))
                bone.keyframe_insert(data_path="rotation_euler", frame=frame, group=bone.name)
        action["AssetStatus"] = "FIRST_PASS_BLOCKOUT_ANIMATION"
        action["ReviewRequired"] = "Retarget/refine timing, joint deformation and flight silhouette in UE5.8."
    rig.animation_data.action = bpy.data.actions.get("AN_Invincible_Idle")
    rig["AnimationActions"] = "AN_Invincible_Idle;AN_Invincible_Flight;AN_Invincible_CombatGuard"


def assign_blended_skin_weights(mesh, rig):
    """Assign normalized spatial influences from the nearest deform-bone segments."""
    bone_segments = []
    for bone in rig.data.bones:
        if bone.use_deform:
            head = rig.matrix_world @ bone.head_local
            tail = rig.matrix_world @ bone.tail_local
            segment = tail - head
            length_sq = max(segment.length_squared, 1.0e-8)
            bone_segments.append((bone.name, head, segment, length_sq))

    groups = {}
    for group in list(mesh.vertex_groups):
        mesh.vertex_groups.remove(group)
    for name, _, _, _ in bone_segments:
        groups[name] = mesh.vertex_groups.new(name=name)

    def distance_to_segment(point, head, segment, length_sq):
        alpha = max(0.0, min(1.0, (point - head).dot(segment) / length_sq))
        return (point - (head + segment * alpha)).length

    max_influences = 4
    influence_radius = 0.34
    for vertex in mesh.data.vertices:
        point = mesh.matrix_world @ vertex.co
        candidates = [
            (distance_to_segment(point, head, segment, length_sq), name)
            for name, head, segment, length_sq in bone_segments
        ]
        nearby = [item for item in candidates if item[0] <= influence_radius]
        selected = sorted(nearby or candidates, key=lambda item: item[0])[:max_influences]
        raw = [(name, 1.0 / max(distance, 0.035) ** 2)
               for distance, name in selected]
        total = sum(weight for _, weight in raw)
        for name, weight in raw:
            groups[name].add([vertex.index], weight / total, "REPLACE")


def main():
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
    mats={
      "dark":material("MAT_Hero_DeepNavy",(.012,.025,.065),.32,.30),
      "blue":material("MAT_Hero_Cobalt",(.018,.12,.42),.28,.27),
      "glow":material("MAT_Hero_Azure",(.015,.42,.95),.20,.23),
      "skin":material("MAT_Hero_SkinBase",(.38,.19,.13),0,.42),
    }
    objects=[]
    for i,(bone,loc,scale,mat) in enumerate(PARTS):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=24,radius=1,location=loc)
        o=bpy.context.object; o.name="HeroPart_{:02d}".format(i)
        o.scale=scale; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        o.data.materials.append(mats[mat])
        vg=o.vertex_groups.new(name=bone); vg.add(list(range(len(o.data.vertices))),1.0,"REPLACE")
        sub=o.modifiers.new("SurfaceDensity","SUBSURF"); sub.levels=1; sub.render_levels=1
        bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier=sub.name)
        objects.append(o)
    arm=bpy.data.armatures.new("SK_InvincibleHero_Skeleton")
    rig=bpy.data.objects.new("SK_InvincibleHero_Rig",arm); bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig; rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for name,(head,tail,parent) in BONES.items():
        b=arm.edit_bones.new(name); b.head=head; b.tail=tail
        if parent: b.parent=arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT"); rig.show_in_front=True
    create_animation_actions(rig)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects: o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]; bpy.ops.object.join()
    mesh=bpy.context.object; mesh.name="SK_InvincibleHero_Body"
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris(quad_method="BEAUTY",ngon_method="BEAUTY")
    bpy.ops.object.mode_set(mode="OBJECT")
    tri=sum(len(p.vertices)-2 for p in mesh.data.polygons)
    if tri>TRIANGLE_TARGET:
        dec=mesh.modifiers.new("TriangleBudget","DECIMATE")
        dec.ratio=TRIANGLE_TARGET/float(tri)
        bpy.ops.object.modifier_apply(modifier=dec.name)
    tri=sum(len(p.vertices)-2 for p in mesh.data.polygons)
    assign_blended_skin_weights(mesh, rig)
    mod=mesh.modifiers.new("Armature_Deform","ARMATURE"); mod.object=rig
    mesh.parent=rig
    mesh["TriangleCount"]=tri; mesh["TriangleTarget"]=TRIANGLE_TARGET
    mesh["AssetStatus"]="FIRST_PASS_RIGGED_BASE_NOT_FINAL_SCULPT"
    mesh["SkinWeightMethod"]="TOP_4_BONE_SEGMENT_DISTANCE_NORMALIZED"
    mesh["ReviewRequired"]="Validate silhouette, topology, blended skin weights, joint deformation and materials in UE5.8."
    OUT.parent.mkdir(parents=True,exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT"); rig.select_set(True); mesh.select_set(True)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.export_scene.fbx(filepath=str(OUT),use_selection=True,
      object_types={"ARMATURE","MESH"},apply_unit_scale=True,global_scale=100.0,
      add_leaf_bones=False,use_armature_deform_only=True,mesh_smooth_type="FACE",
      axis_forward="-Y",axis_up="Z",use_mesh_modifiers=True,
      bake_anim=True,bake_anim_use_all_actions=True,bake_anim_use_nla_strips=False,
      bake_anim_force_startend_keying=True,bake_anim_step=1.0,bake_anim_simplify_factor=0.0)
    print("INVINCIBLE_HERO_FBX={}".format(OUT))
    print("TRIANGLES={}".format(tri))
    print("BONES={}".format(len(BONES)))
    print("ANIMATIONS=Idle,Flight,CombatGuard")
    print("STATUS=FIRST_PASS_REQUIRES_UNREAL_REVIEW")

if __name__=="__main__": main()
