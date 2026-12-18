import bpy
from pathlib import Path
root=Path(__file__).resolve().parents[2]; p=root/"assets/characters/hero_multimaterial_preview.glb"
bpy.ops.object.select_all(action="SELECT");bpy.ops.object.delete(use_global=False);bpy.ops.import_scene.gltf(filepath=str(p))
rigs=[o for o in bpy.context.scene.objects if o.type=="ARMATURE"];meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"];dg=bpy.context.evaluated_depsgraph_get();tris=0
for o in meshes:
 e=o.evaluated_get(dg);m=e.to_mesh();m.calc_loop_triangles();tris+=len(m.loop_triangles);e.to_mesh_clear()
bones=sum(len(o.data.bones) for o in rigs);print("PREVIEW_REIMPORT_COUNTS|BONES=%d|TRIANGLES=%d|MESH_NODES=%d"%(bones,tris,len(meshes)))
if bones!=65 or tris>180000:raise RuntimeError("Preview rig/triangle budget failed")
for f in ("rooftop_ac_unit.glb","streetlamp_modern.glb","response_beacon.glb"):
 p=root/"assets/props/generated"/f
 if not p.is_file() or not p.stat().st_size:raise RuntimeError("Missing "+f)
