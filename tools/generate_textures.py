#!/usr/bin/env python3
"""Seamless 512px city textures; requires Pillow and NumPy."""
from pathlib import Path
import numpy as np
from PIL import Image
N=512; OUT=Path(__file__).resolve().parents[1]/"assets/textures/generated"; OUT.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(2812); y,x=np.mgrid[:N,:N]; xf=x/N; yf=y/N
def noise(scale,amp):
 g=rng.random((scale,scale)); gx=xf*scale; gy=yf*scale; ix=np.floor(gx).astype(int); iy=np.floor(gy).astype(int); tx=gx-ix; ty=gy-iy
 sx=tx*tx*(3-2*tx); sy=ty*ty*(3-2*ty)
 a=g[iy%scale,ix%scale]; b=g[iy%scale,(ix+1)%scale]; c=g[(iy+1)%scale,ix%scale]; d=g[(iy+1)%scale,(ix+1)%scale]
 return ((a*(1-sx)+b*sx)*(1-sy)+(c*(1-sx)+d*sx)*sy-.5)*amp
def save(name,a):
 Image.fromarray(np.uint8(np.clip(a,0,255)),"RGB").save(OUT/name,optimize=True)
row=(y//32)%16; col=(x//64)%8; px=x%64; py=y%32; mull=(px<3)|(py<3)|(px>=62)|(py>=30)
seed=(row*17+col*29)%23; lit=seed<8; cool=lit&((row+col)%4==0)
fac=np.empty((N,N,3),np.float32); fac[:]=(24,43,61); fac[lit]=(173,111,62); fac[cool]=(66,139,166); fac[mull]=(9,17,28)
fac+=(np.sin(xf*4*np.pi+np.sin(yf*2*np.pi)*.4)*3+noise(32,6)+noise(128,2))[...,None]; save("skyscraper_facade_albedo.png",fac)
emi=np.zeros_like(fac); emi[lit&~cool]=(92,40,12); emi[cool]=(12,62,84); emi[mull]=0; save("skyscraper_facade_emission.png",emi*.72)
grain=noise(128,12)+noise(256,5)+rng.normal(0,2,(N,N)); base=35+grain; road=np.stack((base*.83,base*.91,base),-1)
dash=(np.abs(x-N//2)<2)&((y%128)<64); road[dash]=(202,164,91); edge=(np.abs(x-38)<2)|(np.abs(x-(N-38))<2); road[edge]=(130,132,126); save("asphalt_road_albedo.png",road)
tx=(x+((y//64)%2)*32)%64; joint=(tx<3)|(y%64<3); v=67+noise(48,7)+noise(192,2.5); plaza=np.stack((v,v+6,v+15),-1); plaza[joint]=(29,36,46); save("city_plaza_albedo.png",plaza)
for p in sorted(OUT.glob("*.png")):
 im=Image.open(p)
 if im.size!=(N,N): raise SystemExit("Bad texture size: "+str(p))
 print("TEXTURE_GENERATED",p.name,im.size,p.stat().st_size)
