# SOLARIS-IX: rebuild this in Godot

**Where this file is:** in the project repository on the development branch. It is not attached in chat. Read `SOLARIS-IX_Godot_handoff.md` from that branch, including the full source at the end. If you can’t access the branch or the file, tell me before writing any code, and don’t rebuild from memory or guesswork.

## Your task
Port the three.js showcase whose full source is at the end of this file into a Godot 4 project (4.4 or newer, Forward+ renderer, GDScript). Ask me for my exact Godot version first. The source is the reference for every dimension, position, colour and formula not listed here. Build the geometry from scripts (ArrayMesh, SurfaceTool, primitive meshes), with no imported assets and no placeholders. Give complete files with their paths, the scene tree and setup steps.

Work in stages, and wait for me to test each one:
1. Stage, lights, materials and the static model.
2. Gears, gimbals, hover, camera views, UI and FPS counter.
3. Explode mode.
4. Effects, the Activate sequence and the FX toggle.

## Look and parts
A heavy-engineering fusion gyroscope. Blackened bead-blasted titanium, brushed and mottled rose-copper, champagne gold, ivory and slate ceramic degree bands. Cyan and cobalt containment energy around an amber and white-gold core. Dark indigo studio with a reflective obsidian floor.

Parts: stepped fluted octagonal plinth with an engraved gold dial; two asymmetric pylon arches with collars, struts, trunnions and a crown; three counter-rotating gimbals (radii 1.85, 1.54, 1.23, centre at (0, 3.4, 0)); five coil pods; meshing gear trains at the rear and on the plinth deck; a jewelled rear bridge; two quartz dome caps; a faceted crystal in a gold wire cage around a molten core.

| Material | Colour | Metallic | Roughness |
|---|---|---|---|
| Titanium | #3b404c | 1.0 | 0.40 |
| Copper | #c57b60 | 1.0 | 0.27 |
| Gold | #e0c38a | 1.0 | 0.20 |
| Floor | #0c0e16 | 0.6 | 0.42 |

## Behaviour (must match)
- **Gears:** module 0.042, pitch radius = module × teeth / 2. A driven gear’s ratio = −parent_ratio × parent_teeth / teeth. Angle = phase + spin × 0.45 × ratio. Take the phase formula from `train()` so teeth do not overlap.
- **Spin:** `spin += delta * (1 + charge * 6)`.
- **Gimbals:** first X = spin × 0.22; second Y = −spin × 0.33; third X = spin × 0.47 and Z = spin × 0.29.
- **Activate (t in seconds):** `charge = smoothstep(0,1.4,t) * (1-smoothstep(4.8,7.5,t))`; `burst = smoothstep(1.4,1.8,t) * (1-smoothstep(4.2,6.6,t))`. Ignore presses until t > 7.5. Coils light bottom to top. Add shockwave rings, floor ripples, curved sparks, rising embers, light flashes, a small camera shake and an FOV punch of 3 degrees.
- **Explode:** per part, after its delay, `v += ((want-p)*45 - v*9.5)*delta`; `p += v*delta`; position = home + offset × p. Offsets and delays are in the `part()` calls. Dotted leader lines run from the core.
- **View:** vertical FOV 35. Ease between these, and stop easing when the user drags or zooms.

| View | Camera position | Target |
|---|---|---|
| Hero | (-7.5, 6, 10.5) | (0, 2.8, 0) |
| Front | (0, 3.4, 14) | (0, 3, 0) |
| Side | (14, 3.4, 0) | (0, 3, 0) |
| Rear | (2.5, 3.8, -11) | (0, 2.5, 0) |
| Macro | (2.6, 3, 5.2) | (0.3, 2.4, 0) |

- **FX off:** hides all effects, effect lights and leader lines. The solid model, lighting and shadows stay.

## Translating to Godot
- Coordinates carry over directly (both are Y-up and right-handed, 1 unit = 1 m).
- three.js applies Euler angles in a different order from Godot’s default. Compose rotations explicitly: `Basis(Vector3.RIGHT,x) * Basis(Vector3.UP,y) * Basis(Vector3.BACK,z)`.
- WorldEnvironment: ACES tonemap, glow with HDR threshold near 1.0, exponential fog, dark indigo background. Light intensities do not transfer, so tune them by eye.
- Floor reflections: use SSR or a ReflectionProbe instead of a mirror camera.
- Glass: a cheap transparent Fresnel material. Make sure effects inside the domes stay visible.
- Gear spokes: `Geometry2D.triangulate_polygon` does not handle holes, so build the toothed rim, spokes and hub as separate meshes.
- Repeated studs and fins: MultiMeshInstance3D. Tubes: SurfaceTool along a Curve3D.
- Sparks: GPUParticles3D with trails and turbulence.
- Beams and shells: open meshes (`cap_top` and `cap_bottom` off). Godot’s CylinderMesh UVs differ from three.js, so use object-space position, as below.

```glsl
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint;
uniform float alpha = 0.0;
uniform float twist = 3.0;
uniform float height = 7.0;
varying vec3 obj;
void vertex() { obj = VERTEX; }
void fragment() {
    float f = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.4);
    float y = obj.y / height + 0.5;
    float fade = smoothstep(0.0, 0.18, y) * (1.0 - smoothstep(0.5, 1.0, y));
    float u = atan(obj.x, obj.z) / TAU;
    float s = pow(0.5 + 0.5 * sin(u * TAU * twist + y * 24.0 - TIME * 8.0), 4.0);
    ALBEDO = tint;
    ALPHA = clamp(f * fade * alpha * s * 1.5, 0.0, 1.0);
}
```
Add the 3D noise from the source (`NOISE`) to make it turbulent.

## Performance
The web version’s frame rate was not steady, probably from the mirror floor and glass transmission. Target a steady 60 FPS, show `Engine.get_frames_per_second()` on screen, and offer a low-quality toggle (no SSR, smaller shadows, fewer particles). This will go into a game, so keep the reactor as its own reusable scene, separate from the showcase camera and UI.

## Full source (three.js reference)

```html
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>SOLARIS-IX — Triaxial Harmonic Core</title>
<meta name="claude:search" content="An interactive 3D model of a fictional fusion gyroscope with gimbal rings, gears, coils and a glowing core. Visitors can activate an energy discharge, explode the assembly, change camera views and toggle effects.">
<link href="https://fonts.googleapis.com/css2?family=Jost:wght@400;500&display=swap" rel="stylesheet">
<style>
:root{color-scheme:dark;--cu:#b87560;--tx:#ead9c4;--bg:#03040a}
html,body{margin:0;height:100%;overflow:hidden;background:var(--bg);font-family:Jost,Futura,sans-serif}
canvas{display:block;touch-action:none}
nav{position:fixed;left:50%;bottom:0;transform:translateX(-50%);margin-bottom:calc(14px + env(safe-area-inset-bottom,0px));display:flex;gap:2px;padding:5px;border:1px solid var(--cu);border-radius:40px;background:#090a10c4;backdrop-filter:blur(12px);white-space:nowrap}
button{font:500 11px Jost,Futura,sans-serif;letter-spacing:.16em;text-transform:uppercase;color:var(--tx);background:none;border:0;border-radius:30px;padding:12px 11px;cursor:pointer}
button:hover,button[aria-pressed=true]{background:#b8756033}button:focus-visible{outline:1px solid var(--tx)}
#fps{position:fixed;left:12px;top:calc(12px + env(safe-area-inset-top,0px));color:var(--tx);background:#090a10c4;border:1px solid var(--cu);border-radius:10px;padding:6px 10px;font-size:12px;font-variant-numeric:tabular-nums;pointer-events:none}
#cam{position:fixed;width:100%;text-align:center;bottom:calc(72px + env(safe-area-inset-bottom,0px));color:var(--cu);font-size:10px;letter-spacing:.24em;text-transform:uppercase;pointer-events:none}
</style>
<script type="importmap">{"imports":{"three":"https://cdn.jsdelivr.net/npm/three@0.182.0/build/three.module.js","three/addons/":"https://cdn.jsdelivr.net/npm/three@0.182.0/examples/jsm/"}}</script>
</head>
<body>
<div id="fps">Measuring FPS</div>
<div id="cam">Hero three-quarter</div>
<nav><button id="act">Activate</button><button id="exp" aria-pressed="false">Explode</button><button id="view">View</button><button id="fxb" aria-pressed="true">FX on</button></nav>
<script type="module">
import * as T from 'three';
import {OrbitControls} from 'three/addons/controls/OrbitControls.js';
import {RoomEnvironment} from 'three/addons/environments/RoomEnvironment.js';
import {EffectComposer} from 'three/addons/postprocessing/EffectComposer.js';
import {RenderPass} from 'three/addons/postprocessing/RenderPass.js';
import {UnrealBloomPass} from 'three/addons/postprocessing/UnrealBloomPass.js';
import {OutputPass} from 'three/addons/postprocessing/OutputPass.js';

import {ShaderPass} from 'three/addons/postprocessing/ShaderPass.js';
import {Reflector} from 'three/addons/objects/Reflector.js';

const PI=Math.PI,TAU=PI*2,V=(x=0,y=0,z=0)=>new T.Vector3(x,y,z),rnd=Math.random,ss=T.MathUtils.smoothstep,C=V(0,3.4,0);
const R=new T.WebGLRenderer({antialias:true,powerPreference:'high-performance'});
let dpr=Math.min(devicePixelRatio,2);
R.setPixelRatio(dpr);R.setSize(innerWidth,innerHeight);
R.toneMapping=T.ACESFilmicToneMapping;R.outputColorSpace=T.SRGBColorSpace;
R.shadowMap.enabled=true;R.shadowMap.type=T.PCFShadowMap;
document.body.prepend(R.domElement);
const S=new T.Scene();S.background=new T.Color(0x03040a);S.fog=new T.FogExp2(0x03040a,.035);
const pm=new T.PMREMGenerator(R),room=new RoomEnvironment();
for(const [x,y,z,w,h,c,k] of [[-6,4,3,.5,9,0xffd2a0,9],[6,3,-4,.4,9,0x8fb0ff,9],[0,8,1,9,.6,0xffffff,6],[3,1,7,.25,6,0xfff1dd,5]]){const o=new T.Mesh(new T.PlaneGeometry(w,h),new T.MeshBasicMaterial({color:new T.Color(c).multiplyScalar(k),side:T.DoubleSide}));o.position.set(x,y,z);o.lookAt(0,0,0);room.add(o)}
S.environment=pm.fromScene(room,.008).texture;S.environmentIntensity=.72;room.dispose();pm.dispose();
const cam=new T.PerspectiveCamera(35,innerWidth/innerHeight,.1,120);

/* textures */
function canvasTex(w,h,draw,color){const c=document.createElement('canvas');c.width=w;c.height=h;draw(c.getContext('2d'));const t=new T.CanvasTexture(c);t.wrapS=t.wrapT=T.RepeatWrapping;t.anisotropy=R.capabilities.getMaxAnisotropy();if(color)t.colorSpace=T.SRGBColorSpace;return t}
const brushed=canvasTex(1024,1024,g=>{g.fillStyle='#ccc';g.fillRect(0,0,1024,1024);for(let i=0;i<14000;i++){const v=110+rnd()*145|0;g.fillStyle=`rgba(${v},${v},${v},.45)`;g.fillRect(rnd()*1024-200,rnd()*1024,60+rnd()*500,1)}});
const band=(bg,ink)=>canvasTex(4096,128,g=>{g.scale(2,2);g.fillStyle=bg;g.fillRect(0,0,2048,64);g.fillStyle=g.strokeStyle=ink;g.font='18px serif';g.textAlign='center';for(let i=0;i<180;i++){const x=i*2048/180+5;g.fillRect(x,0,2,i%10?(i%5?12:20):30);if(!(i%10))g.fillText(i*2,x,52)}g.fillRect(0,60,2048,2)},true);

/* materials */
const metal=(color,rough,o={})=>new T.MeshStandardMaterial({color,metalness:1,roughness:rough,roughnessMap:brushed,bumpMap:brushed,bumpScale:.25,...o});
const grain=canvasTex(512,512,g=>{g.fillStyle='#c4c4c4';g.fillRect(0,0,512,512);for(let i=0;i<26000;i++){const v=120+rnd()*135|0;g.fillStyle=`rgb(${v},${v},${v})`;g.fillRect(rnd()*512,rnd()*512,2,2)}});
const patina=canvasTex(512,512,g=>{g.fillStyle='#fff';g.fillRect(0,0,512,512);for(let i=0;i<260;i++){const x=rnd()*512,y=rnd()*512,r=8+rnd()*50,q=g.createRadialGradient(x,y,0,x,y,r);q.addColorStop(0,'rgba(110,60,45,.16)');q.addColorStop(1,'rgba(110,60,45,0)');g.fillStyle=q;g.fillRect(x-r,y-r,r*2,r*2)}},true);
const ti=metal(0x3b404c,.4,{roughnessMap:grain,bumpMap:grain,bumpScale:.45}),cu=metal(0xc57b60,.27,{map:patina}),au=metal(0xe0c38a,.2);
const ivory=new T.MeshPhysicalMaterial({map:band('#e8dfcc','#272a33'),roughness:.35,clearcoat:.6});
const slate=new T.MeshPhysicalMaterial({map:band('#252b37','#d9c59a'),roughness:.4,clearcoat:.5});
const glass=new T.MeshPhysicalMaterial({color:0xeaf5ff,transmission:1,thickness:.08,ior:1.54,roughness:.03,depthWrite:false,envMapIntensity:1.5});
const jewel=c=>new T.MeshPhysicalMaterial({color:c,roughness:.08,metalness:.2,clearcoat:1,emissive:c,emissiveIntensity:.15,flatShading:true});
const ruby=jewel(0xb00a3a),sapph=jewel(0x1438c8);
const coilMats=Array.from({length:9},()=>metal(0xb9735c,.3,{emissive:0xff7a18,emissiveIntensity:0}));

/* helpers */
function mesh(g,m,p=S,x=0,y=0,z=0){const o=new T.Mesh(g,m);o.position.set(x,y,z);o.castShadow=o.receiveShadow=m!==glass;p.add(o);return o}
const grp=(p=S,x=0,y=0,z=0)=>{const o=new T.Group();o.position.set(x,y,z);p.add(o);return o};
const cyl=(a,b,h,n=64,open=false)=>new T.CylinderGeometry(a,b,h,n,1,open);
const tor=(r,t,n=256)=>new T.TorusGeometry(r,t,24,n);
const hex=cyl(.035,.045,.05,6);
function studs(p,n,r,y,mat=au,flat=false){const m=new T.InstancedMesh(hex,mat,n),d=new T.Object3D();for(let i=0;i<n;i++){const a=i/n*TAU;if(flat){d.position.set(Math.cos(a)*r,Math.sin(a)*r,y);d.rotation.x=PI/2}else d.position.set(Math.cos(a)*r,y,Math.sin(a)*r);d.updateMatrix();m.setMatrixAt(i,d.matrix)}m.castShadow=true;p.add(m)}
function rod(a,b,r,m,p=S){const d=b.clone().sub(a),o=mesh(cyl(r,r,d.length(),32),m,p);o.position.copy(a).addScaledVector(d,.5);o.quaternion.setFromUnitVectors(V(0,1,0),d.normalize());return o}
const parts=[];
function part(o,x,y,z,delay=0,line=true){const q={o,home:o.position.clone(),off:V(x,y,z),delay,p:0,v:0};if(line){q.line=new T.Line(new T.BufferGeometry().setFromPoints([C,C]),new T.LineDashedMaterial({color:0x7fdcff,dashSize:.04,gapSize:.07,transparent:true,opacity:.5}));q.line.frustumCulled=false;S.add(q.line)}parts.push(q);return o}

/* floor */
const mirror=new Reflector(new T.CircleGeometry(60,128),{textureWidth:1024,textureHeight:1024,color:0x777777,multisample:4});mirror.rotation.x=-PI/2;mirror.position.y=-.01;S.add(mirror);
const floor=mesh(new T.CircleGeometry(60,128),new T.MeshStandardMaterial({color:0x0c0e16,roughness:.42,metalness:.6,roughnessMap:grain,transparent:true,opacity:.84}));floor.rotation.x=-PI/2;floor.castShadow=false;
S.fog.color.setRGB(.018,.024,.055);
S.add(new T.Mesh(new T.SphereGeometry(80,48,32),new T.ShaderMaterial({side:T.BackSide,depthWrite:false,vertexShader:'varying vec3 p;void main(){p=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',fragmentShader:'varying vec3 p;void main(){float y=normalize(p).y;gl_FragColor=vec4(mix(vec3(.003,.004,.01),vec3(.018,.024,.055),exp(-pow(max(y,0.)*4.,2.))),1.);}'})));
for(const [r,m] of [[3.25,cu],[3.4,ti],[4.6,au],[4.75,ti],[6.4,cu],[9,ti]])mesh(new T.RingGeometry(r,r+.025,192),m,S,0,.004).rotation.x=-PI/2;
for(let i=0;i<48;i++){const a=i/48*TAU,l=i%4?.5:1.1,o=mesh(new T.BoxGeometry(l,.006,.008),au,S,Math.cos(a)*(3.5+l/2),.003,Math.sin(a)*(3.5+l/2));o.rotation.y=-a}

/* pedestal */
mesh(cyl(3,3.12,.2,8),ti,S,0,.1);
const fl=cyl(2.66,2.74,.36,384),fp=fl.attributes.position;
for(let i=0;i<fp.count;i++){const x=fp.getX(i),z=fp.getZ(i),k=1-.035*Math.abs(Math.sin(Math.atan2(z,x)*30))**.35;fp.setXYZ(i,x*k,fp.getY(i),z*k)}
fl.computeVertexNormals();mesh(fl,ti,S,0,.38);
mesh(cyl(2.52,2.6,.24,96),ti,S,0,.68);
for(const [r,t,y,m] of [[2.74,.035,.22,cu],[2.67,.03,.56,au],[2.53,.04,.8,cu],[1.7,.018,.81,au],[.62,.05,.85,au]])mesh(tor(r,t),m,S,0,y).rotation.x=PI/2;
mesh(cyl(2.605,2.605,.1,128,true),slate,S,0,.69);
studs(S,64,2.42,.82);studs(S,260,2.6,.59,cu);studs(S,8,2.88,.22);
mesh(new T.LatheGeometry([[.6,.8],[.5,.9],[.28,.98],[.2,1.3],[.42,1.42],[.36,1.5],[0,1.46]].map(a=>new T.Vector2(...a)),48),au);

/* pylons, crown, struts */
function tube(pts,r,m){return mesh(new T.TubeGeometry(new T.CatmullRomCurve3(pts.map(a=>V(...a))),240,r,24),m)}
const L=[[-2.3,.75,0],[-2.8,1.8,.2],[-2.65,2.9,.05],[-2.35,3.5,0],[-2.2,4.7,-.1],[-1.3,5.6,-.2],[0,5.85,-.2]],Rr=[[2.3,.75,0],[2.75,1.7,-.2],[2.6,2.8,0],[2.33,3.4,0],[2.45,4.35,0]];
for(const pts of [L,Rr]){const path=tube(pts,.14,ti).geometry.parameters.path;for(const t of [.14,.3,.46,.62,.78]){const o=mesh(tor(.155,.028,64),au);o.position.copy(path.getPointAt(t));o.quaternion.setFromUnitVectors(V(0,0,1),path.getTangentAt(t))}for(const dz of [-.17,.17])tube(pts.map(([x,y,z])=>[x,y,z+dz]),.028,cu);
 const [x]=pts[0];mesh(cyl(.27,.36,.3,8),ti,S,x,.95);mesh(tor(.28,.035,48),au,S,x,1.1).rotation.x=PI/2;
 const s=Math.sign(x);rod(V(s*1.75,.85,.65),V(s*2.62,2.5,.12),.055,ti);rod(V(s*1.75,.85,.65),V(s*2.2,1.7,.38),.085,cu);
 rod(V(s*2.55,3.4,0),V(s*1.86,3.4,0),.1,au);mesh(tor(.2,.045,48),cu,S,s*2.42,3.4).rotation.y=PI/2;
 mesh(new T.OctahedronGeometry(.11),s<0?sapph:ruby,S,s*2.62,3.4)}
mesh(tor(.24,.04,64),au,S,0,5.85,-.2);mesh(new T.OctahedronGeometry(.17),sapph,S,0,5.85,-.2);
mesh(new T.ConeGeometry(.07,.42,8),au,S,0,6.3,-.2);mesh(cyl(.13,.18,.3,12),cu,S,2.45,4.5);mesh(new T.SphereGeometry(.09,24,16),au,S,2.45,4.73);
tube([[-1.6,.8,-2],[-1,2.6,-2.45],[.3,3,-2.45],[1.9,.8,-1.75]],.045,ti);

/* coil pods */
for(const [i,deg] of [35,90,145,215,325].entries()){const a=deg*PI/180,p=grp(S,Math.cos(a)*2.08,.8,Math.sin(a)*2.08);p.rotation.y=-a;
 mesh(cyl(.27,.3,.1,32),ti,p,0,.05);mesh(cyl(.13,.13,.62,24),ti,p,0,.4);
 for(let k=0;k<9;k++)mesh(tor(.17,.026,96),coilMats[k],p,0,.15+k*.052).rotation.x=PI/2;
 for(let k=0;k<10;k++){const b=k/10*TAU,f=mesh(new T.BoxGeometry(.1,.46,.015),cu,p,Math.cos(b)*.25,.36,Math.sin(b)*.25);f.rotation.y=-b}
 mesh(cyl(.19,.25,.09,8),au,p,0,.66);mesh(new T.OctahedronGeometry(.07),i%2?ruby:sapph,p,0,.76);
 part(p,Math.cos(a)*1.5,0,Math.sin(a)*1.5,.1+i*.05)}

/* gear trains */
const gears=[],MOD=.042;
function gear(n,m){const r=MOD*n/2,s=new T.Shape(),p=TAU/n;
 for(let i=0;i<n;i++)[[-.32,r-1.2*MOD],[-.16,r+MOD],[.16,r+MOD],[.32,r-1.2*MOD]].forEach(([k,q],j)=>{const a=(i+k)*p;s[i||j?'lineTo':'moveTo'](Math.cos(a)*q,Math.sin(a)*q)});
 for(let k=0;k<5;k++){const h=new T.Path(),a=k*TAU/5,b=a+TAU/5-.28;h.absarc(0,0,r*.72,a,b,false);h.absarc(0,0,r*.34,b,a,true);s.holes.push(h)}
 const g=new T.ExtrudeGeometry(s,{depth:.07,bevelThickness:.012,bevelSize:.006,bevelOffset:-.006,bevelSegments:4,curveSegments:32});g.translate(0,0,-.035);
 const o=new T.Group();mesh(g,m,o);mesh(cyl(r*.24,r*.24,.13,24),au,o).rotation.x=PI/2;mesh(new T.OctahedronGeometry(r*.11),ruby,o,0,0,.08);studs(o,6,r*.17,.07,ti,true);return o}
/* spec: [teeth, parent, contact angle, material] */
function train(p,x,y,spec){const made=[];for(const [n,pi,th,m] of spec){const o=gear(n,m);p.add(o);const q={o,n,ratio:1,phase:0};
 if(pi<0)o.position.set(x,y,0);else{const a=made[pi],d=MOD*(a.n+n)/2;o.position.set(a.o.position.x+Math.cos(th)*d,a.o.position.y+Math.sin(th)*d,0);q.ratio=-a.ratio*a.n/n;const f=((th-a.phase)/(TAU/a.n)%1+1)%1;q.phase=th+PI-(.5-f)*TAU/n}
 made.push(q);gears.push(q)}return made}
const back=grp(S,0,0,-2.25);
train(back,-.35,1.6,[[32,-1,0,cu],[16,0,0,au],[24,1,.9,cu],[12,0,3.6,au]]).forEach((q,i)=>part(q.o,(i-1)*.25,[0,-.35,1,-.45][i],-1.5-i*.2,.15+i*.07,i<3));
const rear=train(grp(S,0,0,-2.4),-.35,1.6,[[20,-1,0,au]]);part(rear[0].o,0,1.3,-2.4,.3);
const deck=grp(S,0,.9,0);deck.rotation.x=-PI/2;
train(deck,0,0,[[48,-1,0,au],[12,0,-PI/2,cu],[14,0,PI*.95,cu]]).forEach((q,i)=>part(q.o,0,0,.3+i*.3,.2,false));

/* gimbals */
const gim=[1.85,1.54,1.23].map((r,i)=>{const g=grp(S,0,3.4,0),sp=grp(g);mesh(tor(r,.065),ti,sp);
 for(const z of [-.065,.065])mesh(tor(r,.014),i%2?au:cu,sp,0,0,z);
 mesh(cyl(r+.07,r+.07,.075,160,true),i%2?slate:ivory,sp).rotation.x=PI/2;studs(sp,24,r,.075,au,true);
 for(const s of [-1,1])mesh(cyl(.08,.08,.24,16),au,sp,s*r,0,0).rotation.z=PI/2;
 part(g,...[[0,0,-2.6],[0,2.7,0],[0,0,2]][i],.25+i*.1);return sp});

/* quartz domes */
for(const s of [1,-1]){const g=grp(S,0,3.4,0),d=new T.SphereGeometry(2.12,64,24,0,TAU,0,.72);d.rotateX(s*PI/2);mesh(d,glass,g);
 mesh(tor(2.12*Math.sin(.72),.022),au,g,0,0,s*2.12*Math.cos(.72));part(g,s*.5,.2,s*3.6,0)}

/* fine detail */
const guilloche=canvasTex(1024,1024,g=>{g.fillStyle='#ddd';g.fillRect(0,0,1024,1024);g.translate(512,512);g.strokeStyle='#666';g.lineWidth=1.5;for(let i=0;i<120;i++){g.rotate(TAU/120);g.beginPath();g.ellipse(190,0,300,110,0,0,TAU);g.stroke()}g.lineWidth=8;for(const r of [190,340,480]){g.beginPath();g.arc(0,0,r,0,TAU);g.stroke()}},true);
const dial=mesh(new T.CircleGeometry(2.37,128),metal(0x9b825c,.3,{map:guilloche,roughnessMap:null,bumpMap:guilloche,bumpScale:1.5}),S,0,.803);dial.rotation.x=-PI/2;
function screw(p,x,y,z,s){mesh(cyl(.055,.055,.04,32),au,p,x,y,z).rotation.x=PI/2;mesh(new T.BoxGeometry(.085,.016,.012),ti,p,x,y,z+s*.024).rotation.z=rnd()*PI}
const br=new T.Shape();br.moveTo(-1.3,.75);br.quadraticCurveTo(-.75,1.8,.65,2.2);br.lineTo(.72,2.05);br.quadraticCurveTo(-.55,1.55,-1.12,.67);
const bridge=grp(back);mesh(new T.ExtrudeGeometry(br,{depth:.05,bevelThickness:.015,bevelSize:.012,bevelSegments:3,curveSegments:48}),au,bridge,0,0,-.28);
for(const [x,y] of [[-1.2,.75],[-.35,1.6],[.65,2.12]])screw(bridge,x,y,-.31,-1);mesh(new T.OctahedronGeometry(.07),ruby,bridge,-.35,1.6,-.36);part(bridge,0,0,-2.5,.4,false);
for(const x of [-2.3,2.3])for(const dx of [-.17,.17])screw(S,x+dx,.95,.34,1);

/* FX shaders */
const NOISE=`float h(vec3 p){return fract(sin(dot(p,vec3(17.1,31.7,47.3)))*43758.5);}
float n3(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1)),f.x),f.y),f.z);}
float fbm(vec3 p){return .55*n3(p)+.3*n3(p*2.1)+.15*n3(p*4.3);}`;
const VS=`varying vec2 vU;varying vec3 vN,vV,vP;void main(){vU=uv;vP=position;vN=normalMatrix*normal;vec4 m=modelViewMatrix*vec4(position,1.);vV=-m.xyz;gl_Position=projectionMatrix*m;}`;
const sh=(color,k,body,o={})=>new T.ShaderMaterial({uniforms:{uT:{value:0},uA:{value:0},uK:{value:k},uC:{value:color}},vertexShader:VS,fragmentShader:`uniform float uT,uA,uK;uniform vec3 uC;varying vec2 vU;varying vec3 vN,vV,vP;${NOISE}void main(){${body}}`,transparent:true,depthWrite:false,blending:T.AdditiveBlending,side:T.DoubleSide,...o});
const col=(r,g,b)=>new T.Color(r,g,b);
const VOL=`float f=pow(abs(dot(normalize(vN),normalize(vV))),2.4);float fade=smoothstep(0.,.18,vU.y)*(1.-smoothstep(.5,1.,vU.y));
float n=fbm(vP*2.6+vec3(0,-uT*2.5,uT*.4));float s=pow(.5+.5*sin(vU.x*6.2832*uK+vU.y*24.-uT*8.+n*5.),4.);
gl_FragColor=vec4(uC,f*fade*uA*(uK==0.?n*n*1.8:s*1.5+n*n*.4));`;
const fx=grp();
const columns=[[.13,0,col(3,2.3,1.3),1.6],[.46,3,col(.15,1.5,2.2),.9],[.8,-2,col(.12,.5,1.6),.7],[1.35,0,col(.05,.12,.9),.5]].map(([r,k,c,a])=>{const o=mesh(cyl(r,r*1.15,7,64,true),sh(c,k,VOL),fx,0,4.3);o.castShadow=o.receiveShadow=false;return{o,a}});
const shells=[[.7,3,col(.2,1.1,1.8),.45],[.95,-2,col(.1,.3,1.3),.4],[.48,0,col(2,.8,.15),.8]].map(([r,k,c,a])=>{const o=mesh(new T.SphereGeometry(r,64,48),sh(c,k,VOL),fx,0,3.4);o.castShadow=o.receiveShadow=false;return{o,a}});
const core=mesh(new T.IcosahedronGeometry(.3,5),sh(col(1,.36,.04),0,`float n=fbm(vP*9.+vec3(uT*.7,-uT,0));gl_FragColor=vec4(mix(uC*.5,vec3(2.2,1.6,.8),smoothstep(.35,.75,n))*uA,1.);`,{transparent:false,depthWrite:true,blending:T.NormalBlending}),S,0,3.4);
const crystal=mesh(new T.IcosahedronGeometry(.52,0),glass.clone(),S,0,3.4);crystal.material.flatShading=true;crystal.material.thickness=.35;crystal.castShadow=false;
part(core,0,0,0,0,false);
const floorFx=mesh(new T.RingGeometry(3.05,7.5,160),sh(col(.2,.9,1.6),0,`float r=length(vP.xy),a=atan(vP.y,vP.x);float w=pow(.5+.5*sin(r*8.-uT*7.+sin(a*16.+uT)*.9),7.);gl_FragColor=vec4(mix(vec3(1.6,.7,.15),uC,smoothstep(3.,5.5,r)),w*uA*(1.-smoothstep(3.5,7.5,r)));`),fx,0,.015);floorFx.rotation.x=-PI/2;

/* additive holograms */
const faders=[];
const add=(c,a,k=1,Type=T.MeshBasicMaterial,o={})=>{const m=new Type({color:new T.Color(c).multiplyScalar(k),transparent:true,opacity:a,depthWrite:false,blending:T.AdditiveBlending,side:T.DoubleSide,...o});faders.push({m,a});return m};
const dot=canvasTex(64,64,g=>{const q=g.createRadialGradient(32,32,0,32,32,32);q.addColorStop(0,'#fff');q.addColorStop(1,'#0000');g.fillStyle=q;g.fillRect(0,0,64,64)});
const pts=(n,c,size,k)=>{const g=new T.BufferGeometry();g.setAttribute('position',new T.BufferAttribute(new Float32Array(n*3),3));const o=new T.Points(g,add(c,1,k,T.PointsMaterial,{size,map:dot}));o.frustumCulled=false;fx.add(o);return o};
const ribbons=[0,1,2].map(i=>{const g=new T.PlaneGeometry(1,1,160,2),p=g.attributes.position;for(let j=0;j<p.count;j++){const t=p.getX(j)+.5,e=Math.sin(PI*t),a=t*TAU*1.6+i*TAU/3,r=.12+.66*e;p.setXYZ(j,Math.cos(a)*r,(t-.5)*2.2+p.getY(j)*.13*e,Math.sin(a)*r)}const o=new T.Mesh(g,add(i?0x35d8ff:0x6a6cff,.3,1.2));o.position.y=3.4;fx.add(o);return o});
const arcs=[[2.45,.2,1.9,[1.25,0,0]],[2.72,2.4,1.6,[.2,.7,0]],[2.98,4.3,2.1,[-.35,-.5,0]],[2.6,3.6,1.2,[0,1.25,.4]]].map(([r,a0,len,tilt],i)=>{const tiltG=grp(fx,0,3.4,0),g=grp(tiltG);tiltG.rotation.set(...tilt);
 const s=new T.Shape();s.absarc(0,0,r+.055,a0,a0+len,false);s.absarc(0,0,r,a0+len,a0,true);
 const m=add(0x2fbfff,.3);g.add(new T.Mesh(new T.ExtrudeGeometry(s,{depth:.025,bevelThickness:.006,bevelSize:.006,bevelSegments:1,curveSegments:64}),m));
 const v=[],d=[],at=(a,q)=>V(Math.cos(a)*q,Math.sin(a)*q,0);
 for(let j=0;j<=60;j++){const a=a0+len*j/60;v.push(at(a,r-.02),at(a,r-(j%5?.06:.13)));d.push(at(a,r+.14))}
 for(const a of [a0-.3,a0+len+.3])v.push(at(a,r-.1),at(a,r+.1),at(a-.04,r),at(a+.04,r));
 g.add(new T.LineSegments(new T.BufferGeometry().setFromPoints(v),add(0x9feaff,.65,1,T.LineBasicMaterial)),new T.Points(new T.BufferGeometry().setFromPoints(d),add(0x8fe8ff,.8,1,T.PointsMaterial,{size:.03,map:dot})));
 for(const a of [a0,a0+len]){const n=new T.Mesh(new T.SphereGeometry(.035,12,8),add(0xffd27a,.95,2.2));n.position.copy(at(a,r+.03));g.add(n)}
 part(tiltG,Math.cos(i*1.7)*1.5,(i-1.5)*.8,Math.sin(i*1.7)*1.5,.35+i*.06,false);return{g,tiltG,m,dir:i%2?-1:1}});
const waves=[0,1,2,3].map(()=>{const o=new T.Mesh(tor(1,.012),add(0x6fe4ff,.8,1.8));o.rotation.x=PI/2;fx.add(o);return o});
const dust=pts(420,0x86dfff,.045,1.2),dp=dust.geometry.attributes.position;
for(let i=0;i<420;i++){const a=i*.21,r=.45+rnd()*.9;dp.setXYZ(i,Math.cos(a)*r,(i/420-.5)*2.2+(rnd()-.5)*.3,Math.sin(a)*r)}
const embers=pts(220,0xffa638,.07,2),ep=embers.geometry.attributes.position,eh=Array.from({length:220},()=>[rnd(),.35+rnd()*.7]);
const NS=260,NT=6,sparks=Array.from({length:NS},()=>({life:0,v:V(),h:Array.from({length:NT},()=>V())}));
const sg=new T.BufferGeometry(),sPos=new Float32Array(NS*(NT-1)*6),sCol=new Float32Array(sPos.length);
sg.setAttribute('position',new T.BufferAttribute(sPos,3));sg.setAttribute('color',new T.BufferAttribute(sCol,3));
const sparkLines=new T.LineSegments(sg,add(0xffffff,1,1,T.LineBasicMaterial,{vertexColors:true}));sparkLines.frustumCulled=false;fx.add(sparkLines);
function updateSparks(dt,t,burst){sparks.forEach((s,i)=>{const h=s.h;
 if(s.life<=0&&burst>.2&&rnd()<dt*4*burst){const a=rnd()*TAU,sp=1.5+rnd()*3.5;s.life=.6+rnd();h[0].set(0,3.4+(rnd()-.5)*.6,0);h.forEach(q=>q.copy(h[0]));s.v.set(Math.cos(a)*sp,rnd()*5-1,Math.sin(a)*sp)}
 if(s.life>0){s.life-=dt;for(let j=NT-1;j>0;j--)h[j].copy(h[j-1]);const p=h[0];s.v.x+=Math.sin(p.z*3+t*2)*9*dt;s.v.z+=Math.cos(p.x*3-t)*9*dt;s.v.y+=(Math.sin(p.x*2+p.z*2)*5-3)*dt;s.v.multiplyScalar(Math.exp(-1.1*dt));p.addScaledVector(s.v,dt);if(p.y<.03){p.y=.03;s.v.y*=-.4}}
 for(let j=0;j<NT-1;j++){const o=(i*(NT-1)+j)*6;for(let e=0;e<2;e++){const q=h[j+e],b=s.life>0?Math.min(1,s.life*2)*(1-(j+e)/(NT-1)):0;sPos.set([q.x,q.y,q.z],o+e*3);sCol.set([3*b,1.7*b,.55*b],o+e*3)}}});
 sg.attributes.position.needsUpdate=sg.attributes.color.needsUpdate=true}

const ico=new T.IcosahedronGeometry(.535,0),edges=new T.EdgesGeometry(ico).attributes.position,seen=new Set();
for(let i=0;i<edges.count;i+=2){const a=V().fromBufferAttribute(edges,i),b=V().fromBufferAttribute(edges,i+1);rod(a,b,.009,au,crystal);for(const q of [a,b]){const k=q.toArray().map(n=>n.toFixed(2)).join();if(!seen.has(k)){seen.add(k);mesh(new T.SphereGeometry(.028,16,12),au,crystal).position.copy(q)}}}
const halo=new T.Mesh(new T.SphereGeometry(.95,64,48),sh(col(1.1,.45,.09),0,'float f=pow(abs(dot(normalize(vN),normalize(vV))),5.);gl_FragColor=vec4(uC,f*uA);'));fx.add(halo);
const zg=new T.BufferGeometry(),zp=new Float32Array(7*14*6);zg.setAttribute('position',new T.BufferAttribute(zp,3));const zaps=new T.LineSegments(zg,add(0x8fe8ff,.8,2.2,T.LineBasicMaterial));zaps.frustumCulled=false;fx.add(zaps);let zt=-1;
function updateZaps(t,y){const tick=Math.floor(t*14);if(tick===zt)return;zt=tick;for(let i=0;i<7;i++){const d=V().setFromSphericalCoords(1,1.57+Math.sin(t*.7+i*2.3)*1.1,i*.9+t*.5);let prev=d.clone().multiplyScalar(.54);for(let j=1;j<=14;j++){const u=j/14,q=d.clone().multiplyScalar(.54+u*.62),w=Math.sin(PI*u)*.17;q.x+=(rnd()-.5)*w;q.y+=(rnd()-.5)*w;q.z+=(rnd()-.5)*w;zp.set([prev.x,prev.y+y,prev.z,q.x,q.y+y,q.z],(i*14+j-1)*6);prev=q}}zg.attributes.position.needsUpdate=true}
const spot=new T.SpotLight(0xfff0dc,280,30,.4,.9);spot.position.set(1,14,3);spot.target.position.set(0,1.5,0);S.add(spot,spot.target);

/* lights */
S.add(new T.HemisphereLight(0x7086b8,0x160d08,.2));
const key=new T.DirectionalLight(0xffc98a,3.2);key.position.set(-5,11,6);key.castShadow=true;key.shadow.mapSize.setScalar(Math.min(4096,R.capabilities.maxTextureSize));Object.assign(key.shadow.camera,{left:-8,right:8,top:8,bottom:-8,far:30});key.shadow.bias=-.0003;key.shadow.normalBias=.015;S.add(key);
const rim=new T.DirectionalLight(0x6d8cff,3);rim.position.set(6,5,-8);S.add(rim);
const amber=new T.PointLight(0xff9a2e,0,14),cyan=new T.PointLight(0x3fd6ff,0,14);S.add(amber,cyan);

/* camera + UI */
const ctl=new OrbitControls(cam,R.domElement);ctl.enableDamping=true;ctl.minDistance=3;ctl.maxDistance=34;ctl.maxPolarAngle=1.52;ctl.enablePan=false;
const views=[['Hero three-quarter',[-7.5,6,10.5],[0,2.8,0]],['Front elevation',[0,3.4,14],[0,3,0]],['Side profile',[14,3.4,0],[0,3,0]],['Rear gear mechanism',[2.5,3.8,-11],[0,2.5,0]],['Macro coil and crystal',[2.6,3,5.2],[.3,2.4,0]]];
let vi=0,goal=null,exploded=false,expAt=0,fxOn=true,fxv=1,actAt=-99,time=0,spin=0,last=performance.now();
function frameView(){const [name,p,t]=views[vi],tg=V(...t),s=new T.Spherical().setFromVector3(V(...p).sub(tg));s.radius*=Math.max(1,.8/cam.aspect)**(vi<4?1:.6)*(exploded?1.3:1);goal={tg,s};document.getElementById('cam').textContent=name}
frameView();ctl.target.copy(goal.tg);cam.position.setFromSpherical(goal.s).add(goal.tg);goal=null;
ctl.addEventListener('start',()=>goal=null);
const $=id=>document.getElementById(id);
$('act').onclick=()=>{if(time-actAt>7.5)actAt=time};
$('exp').onclick=e=>{exploded=!exploded;expAt=time;e.currentTarget.setAttribute('aria-pressed',exploded);frameView()};
$('view').onclick=()=>{vi=(vi+1)%views.length;frameView()};
$('fxb').onclick=e=>{fxOn=!fxOn;e.currentTarget.textContent=fxOn?'FX on':'FX off';e.currentTarget.setAttribute('aria-pressed',fxOn)};

const comp=new EffectComposer(R,new T.WebGLRenderTarget(1,1,{type:T.HalfFloatType,samples:dpr>2?2:4}));
comp.setPixelRatio(dpr);comp.setSize(innerWidth,innerHeight);
comp.addPass(new RenderPass(S,cam));comp.addPass(new UnrealBloomPass(new T.Vector2(innerWidth,innerHeight),.5,.3,.92));comp.addPass(new OutputPass());
const sharp=new ShaderPass({uniforms:{tDiffuse:{value:null},px:{value:new T.Vector2()}},vertexShader:'varying vec2 v;void main(){v=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',fragmentShader:'uniform sampler2D tDiffuse;uniform vec2 px;varying vec2 v;void main(){vec3 c=texture2D(tDiffuse,v).rgb;vec3 n=(texture2D(tDiffuse,v+vec2(px.x,0.)).rgb+texture2D(tDiffuse,v-vec2(px.x,0.)).rgb+texture2D(tDiffuse,v+vec2(0.,px.y)).rgb+texture2D(tDiffuse,v-vec2(0.,px.y)).rgb)*.25;vec2 q=v-.5;gl_FragColor=vec4((c+clamp(c-n,-.08,.08)*.7)*(1.-.3*dot(q,q)),1.);}'});
comp.addPass(sharp);
const texel=()=>sharp.uniforms.px.value.set(1/(innerWidth*devicePixelRatio),1/(innerHeight*devicePixelRatio));texel();
let slow=0,frames=0,fpsCount=0,fpsStart=performance.now(),worst=0;
addEventListener('resize',()=>{cam.aspect=innerWidth/innerHeight;cam.updateProjectionMatrix();R.setSize(innerWidth,innerHeight);comp.setSize(innerWidth,innerHeight);texel()});
const calm=matchMedia('(prefers-reduced-motion: reduce)').matches,tmp=V(),keep=V(),white=col(1,.75,.35),blue=col(.03,.5,1);

R.setAnimationLoop(()=>{
 const now=performance.now(),raw=(now-last)/1000,dt=Math.min(raw,.033);
 fpsCount++;worst=Math.max(worst,raw);
 if(now-fpsStart>=500){document.getElementById('fps').textContent=`${Math.round(fpsCount*1000/(now-fpsStart))} FPS, low ${Math.round(1/worst)}, scale ${dpr.toFixed(1)}×`;fpsCount=worst=0;fpsStart=now}
 if(raw<.25){slow+=raw;if(++frames===90){if(slow>3&&dpr>1.25){dpr=Math.max(1.25,dpr-.4);R.setPixelRatio(dpr);comp.setPixelRatio(dpr)}slow=frames=0}}last=now;time+=dt;
 const a=time-actAt,charge=ss(a,0,1.4)*(1-ss(a,4.8,7.5)),burst=ss(a,1.4,1.8)*(1-ss(a,4.2,6.6));
 fxv+=((fxOn?1:0)-fxv)*(1-Math.exp(-6*dt));if(Math.abs(fxv-+fxOn)<.003)fxv=+fxOn;
 spin+=dt*(1+charge*6);
 gears.forEach(g=>g.o.rotation.z=g.phase+spin*.45*g.ratio);
 gim[0].rotation.x=spin*.22;gim[1].rotation.y=-spin*.33;gim[2].rotation.set(spin*.47,0,spin*.29);
 for(const q of parts){const want=time-expAt>q.delay?+exploded:q.p>.5?1:0;q.v+=((want-q.p)*45-q.v*9.5)*dt;q.p+=q.v*dt;
  q.o.position.copy(q.home).addScaledVector(q.off,q.p);
  if(q.line){const vis=fxv*Math.min(1,Math.max(0,q.p));q.line.visible=vis>.02;if(q.line.visible){q.o.getWorldPosition(tmp);q.line.geometry.setFromPoints([C,tmp]);q.line.computeLineDistances();q.line.material.opacity=.45*vis}}}
 const hover=Math.sin(time*1.3)*.05;core.position.y=crystal.position.y=3.4+hover;
 crystal.rotation.set(time*.21,spin*.3,0);core.rotation.y=-spin*.5;core.scale.setScalar(1-.18*charge+.25*burst);
 core.material.uniforms.uT.value=time;core.material.uniforms.uA.value=.55+fxv*(.35+charge*.7);
 coilMats.forEach((m,k)=>m.emissiveIntensity=fxv*charge*ss(a,k*.12,k*.12+.3)*.85);
 amber.position.set(Math.sin(time*7)*.5,2.6+burst,1.1);cyan.position.set(Math.cos(time*3)*1.6,3.8,Math.sin(time*3)*1.6);
 amber.intensity=fxv*(5+burst*38*(1+.25*Math.sin(time*23)));cyan.intensity=fxv*(4+burst*30);
 fx.visible=fxv>0;
 if(fx.visible){
  for(const f of faders)f.m.opacity=f.a*fxv;
  for(const [list,amp] of [[columns,burst],[shells,1+charge*.8]])for(const c of list){c.o.material.uniforms.uT.value=time;c.o.material.uniforms.uA.value=c.a*amp*fxv}
  shells.forEach((s,i)=>{s.o.position.y=3.4+hover;s.o.rotation.y=spin*(i%2?-.5:.4);s.o.scale.setScalar(1-.15*charge)});
  floorFx.material.uniforms.uT.value=time;floorFx.material.uniforms.uA.value=burst*fxv*.8;
  ribbons.forEach((r,i)=>{r.rotation.y=spin*(i%2?-.8:.6)+i;r.position.y=3.4+hover});
  arcs.forEach((q,i)=>{q.g.rotation.z=spin*.09*q.dir;q.g.scale.setScalar(1-.09*charge+.012*Math.sin(time*3-i*1.4));q.m.color.copy(blue).lerp(white,charge);q.m.opacity=fxv*(.2+.1*Math.sin(time*5-i)+charge*.35)});
  waves.forEach((w,i)=>{const u=(time*.75+i/4)%1;w.position.y=.9+u*5.5;w.scale.setScalar(.5+u*1.8);w.material.opacity=burst*fxv*(1-u)*Math.min(1,u*6)});
  dust.rotation.y=spin*.18;dust.position.y=3.4;
  for(let i=0;i<220;i++){const [o,r]=eh[i],u=(o+time*.22)%1,y=.9+u*5.8,g=o*60+time*1.6+y*1.7;ep.setXYZ(i,Math.cos(g)*r,y,Math.sin(g)*r)}
  ep.needsUpdate=true;embers.material.opacity=burst*fxv;
  updateSparks(dt,time,burst);
  updateZaps(time,3.4+hover);zaps.material.opacity=fxv*(.25+charge*.7)*(.6+.4*rnd());
  halo.position.y=3.4+hover;halo.material.uniforms.uA.value=fxv*(.3+charge*.35);
 }
 if(goal){const k=1-Math.exp(-3.5*dt),s=new T.Spherical().setFromVector3(tmp.copy(cam.position).sub(ctl.target)),g=goal.s;
  s.theta+=Math.atan2(Math.sin(g.theta-s.theta),Math.cos(g.theta-s.theta))*k;s.phi+=(g.phi-s.phi)*k;s.radius+=(g.radius-s.radius)*k;
  ctl.target.lerp(goal.tg,k);cam.position.setFromSpherical(s).add(ctl.target)}
 ctl.update();
 S.fog.density=.55/Math.max(16,cam.position.distanceTo(ctl.target));
 const kick=calm?0:ss(a,1.4,1.55)*(1-ss(a,1.6,3.4));
 cam.fov=35+kick*3*fxv;cam.updateProjectionMatrix();
 keep.copy(cam.position);cam.position.x+=(rnd()-.5)*.05*kick*fxv;cam.position.y+=(rnd()-.5)*.05*kick*fxv;
 comp.render();cam.position.copy(keep);
});
addEventListener('pagehide',e=>{if(e.persisted)return;R.setAnimationLoop(null);S.traverse(o=>{o.geometry?.dispose();o.material?.dispose()});comp.dispose();R.dispose()});
</script>
</body>
</html>

```
