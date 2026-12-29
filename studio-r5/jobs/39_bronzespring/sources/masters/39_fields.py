# -*- coding: utf-8 -*-
"""九鼎的可平铺表面场。每个原件含 sRGB、线性粗糙度和切线空间法线，不依赖照片。"""
import struct, zlib, json, math
from pathlib import Path
import numpy as np

JOB = Path(__file__).resolve().parents[2]
ART = JOB/'project/districts/glass_deep/39_bronzespring/art'
N = 512
rg = np.random.default_rng(390317)
y,x = np.mgrid[0:N,0:N].astype(np.float32)/N
tau = math.tau
def clamp(v):
    return np.clip(v,0.,1.)
def color(s):
    return np.array(tuple(bytes.fromhex(s)),dtype=np.float32)/255.
def blend(c1,c2,t):
    return c1+(c2-c1)*clamp(t)[...,None]
def noise(nx,ny=None,xx=x,yy=y):
    ny = ny or nx
    a = rg.uniform(-1,1,size=(ny,nx)).astype(np.float32)
    u,v=xx*nx,yy*ny
    i,j=np.floor(u).astype(int),np.floor(v).astype(int)
    u,v=u-i,v-j
    u=u*u*(3-2*u)
    v=v*v*(3-2*v)
    return (a[j%ny,i%nx]*(1-u)+a[j%ny,(i+1)%nx]*u)*(1-v)+(a[(j+1)%ny,i%nx]*(1-u)+a[(j+1)%ny,(i+1)%nx]*u)*v
def ridges(count,distortion=0.0):
    return abs(np.sin(tau*(y*count+distortion)))
def emit(name,c,r,h,depth):
    r=clamp(r)
    p=np.dstack((clamp(c),r))
    dx=(np.roll(h,1,axis=1)-np.roll(h,-1,axis=1))*depth
    dy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*depth
    n=np.dstack((dx,dy,np.ones_like(r)))
    n=n/np.linalg.norm(n,axis=2,keepdims=True)
    data=np.rint(p*255).astype('u1').tobytes()+np.rint((n*.5+.5)*255).astype('u1').tobytes()
    (ART/('39_'+name+'.39map')).write_bytes(struct.pack('<4sII',b'Q39T',N,len(data))+zlib.compress(data,7))
    print(name,N,round(float(r.min()),3),round(float(r.max()),3),len(data))

def make_fields():
    f=noise(4)*.42+noise(9)*.32+noise(17)*.18+noise(41)*.12+noise(97)*.08
    g=noise(7)*.5+noise(22)*.28+noise(66)*.15+noise(122)*.11
    dust=noise(380)
    hammer=noise(38,46)*.42+noise(72)*.18+noise(160)*.1
    hair=clamp((noise(16,310)-.55)*4.)*clamp(noise(9,55)+.3)
    pits=clamp((noise(88)+.24*dust-.65)*4)
    patina=clamp((f+.29*g+.035*dust-.046)*5.2)
    corrosion=blend(color('1c4540'),color('6fa688'),.44+g+.22*hammer)
    copper=blend(color('603624'),color('dc9952'),.56+g*.6+.32*hammer+.1*dust)
    c=blend(copper,corrosion,patina)+.064*hair[...,None]-.115*pits[...,None]
    emit('bronze',c,.355+.39*patina+.11*hammer+.16*pits-.1*hair,.24*hammer+.055*dust+.075*hair-.17*pits+.18*patina,1.02)
    # 金属错银带上的双钩回纹。连续八组卷云与边线沿器周展开。
    ax=(x*8)%1-.5
    ay=(y*2)%1-.5
    a=np.arctan2(ay,ax)
    d=np.sqrt(ay*ay+ax*ax)
    spiral=abs(((d-.13*a/math.pi+.12)% .26)-.13)
    hook=clamp((.026-spiral)*165)*clamp((.395-d)*96)
    inlay=np.maximum(hook,clamp((.018-np.abs(np.abs(ay)-.444))*95))
    hammered=blend(color('794124'),color('f4c873'),.63+g*.48+.25*hammer)
    emit('gilt',blend(hammered,color('513325'),inlay*.88),.3+.17*inlay+.095*f+.085*dust,hammer*.14+hair*.11-inlay*.17+.028*dust,.84)
    # 开片釉沿相邻晶胞等距线析出，色料沉在裂隙。
    u=x*12+f*.27
    v=y*12+g*.3
    i=np.floor(u).astype(int)
    j=np.floor(v).astype(int)
    offsets=rg.random((12,12,2))*.88+.06
    low=np.full_like(x,100)
    high=low.copy()
    for a in (-1,0,1):
        for b in (-1,0,1):
            o=offsets[(j+b)%12,(i+a)%12]
            d=(i+a+o[:,:,0]-u)**2+(j+b+o[:,:,1]-v)**2
            high=np.minimum(high,np.maximum(low,d))
            low=np.minimum(low,d)
    crack=clamp((.036-high+low)*30)
    emit('glaze',blend(color('90afa5'),color('fffbe4'),.78+f*.24+.09*g-.42*crack),.228+.106*crack+.076*f+.022*hammer,.025*hammer+.09*g-.043*crack,.72)
    # 层理沿沉积方向弯折，近看有两组氧化矿线和云母。
    bands=noise(9,56,x,y+.05*g+.025*f)
    seam=clamp((.047-ridges(3,.6*g+.24*f+.021*hammer))*24)
    stone=blend(color('3a4048'),color('92918b'),.51+.43*f+.26*g+.23*bands+.091*dust)
    emit('slate',blend(stone,color('bea680'),seam*.37)-.068*pits[...,None],.78+g*.15+.067*dust+.056*bands,.29*f+.26*g+.21*bands-.132*pits+.067*dust+.115*seam,1.17)
    vein=clamp((.15-ridges(4,.34*f+.08*g))*6.)
    pale=blend(color('907358'),color('ead8a8'),.58+.36*f+.23*g+.125*hammer)
    emit('travertine',blend(pale,color('b99460'),vein*.41)-.13*pits[...,None],.69+.13*f+.08*dust,.335*g+.16*hammer+.055*dust-.16*pits+.125*vein,.85)
    grain=noise(4,110,x,y+.033*f+.017*g)
    stripes=ridges(18,1.9*f+.41*g+.076*hammer)
    fiber=noise(8,299)
    cedar=blend(color('3c2020'),color('ba5c32'),.52+.19*f+.18*grain+.19*stripes+.124*fiber)
    emit('cedar',cedar,.57+.16*grain+.104*g,.17*f+.094*stripes+.131*grain+.108*fiber,.98)
    soot=noise(11,52)
    tile=blend(color('192636'),color('4d6968'),.54+.56*f+.142*soot+.077*dust)
    emit('tile',tile,.466+.17*f+.066*dust,.14*hammer+.074*dust+.235*soot,.87)
    weave=np.sin(x*128*tau)*np.cos(y*128*tau)
    silk=blend(color('ba9481'),color('fff9d7'),.75+.22*g+.192*weave+.066*dust)
    emit('silk',silk,.695+.15*g+.081*weave,.077*weave+.13*g,.72)
    leaf=blend(color('66845b'),color('d9d88e'),.47+.34*g+.28*f+.118*bands)
    emit('leaf',leaf,.55+.15*g,.11*f+.137*bands+.027*dust,.72)
    # 每块青石的缺口、干缝与倒角高度在同一采样场，不另盖黑色线框。
    v=y*6+.014*g+.003*dust
    u=x*3+np.floor(v)*.5+.016*f+.004*dust
    joint=np.minimum(abs(u-np.round(u))*2,abs(v-np.round(v)))
    bevel=clamp((joint-.008)/.047)
    mortar=clamp((.024-joint)/.014)
    hashstone=rg.random((6,3))[np.floor(v).astype(int)%6,np.floor(u).astype(int)%3]
    moss=clamp((g+.26*hammer+.044*dust-.12)*7)*clamp((.114-joint)*11)
    pave=blend(color('505354'),color('b0aa92'),.41+.41*hashstone+.24*f+.13*g+.088*hammer+.067*dust)
    pave+=((1-bevel)*.083-.084*pits)[...,None]
    pave=blend(pave,color('323738'),mortar*.96)
    emit('pave',blend(pave,color('758152'),moss*.71),.72+.11*g+.133*mortar+.067*dust,.15*g+.11*hammer+.041*dust+.365*bevel-.127*pits,.96)

if __name__=='__main__':
    make_fields()
