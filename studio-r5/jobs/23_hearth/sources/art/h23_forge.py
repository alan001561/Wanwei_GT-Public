"""万灶地京的米制母件与分块编译器。只依赖 Python 标准库。

模型局部 +Z 为正脸，+Y 朝上。打包的每个组拥有独立偏移和校验。
顶点只在同一平面内共享。平面转折处保留硬法线，顶点 UV 以米计。
"""
from array import array
from collections import Counter
from contextlib import contextmanager
from hashlib import sha256
from math import *
from pathlib import Path
from random import Random
from tempfile import NamedTemporaryFile
import json
import sys
import zlib

ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / 'project' / 'districts' / 'glass_deep' / '23_hearth'
ZERO = (0, 0, 0)
UP = (0, 1, 0)
DOWN = (0, -1, 0)
FRONT = (0, 0, 1)
RIGHT = (1, 0, 0)
SEED = 230572
rand = Random(SEED)

# 材质类型与 sRGB 底色。釉层、刀痕、缝隙和湿润反射在本组着色器中处理。
SLATE, ROCK, WOOD, TILE, BRASS, RICE, GLOW, LEAF, WATER, GEM, CLOTH, FOOD, CERAMIC, COAL, DIRT, GLASS, INK = range(17)
PAVING=(SLATE,0x6d8290)
BASALT=(ROCK,0x47566a)
LIME=(ROCK,0xc2aaa0)
INDIGO=(ROCK,0x313957)
MUD=(DIRT,0x503d42)
RED=(WOOD,0x9a4336)
TEAK=(WOOD,0x6b3531)
HONEY=(WOOD,0xc38145)
DARK=(WOOD,0x402738)
JADE=(TILE,0x286568)
PEACOCK=(TILE,0x345579)
BRONZE=(BRASS,0xbe7741)
GOLD=(BRASS,0xf1b654)
BLACK=(BRASS,0x3a3545)
PAPER=(RICE,0xe6b787)
LIT=(GLOW,0xffb458)
CITRON=(GLOW,0xffda89)
EMBER=(COAL,0xff5835)
JADE_FIRE=(GLOW,0x6fe0cc)
LAGOON=(WATER,0x246077)
NIGHT=(GEM,0xb5f1ef)
SILK=(CLOTH,0xc33c2a)
TEAL=(CLOTH,0x1d9390)
CELADON=(CERAMIC,0x75b6a2)
PORCELAIN=(CERAMIC,0xffe1b5)
RUSSET=(CERAMIC,0xab442f)
IVORY=(FOOD,0xffebbf)

def add(a,b):
    return a[0]+b[0], a[1]+b[1], a[2]+b[2]

def sub(a,b):
    return a[0]-b[0], a[1]-b[1], a[2]-b[2]

def mul(a,k):
    return a[0]*k,a[1]*k,a[2]*k

def dot(a,b):
    return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]

def cross(a,b):
    return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])

def nrm(a):
    return mul(a,1/max(1e-12,sqrt(dot(a,a))))

def mix(a,b,t):
    return add(mul(a,1-t),mul(b,t))

def rot(p,c,s):
    return p[0]*c+p[2]*s, p[1], -p[0]*s+p[2]*c

def vary(mat,f):
    k,col=mat
    out=0
    for i in [0,8,16]:
        out |= min(255,max(0,round(((col>>i)&255)*f)))<<i
    return k,out

def rounded(p):
    return [round(x,5) for x in p]

class Surface:
    def __init__(self):
        self.p=array('f')
        self.n=array('f')
        self.uv=array('f')
        self.pigment=array('f')
        self.tri=array('i')

    def face(self,points,n,tex,mat):
        start=len(self.p)//3
        k,col=mat
        rgb=(col>>8, k*256+(col&255))
        for p,uv in zip(points,tex):
            self.p.extend(p)
            self.n.extend(n)
            self.uv.extend(uv)
            self.pigment.extend(rgb)
        for i in range(1,len(points)-1):
            # Godot 的正面顶点顺序为顺时针。
            self.tri.extend((start,start+i+1,start+i))

class Forge:
    def __init__(self):
        self.o=ZERO
        self.yaw=0.0
        self.c,self.s=1.0,0.0
        self.tag='city'
        self.key=(0,0)
        self.parts={}
        self.data={k:[] for k in ['groups','floors','blocks','links','sites','buildings','stories','ports','seats','cues','lanterns','volumes','views','recipes','trails']}
        self.data.update(contract='GT-D1.0',owner='23_hearth',origin=[0,0,0],spawn=[-32,-228,116],home=[-32,-228,124],revision=5)
        self.face_count=0

    def pos(self,p):
        return add(self.o,rot(p,self.c,self.s))

    @contextmanager
    def at(self,p=ZERO,yaw=0.,tag=None,chunk=True):
        current=(self.o,self.yaw,self.c,self.s,self.tag,self.key)
        self.o=self.pos(p)
        self.yaw+=yaw
        self.c,self.s=cos(self.yaw),sin(self.yaw)
        if tag is not None:
            self.tag=tag
        if chunk and not self.tag.startswith('obj_'):
            scale=44 if abs(self.o[0])<210 and abs(self.o[2])<210 else 128
            self.key=(scale,floor(self.o[0]/scale),floor(self.o[2]/scale))
        try:
            yield self
        finally:
            self.o,self.yaw,self.c,self.s,self.tag,self.key=current

    def poly(self,v,mat,normal=None,uv=None):
        u=sub(v[1],v[0])
        n=cross(u,sub(v[2],v[0]))
        if dot(n,n)<1e-18:
            return
        n=nrm(n)
        if uv is None:
            a=nrm(u)
            b=cross(n,a)
            uv=[(dot(sub(p,v[0]),a),dot(sub(p,v[0]),b)) for p in v]
        if normal is not None and dot(n,normal)<0:
            v=v[::-1]
            uv=uv[::-1]
            n=mul(n,-1)
        key=(self.tag,self.key)
        if key not in self.parts:
            self.parts[key]=Surface()
        self.parts[key].face([self.pos(p) for p in v],rot(n,self.c,self.s),uv,mat)
        self.face_count+=1

    def block(self,p,size,what='wall',occlude=False):
        self.data['blocks'].append([rounded(self.pos(p)),rounded(size),round(self.yaw,7),what,int(occlude)])

    def box(self,p,size,mat,hard=None,occ=False,open_bottom=False):
        x,y,z=p
        a,b,c=mul(size,0.5)
        v=[(x+i*a,y+j*b,z+k*c) for i,j,k in [(-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1),(-1,1,-1),(1,1,-1),(1,1,1),(-1,1,1)]]
        for j,ids in enumerate(((4,7,6,5),(0,1,2,3),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0))):
            if open_bottom and j==1:
                continue
            self.poly([v[i] for i in ids],mat)
        if hard:
            self.block(p,size,hard,occ)

    def spar(self,a,b,w,d,mat,axis=UP):
        direct=nrm(sub(b,a))
        if abs(dot(direct,axis))>0.999:
            axis=FRONT
        u=mul(nrm(cross(direct,axis)),w*.5)
        v=mul(nrm(cross(direct,u)),d*.5)
        loop=[add(mul(u,i),mul(v,j)) for i,j in [(1,1),(-1,1),(-1,-1),(1,-1)]]
        for i in range(4):
            e,f=loop[i-1],loop[i]
            self.poly([add(a,e),add(a,f),add(b,f),add(b,e)],mat,add(e,f))
        self.poly([add(a,v0) for v0 in loop],mat,mul(direct,-1))
        self.poly([add(b,v0) for v0 in loop],mat,direct)

    def lathe(self,p,profile,mat,n=12,sc=(1,1),offset=0):
        """旋坯剖面从底向上，沿内壁返回可得开口器皿。"""
        angles=[(cos(offset+tau*i/n)*sc[0],sin(offset+tau*i/n)*sc[1]) for i in range(n)]
        rings=[[add(p,(c*r,y,s*r)) for c,s in angles] for y,r in profile]
        for j in range(1,len(profile)):
            y0,r0=profile[j-1]
            y1,r1=profile[j]
            pigment=mat[j-1] if isinstance(mat,list) else mat
            if pigment is None:
                continue
            for i in range(n):
                v=[rings[j-1][i-1],rings[j][i-1],rings[j][i],rings[j-1][i]]
                if r0==0:
                    v=v[:3]
                elif r1==0:
                    v=[v[0],v[1],v[3]]
                self.poly(v,pigment)

    def oval(self,p,scale,mat,n=8,rings=4):
        self.lathe(p,[(-cos(pi*i/rings)*scale[1],0 if i in [0,rings] else sin(pi*i/rings)) for i in range(rings+1)],mat,n,(scale[0],scale[2]))

    def ring(self,p,r,t,mat,n=18,sc=(1,1)):
        self.lathe(p,[(-t,r),(0,r+t),(t,r),(0,r-t),(-t,r)],mat,n,sc)

    def floor(self,a,b,c,d,mat=PAVING,zone='slab'):
        # 三维查询、物理碰撞与可见地坪严格共用 AC 对角线。
        v=[self.pos(p) for p in (a,b,c,d)]
        self.data['floors'].append([zone]+[rounded(p) for p in v])
        for i in [1,2]:
            self.poly([(a,b,c,d)[j] for j in (0,i,i+1)],mat,UP,[(v[j][0],v[j][2]) for j in (0,i,i+1)])

    def place(self,kind,token,p,title,**extra):
        e=dict(kind=kind,id='23_hearth_'+token,position=rounded(self.pos(p)),title=title,**extra)
        self.data['sites'].append(e)
        return e

    def save(self):
        assert sys.byteorder=='little' and array('f').itemsize==4 and array('i').itemsize==4
        if (ROOT/'ready.json').is_file():
            raise RuntimeError('固定版不可原地重编，请在本组工作副本中执行。')
        DEST.mkdir(exist_ok=True,parents=True)
        stats=Counter()
        path=DEST/'23_hearth.meshbin'
        # 写入同目录的新文件再换入。已封版的同卷硬链接仍指向旧的只读内容。
        with NamedTemporaryFile('wb',dir=DEST,prefix='23_hearth_mesh_',suffix='.next',delete=False) as file:
            staged=Path(file.name)
            file.write(b'W23H\x05\x00\x00\x00')
            for (tag,cell),s in sorted(self.parts.items()):
                v=len(s.p)//3
                k=len(s.tri)
                assert v==len(s.n)//3==len(s.uv)//2==len(s.pigment)//2
                assert min(s.tri)>=0 and max(s.tri)<v and k%3==0
                lo=tuple(min(s.p[i::3]) for i in range(3))
                hi=tuple(max(s.p[i::3]) for i in range(3))
                if not tag.startswith('obj_'):
                    for i,(a,b) in enumerate([(-2048,2048),(-680,-96.01),(-2048,2048)]):
                        assert a-1e-4<=lo[i]<=hi[i]<=b+1e-4,(tag,cell,i,lo,hi)
                block=b''.join(a.tobytes() for a in [s.p,s.n,s.uv,s.pigment,s.tri])
                blob=zlib.compress(block,5)
                self.data['groups'].append(dict(kind=tag,cell=cell,lo=rounded(lo),hi=rounded(hi),offset=file.tell(),packed=len(blob),bytes=len(block),n=v,k=k,digest=sha256(block).hexdigest()))
                file.write(blob)
                stats[tag]+=k//3
        self.data['mesh_sha256']=sha256(staged.read_bytes()).hexdigest()
        jpath=DEST/'23_hearth.atlas23'
        with NamedTemporaryFile('w',dir=DEST,prefix='23_hearth_map_',suffix='.next',encoding='utf8',delete=False) as index:
            pending=Path(index.name)
            index.write(json.dumps(self.data,ensure_ascii=False,separators=(',',':')))
        staged.replace(path)
        pending.replace(jpath)
        print('三角面',sum(stats.values()),'组',len(self.parts),'压缩字节',path.stat().st_size)
        print('分类',dict(stats))
        print('几何摘要',self.data['mesh_sha256'])
        print('记录',{k:len(v) for k,v in self.data.items() if isinstance(v,list)})

g=Forge()
