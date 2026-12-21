"""Data-only procedural Blender asset generator for Invincible."""
import argparse, json, math, re, sys
from pathlib import Path
import bpy
from mathutils import Vector

KINDS = {"city_building", "rooftop_unit", "streetlamp", "sci_fi_terminal", "armor_piece"}

def args():
    raw = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--spec", required=True)
    p.add_argument("--output-dir", required=True)
    return p.parse_args(raw)

def read_spec(path):
    d = json.loads(Path(path).read_text(encoding="utf-8"))
    if not isinstance(d, dict) or d.get("asset_type") not in KINDS:
        raise ValueError("asset_type must be one of: " + ", ".join(sorted(KINDS)))
    detail = str(d.get("detail", "standard")).lower()
    if detail not in ("standard", "high"):
        raise ValueError("detail must be standard or high")
    name = str(d.get("name", "Invincible Asset")).strip()[:80]
    desc = str(d.get("description", "")).strip()[:500] or "Original game asset."
    if not name:
        raise ValueError("name cannot be empty")
    slug = re.sub(r"[^A-Za-z0-9_-]+", "_", name).strip("_")[:56].lower() or "invincible_asset"
    return {"asset_type": d["asset_type"], "detail": detail, "name": name, "description": desc, "slug": slug}

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

def accent(spec):
    text = (spec["name"] + " " + spec["description"]).lower()
    for keys, colour in [
        (("blue", "cyan", "ice"), (.025,.28,.62)), (("red","crimson"), (.62,.035,.045)),
        (("green","emerald"), (.035,.38,.16)), (("gold","yellow","brass"), (.72,.38,.055)),
        (("purple","violet"), (.28,.075,.52)), (("white","silver"), (.58,.66,.72)),
        (("orange","amber"), (.78,.19,.025))
    ]:
        if any(k in text for k in keys):
            return colour
    return (.025,.34,.58)

def material(name, colour, metal=0, rough=.45, glow=False):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*colour,1)
    m.use_nodes = True
    s = m.node_tree.nodes.get("Principled BSDF")
    s.inputs["Base Color"].default_value = (*colour,1)
    s.inputs["Metallic"].default_value = metal
    s.inputs["Roughness"].default_value = rough
    if glow:
        key = "Emission Color" if "Emission Color" in s.inputs else "Emission"
        s.inputs[key].default_value = (*colour,1)
        s.inputs["Emission Strength"].default_value = 1.8
    return m

def box(name, pos, size, mat, bevel=.025, rot=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    o = bpy.context.object
    o.name, o.dimensions = name, size
    if rot is not None:
        o.rotation_euler = rot
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(mat)
    if bevel:
        b = o.modifiers.new("Machined edge radii", "BEVEL")
        b.width, b.segments = min(bevel, min(size)*.18), 2
        o.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return o

def cyl(name, pos, radius, depth, mat, vertices=32, rot=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=pos)
    o = bpy.context.object
    o.name = name
    if rot is not None:
        o.rotation_euler = rot
    o.data.materials.append(mat)
    b = o.modifiers.new("Soft edges", "BEVEL")
    b.width, b.segments = min(radius*.08, depth*.15), 2
    o.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return o

def sphere(name, pos, size, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, location=pos)
    o = bpy.context.object
    o.name, o.scale = name, size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(mat)
    for p in o.data.polygons:
        p.use_smooth = True
    return o

def torus(name, pos, major, minor, mat):
    bpy.ops.mesh.primitive_torus_add(major_segments=32, minor_segments=10, location=pos,
                                    major_radius=major, minor_radius=minor)
    o = bpy.context.object
    o.name = name
    o.data.materials.append(mat)
    for p in o.data.polygons:
        p.use_smooth = True
    return o

def building(spec,m):
    shell,dark,glass,acc,metal=m
    floors,cols=(11,4) if spec["detail"]=="high" else (7,3)
    w,d,h=7.0,6.0,2.2+floors*2.15
    out=[box("Tower podium",(0,0,1.1),(9.2,8.2,2.2),metal,.1),
         box("Main tower shell",(0,0,h/2+2.2),(w,d,h),shell,.08),
         box("Roof crown",(0,0,h+2.35),(w+.35,d+.35,.45),metal,.06)]
    fh=h/floors
    for f in range(floors):
        z=2.2+f*fh+fh*.53
        for side in (-1,1):
            y,x=side*(d/2+.035),side*(w/2+.035)
            for c in range(cols):
                xp=(c-(cols-1)/2)*w/cols
                yp=(c-(cols-1)/2)*d/cols
                out.append(box("Front window",(xp,y,z),(w/cols*.72,.045,fh*.62),glass,.012))
                out.append(box("Side window",(x,yp,z),(.045,d/cols*.72,fh*.62),glass,.012))
            bz=2.2+(f+1)*fh
            out.append(box("Front accent reveal",(0,y,bz),(w+.12,.09,.07),acc,.01))
            out.append(box("Side accent reveal",(x,0,bz),(.09,d+.12,.07),acc,.01))
    for x in (-w/2+.13,w/2-.13):
        out.append(box("Vertical facade fin",(x,-d/2-.08,h/2+2.2),(.12,.16,h),metal,.025))
    out.append(box("Roof equipment",(.8,.5,h+2.95),(1.8,1.6,.75),metal,.06))
    return out

def rooftop(spec,m):
    shell,dark,glass,acc,metal=m
    high=spec["detail"]=="high"
    out=[box("HVAC chassis",(0,0,.82),(3.2,2.1,1.55),shell,.12),
         box("Mounting rail",(0,0,.12),(3.45,2.28,.18),metal,.04),
         box("Service panel",(0,-1.075,.78),(1.15,.035,.82),metal,.035),
         box("Service panel inset",(0,-1.1,.82),(.78,.025,.47),dark,.015)]
    n=3 if high else 2
    for i in range(n):
        x=(i-(n-1)/2)*.92
        out += [cyl("Fan shroud",(x,.1,1.62),.38,.09,metal,40),
                torus("Fan safety ring",(x,.1,1.675),.31,.025,acc),
                cyl("Fan hub",(x,.1,1.695),.075,.08,dark,24)]
        blades=5 if high else 4
        for b in range(blades):
            a=b*2*math.pi/blades
            out.append(box("Fan impeller blade",(x+math.cos(a)*.19,.1+math.sin(a)*.19,1.69),
                           (.28,.075,.035),dark,.018,(0,0,a+.38)))
    rows=9 if high else 6
    for r in range(rows):
        out.append(box("Side ventilation louvre",(1.615,-.70+r*1.4/max(rows-1,1),.78),
                       (.035,.11,.035),dark,.005))
    for x in (-1.25,1.25):
        for y in (-.78,.78):
            out.append(box("Anti-vibration foot",(x,y,.07),(.24,.22,.14),dark,.025))
    out.append(box("Status indicator",(.42,-1.125,.42),(.12,.025,.08),acc,.015))
    return out

def lamp(spec,m):
    shell,dark,glass,acc,metal=m
    out=[cyl("Lamp base",(0,0,.1),.34,.2,metal,48),
         cyl("Lamp mast",(0,0,2.55),.075,4.9,shell,24),
         box("Outreach arm",(.53,0,4.92),(1.15,.1,.1),metal,.045),
         box("Luminaire housing",(1.02,0,4.78),(.72,.34,.18),shell,.07),
         box("LED diffuser",(1.02,-.01,4.675),(.54,.24,.035),acc,.025),
         box("Inspection hatch",(0,-.085,1.05),(.13,.025,.3),dark,.01)]
    for i in range(4):
        a=i*math.pi/2
        out.append(cyl("Anchor bolt",(math.cos(a)*.23,math.sin(a)*.23,.22),.035,.035,dark,12))
    if spec["detail"]=="high":
        out += [box("Mast collar",(0,0,4.55),(.19,.19,.16),metal,.035),
                box("Luminaire cap",(1.39,0,4.78),(.08,.34,.18),dark,.025)]
    return out

def terminal(spec,m):
    shell,dark,glass,acc,metal=m
    out=[box("Terminal pedestal",(0,0,.9),(1.35,.95,1.8),shell,.12),
         box("Terminal foot",(0,0,.1),(1.55,1.1,.2),metal,.06),
         box("Display bezel",(0,-.5,1.62),(1.05,.1,.72),metal,.055),
         box("Display glass",(0,-.558,1.62),(.87,.025,.53),glass,.025),
         box("Status strip",(0,-.57,1.2),(.65,.025,.055),acc,.012)]
    n=5 if spec["detail"]=="high" else 3
    for i in range(n):
        x=(i-(n-1)/2)*.18
        out.append(cyl("Control button",(x,-.565,.92),.045,.04,acc,20,(math.radians(90),0,0)))
    for side in (-1,1):
        out.append(box("Side vent",(side*.685,0,1.05),(.035,.52,.48),dark,.01))
    if spec["detail"]=="high":
        out += [cyl("Signal antenna",(.43,.2,2.15),.025,.62,metal,16),
                sphere("Antenna indicator",(.43,.2,2.48),(.07,.07,.07),acc),
                box("Rear access panel",(0,.49,1),(.72,.025,.62),metal,.025)]
    return out

def armour(spec,m):
    shell,dark,glass,acc,metal=m
    out=[sphere("Armour outer shell",(0,0,.18),(1.05,.78,.48),shell),
         sphere("Armour underlayer",(0,.08,-.14),(.88,.68,.3),dark),
         box("Centre ridge",(0,-.65,.23),(.16,.1,.54),metal,.045),
         box("Insignia plate",(0,-.7,.1),(.44,.055,.26),acc,.05)]
    for side in (-1,1):
        out += [sphere("Armour side panel",(side*.68,-.1,.1),(.34,.6,.22),metal),
                box("Armour seam",(side*.72,-.56,.13),(.035,.04,.3),acc,.012)]
    if spec["detail"]=="high":
        for side in (-1,1):
            for row in range(3):
                out.append(cyl("Armour fastener",(side*(.72+row*.035),-.575,-.1+row*.12),
                               .028,.035,dark,16,(math.radians(90),0,0)))
        out.append(box("Raised brow",(0,-.61,.48),(.8,.09,.08),metal,.035))
    return out

def prepare_scene(spec,objects,out_dir):
    root=bpy.data.objects.new("ROOT_"+spec["slug"],None)
    bpy.context.collection.objects.link(root)
    root.empty_display_type="PLAIN_AXES"
    root["asset_name"],root["asset_type"]=spec["name"],spec["asset_type"]
    root["asset_description"]=spec["description"]
    for obj in objects:
        obj.parent=root
    largest=max(max(obj.dimensions) for obj in objects)
    distance=max(9.0,largest*2.05)
    bpy.ops.object.camera_add(location=(distance,-distance,distance*.78))
    cam=bpy.context.object
    cam.name="Preview camera"
    cam.rotation_euler=(Vector((0,0,largest*.3))-cam.location).to_track_quat("-Z","Y").to_euler()
    cam.data.lens=52
    bpy.context.scene.camera=cam
    for name,pos,power,colour in [
        ("Soft key",(distance*.1,-distance*.8,distance),1800,(1,1,1)),
        ("Cool rim",(-distance*.8,distance*.2,distance*.55),1100,(.55,.72,1))
    ]:
        bpy.ops.object.light_add(type="AREA",location=pos)
        light=bpy.context.object
        light.name=name
        light.data.energy,light.data.color,light.data.size=power,colour,distance*.7
        light.rotation_euler=(Vector((0,0,largest*.25))-light.location).to_track_quat("-Z","Y").to_euler()
    scene=bpy.context.scene
    scene.render.engine="BLENDER_EEVEE_NEXT" if bpy.app.version >= (4,2,0) else "BLENDER_EEVEE"
    scene.render.resolution_x=scene.render.resolution_y=1024
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format="PNG"
    scene.view_settings.view_transform="AgX"
    if scene.world is None:
        scene.world=bpy.data.worlds.new("Asset Studio World")
    scene.world.use_nodes=True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value=(.035,.045,.065,1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value=.35
    scene.render.filepath=str(out_dir/(spec["slug"]+"_preview.png"))
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active=root
    return root

def measure():
    deps=bpy.context.evaluated_depsgraph_get()
    meshes,triangles,mats=0,0,set()
    for obj in bpy.context.scene.objects:
        if obj.type!="MESH":
            continue
        meshes+=1
        evaluated=obj.evaluated_get(deps)
        mesh=evaluated.to_mesh()
        mesh.calc_loop_triangles()
        triangles+=len(mesh.loop_triangles)
        evaluated.to_mesh_clear()
        for slot in obj.material_slots:
            if slot.material:
                mats.add(slot.material.name)
    return meshes,triangles,sorted(mats)

def main():
    a=args()
    spec=read_spec(a.spec)
    out=Path(a.output_dir).resolve()
    out.mkdir(parents=True,exist_ok=True)
    clear()
    accent_colour=accent(spec)
    mats=(material("MAT_Ceramic_Composites",(.105,.135,.17),.48,.34),
          material("MAT_Recessed_Graphite",(.018,.026,.036),.32,.5),
          material("MAT_Optical_Glass",(.012,.085,.13),.72,.18),
          material("MAT_Accent_Enamel",accent_colour,.38,.28,True),
          material("MAT_Brushed_Alloy",(.34,.41,.48),.78,.29))
    builders={"city_building":building,"rooftop_unit":rooftop,"streetlamp":lamp,
              "sci_fi_terminal":terminal,"armor_piece":armour}
    objects=builders[spec["asset_type"]](spec,mats)
    if not objects:
        raise RuntimeError("Template created no geometry.")
    root=prepare_scene(spec,objects,out)
    slug=spec["slug"]
    blend,glb,preview=(out/(slug+".blend"),out/(slug+".glb"),out/(slug+"_preview.png"))
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    bpy.ops.render.render(write_still=True)
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active=root
    bpy.ops.export_scene.gltf(filepath=str(glb),export_format="GLB",use_selection=True,
                               export_apply=True,export_animations=False)
    clear()
    bpy.ops.import_scene.gltf(filepath=str(glb))
    mesh_count,tri_count,material_names=measure()
    if mesh_count<1 or tri_count<40 or tri_count>500000 or not material_names:
        raise RuntimeError("GLB re-import validation failed: meshes=%d triangles=%d materials=%d" %
                           (mesh_count,tri_count,len(material_names)))
    for path in (blend,glb,preview):
        if not path.is_file() or path.stat().st_size==0:
            raise RuntimeError("Missing/empty output: "+str(path))
    report={"status":"PASS","asset_name":spec["name"],"asset_type":spec["asset_type"],
            "detail":spec["detail"],"description":spec["description"],
            "files":[blend.name,glb.name,preview.name],
            "validation":{"glb_reimport":"PASS","mesh_objects":mesh_count,
                          "triangles":tri_count,"materials":material_names},
            "limitations":["Procedural template-based model, not a hand-sculpted asset.",
              "Armour is a static accessory; no character body, rig, skin weights or animations.",
              "Review scale, pivot, collisions and visual quality in Godot before production use."]}
    (out/"asset_report.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print("BLENDER_ASSET_STUDIO=PASS|TYPE=%s|MESHES=%d|TRIANGLES=%d|MATERIALS=%d" %
          (spec["asset_type"],mesh_count,tri_count,len(material_names)))

if __name__=="__main__":
    main()
