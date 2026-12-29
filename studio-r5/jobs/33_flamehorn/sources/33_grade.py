"""生成器的独立几何复查。它不替代 Godot 的行走和碰撞测试。"""
from pathlib import Path
import numpy as np
import json,struct
root=Path(__file__).resolve().parent.parent/'project'/'districts'/'glass_deep'/'33_flamehorn'
with open(root/'33_strata.bin','rb') as f:
    _,_,nx,nz=struct.unpack('<4sIII',f.read(16))
    xs=np.fromfile(f,dtype='<f4',count=nx);zs=np.fromfile(f,dtype='<f4',count=nz);F=np.fromfile(f,dtype='<f4',count=nx*nz).reshape(nz,nx)
def floor(x,z):
    i=np.clip(xs.searchsorted(x)-1,0,nx-2);j=np.clip(zs.searchsorted(z)-1,0,nz-2)
    u=(x-xs[i])/(xs[i+1]-xs[i]);v=(z-zs[j])/(zs[j+1]-zs[j])
    a=F[j,i];b=F[j,i+1];c=F[j+1,i];d=F[j+1,i+1]
    return np.where(u+v<=1,a+u*(b-a)+v*(c-a),d+(1-u)*(c-d)+(1-v)*(b-d))
meta=json.loads((root/'33_paths.json').read_text(encoding='utf8'))
for k,pts in meta['routes'].items():
    pos=np.array(pts);steps=np.diff(pos,axis=0)
    flat=(pos[:-1,None]+steps[:,None]*np.arange(24)[None,:,None]/24).reshape(-1,3)
    x,y,z=flat.T;h=floor(x,z)
    if k=='north': h[(abs(x)<=3.33)&(abs(z-8076)<=28)]=-230
    p=np.abs(np.diff(h)/np.hypot(np.diff(x),np.diff(z)));w=np.argmax(p)
    print(k,'陡坡',round(float(p[w]),4),'剖面',flat[w].round(2).tolist(),'高差最大',round(float(np.max(np.abs(y-h))),3))
for x,z,s,k,n in meta['halls']:
    u,v=np.meshgrid(np.linspace(-4,4,33),np.linspace(-5,5,33));hf=floor(x+u,z+v)
    print(n,hf.min(),hf.max())
print('营地',floor(-5,-3+8192),'香炉',floor(2,-9+8192),'守炉兽',floor(0,-42+8192))
