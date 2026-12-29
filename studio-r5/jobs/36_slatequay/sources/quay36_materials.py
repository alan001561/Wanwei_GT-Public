"""材质数据场。输出连续、周期对接的四通道物性采样，不含渲染图、贴景或网络素材。
R 为两端色阶的插值量，G/B 是切线斜率，A 为粗糙度。Blender 与 Godot 共用米制周期。
"""
from quay36_geometry import *
import numpy as np

N=256
YY,XX=np.mgrid[:N,:N].astype(np.float32)/N

def noise(r, w, h, x=XX, y=YY):
    """平滑周期值噪声。"""
    x=x*w; y=y*h
    i=np.floor(x).astype(np.int32); j=np.floor(y).astype(np.int32)
    a=x-i; b=y-j
    a=a*a*(3-2*a); b=b*b*(3-2*b)
    p=r.random((h,w),dtype=np.float32)-.5
    def v(s,t):return p[(j+t)%h,(i+s)%w]
    return ((v(0,0)*(1-a)+v(1,0)*a)*(1-b)+(v(0,1)*(1-a)+v(1,1)*a)*b)

def field(k):
    name,lo,hi,period,rough,amp,kind=MATS[k]
    rng=np.random.default_rng(3671+k*11)
    def n(w,h=None,x=XX,y=YY): return noise(rng,w,h or w,x,y)
    broad=n(4)+n(9)*.48+n(18)*.29+n(35)*.16
    grit=rng.standard_normal((N,N)).clip(-2.6,2.6)*.102
    fine=n(67)*.39+n(148)*.22+grit*.34
    ink=n(6,5)+n(16)*.35+n(38)*.20
    shift=XX+broad*.037+ink*.011
    seam=np.exp(-((n(6,3,shift,YY+ink*.04)-.088)/.018)**2)
    slope=broad*.54+fine*.48+ink*.28
    value=.49+fine*.49+broad*.38+ink*.15
    if kind in ("rock","slate","kiln","green","waterstone","sand","lime"):
        strike=YY+shift*(1 if k%2 else -1)*.019+ink*.04
        bedding=n(8,55,XX,strike)+.32*n(16,132,XX,strike)
        calcite=np.maximum(0,n(7,7)+n(27)*.44+fine*.36-.24)
        pits=(n(103)+.42*n(34)>.47).astype(float)
        rim=.11 if kind in ("slate","green","rock") else .035
        value+=calcite*.48+seam*rim+bedding*(.147 if kind!="lime" else .048)-pits*.12
        slope+=seam*.104+bedding*.28-pits*.32+calcite*.35
        if kind=="rock":
            folds=n(5,14,XX,YY+ink*.139)
            value+=folds*.29
            slope+=folds*.81
        if kind=="sand": value+=grit*.50
        if kind=="waterstone": value+=n(11)*.19
        if kind=="kiln": value-=np.clip(broad+.08,0,.6)*.17
        if kind=="lime": value+=.09
    elif kind in ("wood","lacquer","end"):
        strand=shift+ink*.043+.008*n(7,15)
        if kind=="end": strand=np.hypot(XX-.49, YY-.41)+ink*.06
        rings=np.sin(TAU*strand*23)
        band=n(76,3,strand,YY)*.42+n(135,5,strand,YY)*.28
        value=.48+ink*.17+broad*.26+band*.58+np.maximum(rings,0)**5*.105+grit*.23
        slope=band*.83+.14*ink+np.minimum(0,rings)*.09
    elif kind in ("paper","cloth","leaf"):
        weave=np.sin(TAU*XX*70)*np.cos(TAU*YY*70)
        if kind=="leaf": weave=np.cos(TAU*(YY+XX)*9)*.5
        value+=weave*(.082 if kind=="cloth" else .021)
        slope=weave*(.182 if kind=="cloth" else .064)+fine*.34
    elif kind=="glaze":
        value=.56+value*.18-seam*.042-grit*.23
        slope=.18*ink+fine*.26
    else:
        value+=np.maximum(ink-.19,0)*.26
        slope+=.29*seam
    gx=(np.roll(slope,1,axis=1)-np.roll(slope,-1,axis=1))*amp*2.8
    gy=(np.roll(slope,1,axis=0)-np.roll(slope,-1,axis=0))*amp*2.8
    roughness=rough+.105*broad+.14*fine+.085*(.52-value)
    data=np.stack((value,.5+.5*gx,.5+.5*gy,roughness),-1)
    return np.rint(data.clip(0,1)*255).astype(np.uint8)

def build():
    atlas=np.zeros((N*4,N*8,4),np.uint8)
    table=[]
    for k,m in enumerate(MATS):
        z=field(k)
        x=(k%8)*N; y=(k//8)*N
        atlas[y:y+N,x:x+N]=z
        table.append(dict(index=k,key=m[0],lo=m[1],hi=m[2],period_m=m[3],roughness=m[4],slope=m[5],type=m[-1],
                          ranges=[[int(z[:,:,i].min()),int(z[:,:,i].max())] for i in range(4)]))
    (DATA/"36_pbr.w36").write_bytes(atlas.tobytes())
    json_write(DATA/"36_materials.json",table,2)
    print("物性采样",len(MATS),N,N,"总字节",atlas.nbytes)
if __name__=="__main__": build()
