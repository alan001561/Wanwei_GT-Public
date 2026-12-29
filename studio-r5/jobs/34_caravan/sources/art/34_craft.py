"""枣灯驿道的米制工艺母件。由 Blender 后台执行，先在 Y 向上空间造型。

最终编辑文件沿 Blender Z 向上放样，所有物件保留自己的挂点。
每个材质内的 34_surface 供游戏按木、绢、铜、釉等重新着色。
"""
from math import sin, cos, sqrt, tau, pi, radians, atan2
from pathlib import Path
from random import Random
from mathutils import Vector, Matrix
import sys
import bpy
import struct
import json
import time

ROOT = Path(__file__).resolve().parents[2]
STAGE = ROOT / '.local' / 'art34'
STAGE.mkdir(exist_ok=True, parents=True)
SOURCE = ROOT / 'sources' / 'masters' / '34_枣灯工坊.blend'
REPORT = ROOT / 'proof' / '34_masters.json'
V = Vector
Y = V((0,1,0))
X = V((1,0,0))
Z = V((0,0,1))
OR = V((0,0,0))
WALNUT = '693729'
WOOD = 'a55c33'
HEART = 'ca8048'
TEA = '482b29'
PINE = 'e1a65f'
CANE = 'c88746'
DARK = '272439'
GOLD = 'dca056'
JET = '435067'
INDIGO = '244760'
PETROL = '226a72'
BLUE = '478b99'
PLUM = '8e2838'
RED = 'ca3b30'
PEACH = 'f37440'
CREAM = 'ffe3a0'
JM = 'ffab40'
PAPER = 'ffcd69'
SAND = 'e9bc75'
MOSS = '638366'
WHITE = 'fff4ce'
MEM = {}
MAT = {}
NAMES = ['层岩','榆木','锤铜','织物','青釉','灯纸','焦木','土坡','河床','长绒','叶片','透光玛瑙',
         '陶土','枣皮','糯米','砖灰','筒瓦','绣线','草绳','溪水','炉火','辙石','山土','岩脉','远景','长毛','尾穗','风幡','萤灯']
if '--reexport' not in sys.argv:
    bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 1.0
bpy.context.preferences.filepaths.save_version = 0

def col(name):
    return tuple(int(name[i:i+2], 16)/255.0 for i in (0,2,4))

def material(code, color):
    key = (code, color)
    if key not in MAT:
        m = bpy.data.materials.new('34_%02d_%s_%s'%(code,NAMES[code],color))
        m['34_surface'] = code
        m['34_pigment'] = color
        rgb = tuple(pow(v,2.2) for v in col(color))
        m.diffuse_color = (*rgb,1)
        m.use_nodes = True
        node = m.node_tree.nodes.get('Principled BSDF')
        node.inputs['Base Color'].default_value = (*rgb,1)
        node.inputs['Roughness'].default_value = {2:.32,4:.24,13:.33,16:.36,3:.82,18:.91}.get(code,.66)
        node.inputs['Metallic'].default_value = .78 if code==2 else .015
        if code in (5,11,20,28):
            node.inputs['Emission Color'].default_value = (*rgb,1)
            node.inputs['Emission Strength'].default_value = .82 if code==5 else .45
        MAT[key] = m
    return MAT[key]

def vec(v):
    return V(v) if not isinstance(v,Vector) else v.copy()

def sr(t):
    return t*t*(3-2*t)

def circ(c,r,n,axis='y',start=0,end=tau):
    c=vec(c)
    u,v={'x':(Y,Z),'y':(X,-Z),'z':(X,Y)}[axis]
    return [c+r*(u*cos(t)+v*sin(t)) for t in (start+(end-start)*j/n for j in range(n+1))]

def cubic(a,b,c,d,n=10):
    a,b,c,d=map(vec,(a,b,c,d))
    return [(1-t)**3*a+3*t*(1-t)**2*b+3*t*t*(1-t)*c+t**3*d for t in (i/n for i in range(n+1))]

def export(obj):
    """取实际 Blender 网格，转回 Godot 米制并反转索引。"""
    name=obj.name.removeprefix('34_')
    mesh=obj.data
    mesh.calc_loop_triangles()
    coords=mesh.vertices
    uvdata=mesh.uv_layers['34_织纹'].data
    normals=mesh.corner_normals
    buffer=bytearray()
    ids=[]
    table={}
    minimum=[1000]*3
    maximum=[-1000]*3
    stats={}
    mats=[]
    for slot in mesh.materials:
        sid=slot['34_surface']
        rgb=col(slot['34_pigment'])
        mats.append((rgb,sid))
    for tri in mesh.loop_triangles:
        rgb,sid=mats[tri.material_index]
        stats[sid]=stats.get(sid,0)+1
        if tri.area < 1.e-10:
            raise ValueError((obj.name,tri.index,'退化三角形'))
        for i in (0,2,1):
            li=tri.loops[i]
            k=tri.vertices[i]
            n=normals[li].vector
            uv=uvdata[li].uv
            key=(k,tri.material_index,round(n.x,5),round(n.y,5),round(n.z,5),round(uv.x,5),round(uv.y,5))
            if key not in table:
                p=coords[k].co
                xyz=(p.x,p.z,-p.y)
                for ax,val in enumerate(xyz):
                    minimum[ax]=min(minimum[ax],val)
                    maximum[ax]=max(maximum[ax],val)
                table[key]=len(table)
                buffer.extend(struct.pack('<14f',*xyz,n.x,n.z,-n.y,*rgb,1.,uv.x,uv.y,float(sid),0.))
            ids.append(table[key])
    with (STAGE / ('34_'+name+'.loom')).open('wb') as f:
        f.write(struct.pack('<4sII',b'LM34',len(table),len(ids)))
        f.write(buffer)
        f.write(struct.pack('<%dI'%len(ids),*ids))
    MEM[name]={'原点':obj['34_origin'],'工艺':obj['34_story'],'顶点':len(table),'三角形':len(ids)//3,
               '最小':[round(v,5) for v in minimum],'最大':[round(v,5) for v in maximum],
               '分材质三角':{NAMES[i]:v for i,v in stats.items()}}

class Craft:
    def __init__(self,name,story,origin='底面中心',group='01_灶头'):
        self.name=name
        self.story=story
        self.origin=origin
        self.group='34_'+group
        self.verts=[]
        self.faces=[]
        self.uvs=[]
        self.slots={}
        self.codes=[]
        self.smooth=[]
        self.roll=Matrix.Identity(4)
        self.r=Random(name)

    def transform(self,t=(0,0,0),yaw=0,pitch=0,bank=0):
        self.roll=Matrix.Translation(V(t)) @ Matrix.Rotation(yaw,4,'Y') @ Matrix.Rotation(pitch,4,'X') @ Matrix.Rotation(bank,4,'Z')

    def v(self,p):
        p=self.roll @ vec(p)
        self.verts.append((p.x,-p.z,p.y))
        return len(self.verts)-1

    def face(self,f,tint,sid=1,smooth=False,uv=None):
        if (sid,tint) not in self.slots:
            self.slots[(sid,tint)]=len(self.slots)
        self.faces.append(f)
        self.codes.append(self.slots[(sid,tint)])
        self.smooth.append(smooth)
        if uv is None:
            a=V(self.verts[f[0]])
            u=(V(self.verts[f[1]])-a).normalized()
            w=u.cross(V(self.verts[f[-1]])-a).normalized()
            b=w.cross(u)
            uv=[((V(self.verts[k])-a).dot(u),(V(self.verts[k])-a).dot(b)) for k in f]
        self.uvs.extend(uv)

    def grid(self,rings,color,sid,smooth=True,close=False,endcaps=False,range_u=1.,range_v=1.):
        n=len(rings[0])
        m=len(rings)
        ids=[[self.v(p) for p in row] for row in rings]
        if endcaps:
            self.face(ids[0][::-1],color if isinstance(color,str) else color[0],sid)
        steps=n if close else n-1
        for j in range(m-1):
            v=j*range_v/(m-1)
            w=(j+1)*range_v/(m-1)
            for i in range(steps):
                u=i*range_u/steps
                q=(i+1)*range_u/steps
                a,b=ids[j],ids[j+1]
                k=(i+1)%n
                self.face([a[i],a[k],b[k],b[i]],color if isinstance(color,str) else color[j%len(color)],
                          sid,smooth,[(u,v),(q,v),(q,w),(u,w)])
        if endcaps:
            self.face(ids[-1],color if isinstance(color,str) else color[-1],sid)

    def turn(self,c,points,tint,sid,n=16,smooth=True,caps=True,skew=0):
        # 径向轮廓 (高, 横半径, 深半径, 横偏, 深偏)。
        c=V(c)
        rings=[]
        for j,row in enumerate(points):
            h,r=row[:2]
            rz=row[2] if len(row)>2 else r
            x,z=row[3:] if len(row)>3 else (0,0)
            rings.append([c+V((x+r*cos(t),h,z-rz*sin(t))) for t in (tau*i/n+skew for i in range(n))])
        self.grid(rings,tint,sid,smooth,True,caps,2*pi*max(row[1] for row in points),abs(points[-1][0]-points[0][0]))

    def oval(self,c,r,tint,sid=12,n=12,rows=7,angle=0):
        c=V(c)
        if isinstance(r,(int,float)):
            r=(r,r,r)
        rings=[]
        rot=Matrix.Rotation(angle,3,'Z')
        for j in range(rows+1):
            b=(j/rows-.5)*(pi-.18)
            rings.append([c+rot@V((r[0]*cos(a)*cos(b),r[1]*sin(b),-r[2]*sin(a)*cos(b))) for a in (tau*i/n for i in range(n))])
        self.grid(rings,tint,sid,True,True,True,tau*r[0],2*r[1])

    def sweep(self,path,radius,tint,sid=2,n=8,up=None,profile=None,smooth=True,caps=True):
        pts=list(map(vec,path))
        ring=[]
        u=vec(up) if up is not None else None
        total=0
        for j,p in enumerate(pts):
            if j:
                total+=(p-pts[j-1]).length
            t=(pts[min(j+1,len(pts)-1)]-pts[max(0,j-1)]).normalized()
            if u is None or abs(t.dot(u))>.999:
                u=X.copy() if abs(t.x)<.8 else Y.copy()
            u=(u-t*(u.dot(t))).normalized()
            v=t.cross(u)
            r=radius[j] if isinstance(radius,list) else radius
            if isinstance(r,tuple):
                rx,ry=r
            else:
                rx=ry=r
            shape=profile or [(cos(tau*i/n),sin(tau*i/n)) for i in range(n)]
            ring.append([p+u*(rx*x)+v*(ry*y) for x,y in shape])
        self.grid(ring,tint,sid,smooth,True,caps,1.,total)

    def bar(self,a,b,r,tint,sid=2,n=10):
        self.sweep([a,b],r,tint,sid,n)

    def band(self,c,r,w,tint=GOLD,sid=2,n=20,axis='y',steps=5):
        self.sweep(circ(c,r,n,axis),w,tint,sid,steps,up={'x':X,'y':Y,'z':Z}[axis],caps=False)

    def beam(self,a,b,width,depth,tint,sid=1,up=None,ch=.15):
        # 八棱榫料，端头倒斜。
        a,b=V(a),V(b)
        d=(b-a).normalized()
        s=min(width*.105,depth*.105,(b-a).length*.14)
        if up is None:
            up=Y if abs(d.y)<.9 else X
        h=1-ch
        profile=[(1,h),(h,1),(-h,1),(-1,h),(-1,-h),(-h,-1),(h,-1),(1,-h)]
        self.sweep([a,a+s*d,b-s*d,b],[(width*t/2,depth*t/2) for t in (.9,1,1,.9)],tint,sid,up=up,profile=profile,smooth=False)

    def plank(self,c,sz,tint,sid=1,yaw=0):
        w,h,d=sz
        a=V((cos(yaw),0,-sin(yaw)))
        self.beam(vec(c)-a*w*.5,vec(c)+a*w*.5,h,d,tint,sid,Y)

    def sheet(self,grid,tint,sid=3):
        self.grid(grid,tint,sid,True,False,False)

    def close(self):
        data=bpy.data.meshes.new('34_'+self.name)
        data.from_pydata(self.verts,[],self.faces)
        for (sid,tint) in self.slots:
            data.materials.append(material(sid,tint))
        data.polygons.foreach_set('material_index',self.codes)
        data.polygons.foreach_set('use_smooth',self.smooth)
        uv=data.uv_layers.new(name='34_织纹')
        uv.data.foreach_set('uv',[z for xy in self.uvs for z in xy])
        if data.validate(verbose=True):
            raise ValueError((self.name,'原生网格需修复'))
        data.update()
        obj=bpy.data.objects.new('34_'+self.name,data)
        if self.group not in bpy.data.collections:
            grp=bpy.data.collections.new(self.group)
            scene.collection.children.link(grp)
        grp=bpy.data.collections[self.group]
        grp.objects.link(obj)
        obj.location=((len(grp.objects)-1)%6*18,(len(bpy.data.collections)-1)*108+(len(grp.objects)-1)//6*18,0)
        obj['34_origin']=self.origin
        obj['34_story']=self.story
        export(obj)

def finish():
    if '--reexport' in sys.argv:
        for obj in scene.objects:
            if obj.type=='MESH' and obj.name.startswith('34_') and '34_origin' in obj:
                export(obj)
    else:
        bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE),compress=True,check_existing=False)
    REPORT.write_text(json.dumps({'软件':bpy.app.version_string,'单位':'米','数目':len(MEM),'母件':MEM},ensure_ascii=False,indent=2),encoding='utf-8')
    (STAGE/'34_names.txt').write_text('\n'.join(MEM),encoding='utf-8')
    print('34 |',len(MEM),'件源网格 |',sum(v['三角形'] for v in MEM.values()),'三角')

if '--reexport' not in sys.argv:
    for filename in ('34_hearth.py','34_travel.py','34_houses.py','34_living.py','34_vault.py'):
        script=Path(__file__).with_name(filename)
        if script.exists():
            exec(compile(script.read_text('utf-8'),str(script),'exec'),globals())
finish()
