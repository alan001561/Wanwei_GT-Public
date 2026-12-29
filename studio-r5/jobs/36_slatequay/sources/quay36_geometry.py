"""青砖万阶埠。米制母件工坊，右手 Y 向上，顶面以底座中心为原点。
本文件的数据同时供应 Blender 可编辑母件和 Godot ArrayMesh，避免重复转轴。
"""
from math import sin, cos, sqrt, pi, atan2, hypot, floor, ceil
from pathlib import Path
from random import Random
import json, struct, zlib, os
from array import array

ROOT = Path(__file__).resolve().parents[1]
if (ROOT/"ready.json").exists():
    raise RuntimeError("请在独立还原的制作副本中编修。")
RUN = ROOT / "project/districts/glass_deep/36_slatequay"
DATA = RUN / "data"
DATA.mkdir(parents=True, exist_ok=True)
KEY = "36_slatequay_"
TAU = pi * 2
U = (0, 1, 0)
X = (1, 0, 0)
Z = (0, 0, 1)

# 标识、色阶的两端（sRGB）、米制纹理周期、粗糙度、法线强度、纹理类型
MATS = [
    ("deep_slate_01","323d46","86918c",2.12,.64,.17,"slate"),
    ("36_river_clay","4b5955","a4aba0",1.48,.60,.15,"waterstone"),
    ("36_iron_sand","5a4239","b29574",1.80,.76,.20,"sand"),
    ("36_shell_lime","868170","d8cbb1",1.72,.81,.18,"lime"),
    ("36_blue_fired","283541","69798a",1.38,.68,.20,"kiln"),
    ("36_reed_green","314444","718779",1.12,.52,.14,"green"),
    ("36_black_grout","172329","485050",.83,.88,.22,"sand"),
    ("36_cedar_dark","321d1c","925239",1.90,.66,.11,"wood"),
    ("36_worn_oak","684531","c79562",1.66,.56,.15,"wood"),
    ("36_bamboo","8c5824","efd28a",.68,.47,.095,"wood"),
    ("36_oiled_red","691f13","c96038",1.00,.41,.075,"lacquer"),
    ("36_aged_copper","4c4232","bf9761",.52,.44,.11,"metal"),
    ("36_glaze","9aa792","ece4c8",.33,.23,.046,"glaze"),
    ("36_indigo","183347","446676",.71,.91,.11,"cloth"),
    ("36_paper_light","eb772a","ffdc84",.72,.72,.038,"paper"),
    ("36_celadon_leaf","173b36","669466",.84,.78,.11,"leaf"),
    ("36_sprout","57763d","b8be58",.35,.68,.12,"leaf"),
    ("36_lichen","4f572e","abb05c",.21,.95,.14,"leaf"),
    ("36_wet_rock","17272f","536467",4.00,.83,.34,"rock"),
    ("36_ochre_vein","413732","9a7156",3.70,.77,.32,"rock"),
    ("36_silk_cream","99916f","ffdfa7",.66,.88,.09,"cloth"),
    ("36_ink","18242c","243b45",.63,.56,.07,"paper"),
    ("36_shoot_meat","d2ac67","fff1be",.36,.53,.10,"paper"),
    ("36_water_jar","264748","63958c",.51,.28,.06,"glaze"),
    ("36_cinnabar","9f3518","ee7636",.19,.47,.09,"paper"),
    ("36_bright_brass","886335","ffd484",.48,.33,.09,"metal"),
    ("36_mud_bank","332f2b","7e6547",2.80,.87,.22,"sand"),
    ("36_pearl","ffe29c","fff3cc",.30,.41,.03,"glaze"),
    ("36_timber_end","46261a","ad6e40",.73,.72,.19,"end"),
    ("36_pine","0e2a28","38614b",1.10,.87,.12,"leaf"),
    ("36_moon_tile","263544","5f6974",.97,.54,.15,"kiln"),
    ("36_mineral","296573","7eb3a0",2.67,.36,.12,"rock"),
]

def add(a,b): return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def sub(a,b): return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def mul(a,f): return (a[0]*f, a[1]*f, a[2]*f)
def dot(a,b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def length(a): return sqrt(dot(a,a))
def norm(a): return mul(a,1/max(length(a),1e-10))
def mix(a,b,t): return add(a,mul(sub(b,a),t))
def move(a,d,v): return add(a,mul(d,v))
def yaw(a,r): return (cos(r)*a[0]+sin(r)*a[2],a[1],-sin(r)*a[0]+cos(r)*a[2])
def radial(r,y,a): return (r*cos(a),y,r*sin(a))
def rcol(v): return max(.02,min(.999,v))
def json_write(path, data, indent=None):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=indent, separators=(",",":") if not indent else None)+"\n",encoding="utf-8")

def mat_uv(coords, n, mat, seed):
    # 纵向构件随木纹，石材取物理尺度。接缝处沿同一面选主轴。
    k = max(range(3), key=lambda j: abs(n[j]))
    a,b = [(2,1),(0,2),(0,1)][k]
    scale = 1.0 / MATS[mat][3]
    return [(p[a]*scale + seed*.72, p[b]*scale + seed*.33) for p in coords]

class Mesh36:
    def __init__(self, low=False, seed=3601):
        self.low = low
        self.r = Random(seed)
        self.p, self.n, self.uv, self.c, self.f = (array(t) for t in 'ffffI')
        self.hooks={}
        self.info={}
        self.pieces=[]
    def __bool__(self): return len(self.f)>0
    def mark(self, name, p): self.hooks[KEY+name]=p
    def face(self, pts, mat, shade=.85, normal=None, uv=None, seed=0, smooth=None, flag=0):
        # 创作时逆时针；序列化只在 Godot 三角表反一次。
        v=len(self.p)//3
        n=norm(cross(sub(pts[1],pts[0]),sub(pts[2],pts[0])))
        if dot(n,n)<.5: return
        rev=normal is not None and dot(n,normal)<0
        if rev: n=mul(n,-1)
        coords=uv if uv is not None else mat_uv(pts,n,mat,seed)
        for j,(p,u) in enumerate(zip(pts,coords)):
            self.p.extend(p)
            self.n.extend(smooth[j] if smooth is not None else n)
            self.uv.extend(u)
            self.c.extend((mat/255.,rcol(shade[j] if isinstance(shade,(list,tuple)) else shade),seed%1.,flag/255.))
        for i in range(1,len(pts)-1):
            self.f.extend((v,v+i+1,v+i) if rev else (v,v+i,v+i+1))
    def join(self, a, b, mat, shade=.85, flip=False, seed=0, closed=True, flag=0):
        for i in range(len(a)-(0 if closed else 1)):
            j=(i+1)%len(a)
            pts=[a[i],b[i],b[j],a[j]]
            self.face(pts[::-1] if flip else pts,mat,shade,seed=seed,flag=flag)
    def slab(self, center, dims, mat, bevel=.014, rot=0, shade=.86, rough=0, chips=0, flag=0, seam=0):
        """八角截面，多段收棱。可选崩边，向内切进短边中部。"""
        x,y,z=center
        a,b,c=[v*.5 for v in dims]
        f=min(a*.38,b*.75,c*.38,bevel)
        k=max(.0002,min(a*.39,c*.39, f*1.36+rough*.25))
        seed=self.r.random()
        if self.low:
            f=0
            k=0
        if k>0:
            raw=[(-a+k,-c),(a-k,-c),(a,-c+k),(a,c-k),(a-k,c),(-a+k,c),(-a,c-k),(-a,-c+k)]
            if chips:
                u=self.r.uniform(-a*.43,a*.43)
                w=min(a*.14,.073+rough)
                raw[5:5]=[(u+w,c),(u+w*.46,c-w*.64),(u-w*.25,c-w*.49),(u-w,c)]
        else:
            raw=[(-a,-c),(a,-c),(a,c),(-a,c)]
        def ring(h, inset):
            arr=[]
            for dx,dz in raw:
                jitter=self.r.random()*rough if rough and not self.low else 0
                sx = dx*(1-(inset+jitter)/a)
                sz = dz*(1-(inset+.6*jitter)/c)
                if seam: sz+=seam*sx
                arr.append(add(center,yaw((sx,h,sz),rot)))
            return arr
        levels=[(-b,f*.42),(-b+.68*f,0),(b-f,0),(b-f*.27,f*.32),(b,f)] if f else [(-b,0),(b,0)]
        rings=[ring(*v) for v in levels]
        if chips and not self.low:
            # 崩角边界为凹多边形。扇心对准缺口，避免靠外侧缺口与板心近共线，
            # 在远离入口的单精度坐标上翻成反向小三角。
            pivot=add(center,yaw((u,0,0),rot))
            for i,p in enumerate(rings[0]):
                self.face([move(pivot,U,-b),p,rings[0][(i+1)%len(raw)]],mat,shade*.61,(0,-1,0),seed=seed)
        else:self.face(rings[0],mat,shade*.61,(0,-1,0),seed=seed)
        for i in range(1,len(rings)):
            self.join(rings[i-1],rings[i],mat,shade*(.788+.19*i/len(rings)),seed=seed,flag=flag)
        if chips and not self.low:
            for i,p in enumerate(rings[-1]):
                self.face([move(pivot,U,b),p,rings[-1][(i+1)%len(raw)]],mat,shade,U,seed=seed,flag=flag)
        else:
            self.face(rings[-1],mat,shade,U,seed=seed,flag=flag)
    def lathe(self, base, profile, mat, steps=20, shade=.86, shift=0, closed=True, scale=(1,1), reverse=False):
        """(高、半径) 切片，支持内壁、釉足与喇叭口。"""
        n=max(5,steps//2) if self.low else steps
        rings=[]
        seed=self.r.random()
        for y,r in profile:
            rings.append([add(base,(r*cos(TAU*i/n+shift)*scale[0],y,r*sin(TAU*i/n+shift)*scale[1])) for i in range(n)])
        for i in range(1,len(rings)):
            self.join(rings[i-1],rings[i],mat,shade*(.92+.08*i/len(rings)),reverse,seed=seed)
        if closed:
            self.face(rings[0], mat,shade*.6,(0,-1,0),seed=seed)
            self.face(rings[-1], mat,shade,U,seed=seed)
    def rod(self, a, b, radius, mat, sides=8, shade=.88, tip=None, cap=True):
        if length(sub(a,b))<1e-6: return
        d=norm(sub(b,a))
        ex=norm(cross(d,U if abs(d[1])<.96 else Z))
        ez=cross(ex,d)
        seg=max(4,sides//2) if self.low else sides
        t=radius if tip==None else tip
        rr=[[move(move(p,ex,r*cos(i*TAU/seg)),ez,r*sin(i*TAU/seg)) for i in range(seg)] for r,p in ((radius,a),(t,b))]
        seed=self.r.random()
        self.join(rr[0],rr[1],mat,shade,seed=seed)
        if cap:
            self.face(rr[0],mat,shade*.84,mul(d,-1),seed=seed)
            self.face(rr[1],mat,shade,d,seed=seed)
    def timber(self, a, b, w, h, mat, shade=.86):
        d=norm(sub(b,a))
        ex=norm(cross(d,U if abs(d[1])<.95 else Z))
        ez=cross(ex,d)
        rings=[[move(move(p,ex,w*s*.5),ez,h*t*.5) for s,t in ((-1,-1),(1,-1),(1,1),(-1,1))] for p in (a,b)]
        seed=self.r.random()
        self.join(*rings,mat,shade,seed=seed)
        self.face(rings[0],mat,shade*.75,mul(d,-1),seed=seed)
        self.face(rings[1],mat,shade*.83,d,seed=seed)
    def cord(self, points, radius, mat, sides=7, shade=.85, loop=False):
        rr=[]
        n=len(points)
        ex=None
        old_dir=None
        for i,p in enumerate(points):
            d=norm(sub(points[(i+1)%n if loop else min(i+1,n-1)],points[i-1 if i>0 or loop else 0]))
            if ex is None:
                ex=norm(cross(d,U if abs(d[1])<.92 else Z))
            else:
                # 沿曲线平行运输截面，过直角不翻转。
                axis=cross(old_dir,d)
                ex=norm(add(add(ex,cross(axis,ex)),mul(cross(axis,cross(axis,ex)),1/max(1e-7,1+dot(old_dir,d)))))
            old_dir=d
            ez=cross(ex,d)
            rr.append([move(move(p,ex,radius*cos(k*TAU/sides)),ez,radius*sin(k*TAU/sides)) for k in range(sides)])
        for i in range(0 if loop else 1,n): self.join(rr[i-1],rr[i],mat,shade,seed=.36)
        if not loop:
            self.face(rr[0],mat,shade,sub(points[0],points[1]))
            self.face(rr[-1],mat,shade,sub(points[-1],points[-2]))
    def hoop(self,p,r,t,mat,n=24,shade=.89):
        if self.low: n=max(7,n//2)
        self.cord([add(p,radial(r,0,TAU*i/n)) for i in range(n)],t,mat,4 if self.low else 6,shade,True)
    def leaf(self, p, q, r, width, mat, bend=.02):
        d=norm(sub(r,p))
        s=norm(cross(d,Z if abs(d[1])>.9 else U))
        center=move(q,U,bend)
        for a in (-1,1):
            edge=move(q,s,a*width)
            self.face([p,center,edge],mat,.71+.07*a,U)
            self.face([center,r,edge],mat,.93+.055*a,U)
    def bake(self, other, pos=(0,0,0), rot=0, scale=(1,1,1)):
        # 复制已经建立的部件。不把缩放写回原件。
        v=len(self.p)//3
        sx,sy,sz=scale
        for i in range(0,len(other.p),3):
            x,y,z=other.p[i:i+3]
            dx,dy,dz=other.n[i:i+3]
            self.p.extend(add(pos,yaw((x*sx,y*sy,z*sz),rot)))
            self.n.extend(norm(yaw((dx/sx,dy/sy,dz/sz),rot)))
        self.uv.extend(other.uv); self.c.extend(other.c)
        self.f.extend(v+i for i in other.f)
    def bounds(self):
        return [[round(fun(self.p[i::3]),5) for i in range(3)] for fun in (min,max)]
    def encode(self):
        # Godot 的正面定义为顺时针。
        t=self.f[:]
        t[1::3],t[2::3]=self.f[2::3],self.f[1::3]
        return b''.join(x.tobytes() for x in [self.p,self.n,self.uv,self.c,t])

class Archive36:
    """小型只读顺序容器。几何通过偏移寻址，运行时仅展开视野中的对象。"""
    def __init__(self, name):
        self.file=(DATA/("36_"+name+".w36")).open("wb")
        self.file.write(b"SQ36M01\n")
        self.index={}
        self.name=name
    def write(self, key, mesh):
        assert key not in self.index and mesh
        data=mesh.encode()
        packed=zlib.compress(data,3)
        self.index[key]=[self.file.tell(),len(packed),len(mesh.p)//3,len(mesh.f),mesh.bounds()]
        self.file.write(packed)
    def close(self):
        self.file.close()
        json_write(DATA/("36_"+self.name+".json"),self.index)
