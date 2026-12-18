"""Build the first original Helion District environment in Blender.
Run: blender --background --python Art/Blender/generate_helion_district.py
Outputs: Art/Generated/Helion_District.blend and Helion_District.fbx.
"""
from pathlib import Path
import bpy, math
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "Art" / "Generated"
OUTPUT.mkdir(parents=True, exist_ok=True)

class MeshBuilder:
    def __init__(self, name, mat):
        self.name, self.mat, self.vertices, self.faces = name, mat, [], []
    def box(self, c, s):
        x,y,z=c; sx,sy,sz=(v*0.5 for v in s); n=len(self.vertices)
        self.vertices += [(x-sx,y-sy,z-sz),(x+sx,y-sy,z-sz),(x+sx,y+sy,z-sz),(x-sx,y+sy,z-sz),(x-sx,y-sy,z+sz),(x+sx,y-sy,z+sz),(x+sx,y+sy,z+sz),(x-sx,y+sy,z+sz)]
        self.faces += [(n,n+3,n+2,n+1),(n+4,n+5,n+6,n+7),(n,n+1,n+5,n+4),(n+1,n+2,n+6,n+5),(n+2,n+3,n+7,n+6),(n+3,n,n+4,n+7)]
    def sphere(self,c,r,segments=12,rings=8):
        cx,cy,cz=c; n=len(self.vertices)
        for j in range(rings+1):
            p=math.pi*j/rings
            for i in range(segments):
                t=2*math.pi*i/segments
                self.vertices.append((cx+r*math.sin(p)*math.cos(t),cy+r*math.sin(p)*math.sin(t),cz+r*math.cos(p)))
        for j in range(rings):
            for i in range(segments):
                a=n+j*segments+i; b=n+j*segments+(i+1)%segments
                self.faces.append((a,b,b+segments,a+segments))
    def build(self, collection):
        if not self.faces: return
        mesh=bpy.data.meshes.new(self.name+"_Mesh"); mesh.from_pydata(self.vertices,[],self.faces); mesh.materials.append(self.mat); mesh.update()
        obj=bpy.data.objects.new(self.name,mesh); collection.objects.link(obj)

def mat(name,color,metal=0.0,rough=0.6,emission=0.0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value=(*color,1); p.inputs["Metallic"].default_value=metal; p.inputs["Roughness"].default_value=rough
    if emission: p.inputs["Emission Color"].default_value=(*color,1); p.inputs["Emission Strength"].default_value=emission
    return m

def main():
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
    c=bpy.context.scene.collection
    mats={
      "facade":mat("Facade | Warm Limestone",(0.34,0.36,0.38),0.08,0.78),
      "dark":mat("Facade | Graphite Cladding",(0.055,0.075,0.095),0.48,0.42),
      "concrete":mat("Concrete | Pale Cast",(0.48,0.49,0.47),0,0.88),
      "glass":mat("Glazing | Blue Grey",(0.025,0.075,0.11),0.62,0.19),
      "warm":mat("Glazing | Warm Interior",(0.8,0.46,0.18),0.1,0.32,0.8),
      "cobalt":mat("Signage | Cobalt",(0.025,0.12,0.32),0.35,0.36),
      "road":mat("Road | Asphalt",(0.045,0.052,0.06),0.05,0.94),
      "paint":mat("Road | Markings",(0.78,0.79,0.74),0,0.8),
      "metal":mat("Street | Brushed Metal",(0.13,0.16,0.19),0.75,0.32),
      "foliage":mat("Landscape | Deep Green",(0.045,0.16,0.085),0,0.9),
      "trunk":mat("Landscape | Bark",(0.15,0.09,0.055),0,0.9),
      "car":mat("Traffic | Midnight Blue",(0.025,0.065,0.13),0.55,0.25),
      "redcar":mat("Traffic | Oxide Red",(0.34,0.045,0.035),0.45,0.28)
    }
    b={k:MeshBuilder("District_"+k,v) for k,v in mats.items()}
    b["concrete"].box((0,0,-0.8),(390,390,1.5))
    roads=[-180,-60,60,180]
    for x in roads:
      b["road"].box((x,0,0),(19,390,0.18)); b["concrete"].box((x-12,0,0.08),(4,390,0.25)); b["concrete"].box((x+12,0,0.08),(4,390,0.25))
      for y in range(-175,176,12): b["paint"].box((x,y,0.11),(0.22,5,0.025))
    for y in roads:
      b["road"].box((0,y,0),(390,19,0.18)); b["concrete"].box((0,y-12,0.08),(390,4,0.25)); b["concrete"].box((0,y+12,0.08),(390,4,0.25))
      for x in range(-175,176,12): b["paint"].box((x,y,0.11),(5,0.22,0.025))
    for ix in roads:
      for iy in roads:
        for off in range(-8,9,4):
          b["paint"].box((ix+off,iy-12.7,0.22),(2.2,0.8,0.035)); b["paint"].box((ix-12.7,iy+off,0.22),(0.8,2.2,0.035))

    # Nine towers: podiums, repeating window bays, vertical piers, setbacks and rooftop plant.
    centres=[-120,0,120]; heights=[9,13,17,11,15,10,18,12,14]
    for ix,x in enumerate(centres):
      for iy,y in enumerate(centres):
        idx=ix*3+iy; floors=heights[idx]; fh=3.35; h=floors*fh
        # Vary each tower's footprint and facade rhythm so the skyline is not nine copies.
        w=54+(idx%3)*7; d=57+((idx+1)%3)*7
        facade="facade" if idx%3 else "concrete"
        b["concrete"].box((x,y,2.4),(w+5,d+5,4.4))
        b[facade].box((x,y,0.2+h*0.5),(w,d,h))
        b["dark"].box((x,y,2.3),(w+0.5,d+0.5,4.2))
        bay_count=5+(idx%4)
        for floor in range(floors):
          z=4.4+floor*fh+fh*0.52
          for side in (-1,1):
            for bay in range(bay_count):
              px=x-w*0.42+bay*(w*0.84/max(1,bay_count-1)); key="warm" if (idx+floor+bay)%13==0 else "glass"
              b[key].box((px,y+side*(d*0.5+0.035),z),(w*0.72/bay_count,0.07,2.15))
            for bay in range(bay_count):
              py=y-d*0.42+bay*(d*0.84/max(1,bay_count-1)); key="warm" if (idx+floor+bay+3)%17==0 else "glass"
              b[key].box((x+side*(w*0.5+0.035),py,z),(0.07,d*0.72/bay_count,2.15))
          b["concrete"].box((x,y,z-fh*0.48),(w+0.35,d+0.35,0.18))
        # Distinct vertical fins and facade bands add scale and break up flat window grids.
        fin_count=3+(idx%3)
        for fin in range(fin_count):
          fx=x-w*0.43+fin*(w*0.86/max(1,fin_count-1))
          b["dark"].box((fx,y-d*0.5-0.09,0.2+h*0.5),(0.42,0.22,h))
          b["dark"].box((fx,y+d*0.5+0.09,0.2+h*0.5),(0.42,0.22,h))
        for side in (-1,1):
          b["dark"].box((x+side*(w*0.5-0.6),y,0.2+h*0.5),(1.2,d+1,h))
          b["dark"].box((x,y+side*(d*0.5-0.6),0.2+h*0.5),(w+1,1.2,h))
        # Rooftop plant is intentionally different on every tower.
        b["concrete"].box((x,y,0.2+h+0.6),(w+1.5,d+1.5,1.2))
        plant_w=12+(idx%3)*4; plant_d=9+((idx+1)%3)*3
        b["dark"].box((x+8,y-5,0.2+h+2.3),(plant_w,plant_d,3.4))
        b["metal"].box((x-12,y+8,0.2+h+1.8),(8+(idx%2)*4,7,2.4))
        if idx%3==1:
          b["concrete"].box((x,y,0.2+h-5),(w+1,d+1,0.65))
        b["cobalt"].box((x,y-d*0.5-0.18,6.2),(9+(idx%3)*3,0.25,2.0))

    # Pedestrian realm, lighting, trees and benches/bins.
    for road in roads:
      for side in (-1,1):
        for pos in range(-150,151,50):
          px,py=road+side*17,pos
          b["metal"].box((px,py,3.4),(0.22,0.22,6.8)); b["metal"].box((px+1.2,py,6.5),(2.4,0.18,0.18)); b["warm"].box((px+2.2,py,6.35),(0.65,0.5,0.22))
          if pos%100==0:
            b["trunk"].box((px+4.5,py,2.2),(0.55,0.55,4.4)); b["foliage"].sphere((px+4.5,py,5.2),2.4,16,10)
    # Parked/slow traffic with separated glazing and body colours.
    for lane_y in (-8.0,8.0):
      for j,x in enumerate((-150,-90,-30,30,90,150)):
        body="car" if (j+int(lane_y))%2 else "redcar"
        b[body].box((x,lane_y,1.0),(4.4,1.9,0.85)); b["glass"].box((x,lane_y,1.55),(2.1,1.55,0.55))
        b["metal"].box((x-1.7,lane_y-0.98,0.62),(0.75,0.18,0.55)); b["metal"].box((x+1.7,lane_y-0.98,0.62),(0.75,0.18,0.55))

    for builder in b.values(): builder.build(c)
    bpy.ops.object.camera_add(location=(275,-360,210)); camera=bpy.context.object; camera.name="District_Review_Camera"
    camera.rotation_euler=(Vector((0,0,18))-camera.location).to_track_quat("-Z","Y").to_euler(); camera.data.lens=42; bpy.context.scene.camera=camera
    bpy.ops.object.light_add(type="AREA",location=(0,-120,250)); key=bpy.context.object; key.name="District_Sun_Key"; key.data.energy=55000; key.data.shape="DISK"; key.data.size=180
    key.rotation_euler=(Vector((0,0,0))-key.location).to_track_quat("-Z","Y").to_euler()
    # Daylight and filmic exposure: the previous preview was substantially underlit.
    bpy.ops.object.light_add(type="SUN", location=(0,-80,220))
    sun=bpy.context.object; sun.name="District_Daylight"; sun.data.energy=5.0; sun.data.angle=math.radians(18)
    sun.rotation_euler=(Vector((0,0,0))-sun.location).to_track_quat("-Z","Y").to_euler()
    world=bpy.context.scene.world
    world.use_nodes=True
    background=world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value=(0.32,0.40,0.52,1.0)
    background.inputs["Strength"].default_value=1.0
    scene=bpy.context.scene; scene.render.engine="BLENDER_EEVEE"; scene.render.resolution_x=1600; scene.render.resolution_y=1000; scene.render.resolution_percentage=100
    scene.view_settings.view_transform="AgX"
    scene.view_settings.look="AgX - Medium High Contrast"
    scene.view_settings.exposure=2.0
    scene.view_settings.gamma=1.0
    # Blender 5.2 Eevee Next no longer exposes the legacy GTAO scene properties.
    # Keep the brighter daylight and ambient lighting without deprecated settings.
    scene.render.image_settings.file_format="PNG"; scene.render.filepath=str(OUTPUT/"Helion_District_Review.png"); scene.world.color=(0.12,0.14,0.18)
    bpy.ops.object.select_all(action="DESELECT")
    meshes=[o for o in c.objects if o.type=="MESH"]
    for obj in meshes: obj.select_set(True)
    if meshes: bpy.context.view_layer.objects.active=meshes[0]
    bpy.ops.render.render(write_still=True)
    bpy.ops.export_scene.fbx(filepath=str(OUTPUT/"Helion_District.fbx"),use_selection=True,apply_unit_scale=True,bake_space_transform=False,mesh_smooth_type="FACE")
    bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT/"Helion_District.blend"))
    print("HELION_DISTRICT_GENERATION=COMPLETE")
    print("Review repetition, collisions, lighting and mobile LODs in Unreal before promotion.")

if __name__=="__main__": main()
