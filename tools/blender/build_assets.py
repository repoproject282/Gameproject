"""Blender 3.x/4.x builder. Keeps source rig intact; exports a separate preview."""
import bpy
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]; SRC=ROOT/"assets/characters/quaternius_superhero_male_cc0.glb"; PRE=ROOT/"assets/characters/hero_multimaterial_preview.glb"; OUT=ROOT/"assets/props/generated"; OUT.mkdir(parents=True,exist_ok=True)
def clear():
 bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
def mat(n,c,metal=0,rough=.5,emit=None):
 m=bpy.data.materials.new(n); m.diffuse_color=(*c,1); m.use_nodes=True; b=m.node_tree.nodes.get("Principled BSDF"); b.inputs["Base Color"].default_value=(*c,1); b.inputs["Metallic"].default_value=metal; b.inputs["Roughness"].default_value=rough
 if emit:
  key="Emission Color" if "Emission Color" in b.inputs else "Emission"; b.inputs[key].default_value=(*emit,1); b.inputs["Emission Strength"].default_value=.65
 return m
def stats(objects):
 dg=bpy.context.evaluated_depsgraph_get(); tris=bones=0
 for o in objects:
  if o.type=="ARMATURE": bones+=len(o.data.bones)
  if o.type=="MESH":
   e=o.evaluated_get(dg); me=e.to_mesh(); me.calc_loop_triangles(); tris+=len(me.loop_triangles); e.to_mesh_clear()
 return tris,bones
def export(path,objs):
 bpy.ops.object.select_all(action="DESELECT")
 for o in objs:o.select_set(True)
 bpy.context.view_layer.objects.active=objs[0]; bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",use_selection=True,export_apply=False,export_skins=True,export_animations=False)
def hero_preview():
 if not SRC.is_file(): raise RuntimeError("Missing source hero GLB")
 clear(); bpy.ops.import_scene.gltf(filepath=str(SRC)); objs=list(bpy.context.scene.objects); rigs=[o for o in objs if o.type=="ARMATURE"]; meshes=[o for o in objs if o.type=="MESH"]
 if len(rigs)!=1 or len(rigs[0].data.bones)!=65: raise RuntimeError("Expected one exact 65-bone source armature")
 rig=rigs[0]; names=[b.name for b in rig.data.bones]; rest={b.name:tuple(tuple(v for v in row) for row in b.matrix_local) for b in rig.data.bones}
 roles=[mat("Mat_Hero_Skin",(.48,.27,.20)),mat("Mat_Hero_Suit_Primary",(.035,.11,.34),.12),mat("Mat_Hero_Suit_Accent",(.62,.045,.07),.18),mat("Mat_Hero_Belt",(.055,.065,.085),.42)]
 count=0
 for o in meshes:
  groups={g.index:g.name.lower() for g in o.vertex_groups}
  for m in roles:o.data.materials.append(m)
  base=len(o.data.materials)-4
  for p in o.data.polygons:
   weights={"skin":0.,"accent":0.,"belt":0.}
   for vi in p.vertices:
    for a in o.data.vertices[vi].groups:
     n=groups.get(a.group,""); w=a.weight
     if n in ("head","neck","neck_01"):weights["skin"]+=w
     if any(k in n for k in ("hand","forearm","calf","foot","toe")):weights["accent"]+=w
     if "pelvis" in n or "spine_01" in n:weights["belt"]+=w
   role=0 if weights["skin"]>.18 else 2 if weights["accent"]>.22 else 3 if weights["belt"]>.75 else 1
   p.material_index=base+role; count+=1
  o.data.update()
 if [b.name for b in rig.data.bones]!=names or len(names)!=65:raise RuntimeError("Bone identities changed")
 for b in rig.data.bones:
  if rest[b.name]!=tuple(tuple(v for v in row) for row in b.matrix_local):raise RuntimeError("Rest pose changed: "+b.name)
 tris,bones=stats(objs)
 if bones!=65 or tris>180000:raise RuntimeError("Hero budget violation bones=%d tris=%d"%(bones,tris))
 export(PRE,objs); print("HERO_PREVIEW_EXPORT=PASS|BONES=%d|TRIANGLES=%d|MATERIAL_FACES=%d"%(bones,tris,count))
def cube(n,loc,dim,m,bevel=.035):
 bpy.ops.mesh.primitive_cube_add(size=1,location=loc); o=bpy.context.object;o.name=n;o.dimensions=dim;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m)
 if bevel:mod=o.modifiers.new("Edge chamfer","BEVEL");mod.width=bevel;mod.segments=1;o.modifiers.new("Weighted normals","WEIGHTED_NORMAL")
 return o
def cyl(n,loc,r,d,m,v=12):
 bpy.ops.mesh.primitive_cylinder_add(vertices=v,radius=r,depth=d,location=loc);o=bpy.context.object;o.name=n;o.data.materials.append(m);return o
def prop(file,builder):
 clear(); objs=builder(); tris,_=stats(objs)
 if tris>=800:raise RuntimeError(file+" exceeds 800 tris: "+str(tris))
 export(OUT/file,objs);print("PROP_EXPORT=PASS|%s|TRIANGLES=%d"%(file,tris))
def ac():
 shell=mat("AC_PowderCoat",(.18,.23,.29),.55);dark=mat("AC_Vents",(.035,.05,.07))
 a=[cube("AC_Housing",(0,.55,0),(1.65,1.05,1),shell)]
 for i in range(7):a.append(cube("AC_FrontVent_%02d"%i,(0,.30+i*.075,-.515),(1.25,.025,.025),dark,0))
 for x in (-.58,.58):a.append(cube("AC_Foot",(x,.08,0),(.16,.16,.82),dark,0))
 return a
def lamp():
 metal=mat("Lamp_AnodizedMetal",(.045,.075,.12),.72,.3);glow=mat("Lamp_Diffuser",(.65,.82,1),.05,.22,(.45,.68,1))
 return [cyl("Lamp_Pole",(0,2,0),.085,4,metal,10),cube("Lamp_Arm",(.42,3.9,0),(.95,.09,.09),metal),cyl("Lamp_Head",(.83,3.83,0),.20,.24,glow)]
def beacon():
 metal=mat("Beacon_Housing",(.035,.075,.12),.7,.3);cr=mat("Beacon_EmergencyCrystal",(.08,.68,.95),.25,.22,(.05,.55,1));ring=mat("Beacon_EmissiveRing",(1,.16,.045),.25,.25,(1,.08,.015))
 a=[cyl("Beacon_Base",(0,.12,0),.48,.24,metal),cyl("Beacon_EmissiveRing",(0,.37,0),.42,.10,ring,16)]
 bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=.28,location=(0,.72,0));o=bpy.context.object;o.name="Beacon_EmissiveCrystal";o.data.materials.append(cr);a.append(o);return a
hero_preview();prop("rooftop_ac_unit.glb",ac);prop("streetlamp_modern.glb",lamp);prop("response_beacon.glb",beacon)
