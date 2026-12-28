"""B 组本地曲面工具。基于项目内 D 组 atelier 的快照改造，设计单位厘米，+d 向前。"""
from math import sin, cos, pi, tau, sqrt, atan2, exp, radians
from functools import lru_cache
import bpy
from mathutils import Vector as V, Quaternion

X, D, Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
GOLD, LIGHT, BRONZE = 'e9ae55', 'ffe4a5', 'a75b2b'
SKIN, ROSE, INK, CREAM = 'ffddc8', 'ff8d86', '391323','fff5d8'
SURFACES = {
    'silk': ('01_Brocade', .56, .03),
    'skin': ('02_Peach', .71, 0),
    'hair': ('03_InkSilk', .58, .03),
    'gold': ('04_Gilt', .31, .52),
    'syrup': ('05_Glaze', .21, .08),
    'ink': ('06_PorcelainInk', .78, 0),
    'spark': ('07_Spark', .25, .0),
    'cake': ('08_Pastry', .75, .0),
    'wood': ('09_Sandalwood', .41, .09),
}

NAMES=('lvdou','taohua','ciba','guihua')

def side(s):
    return '.L' if s>0 else '.R'

def bell(x,w):
    return exp(-(x/w)**2)

def clamp(t):
    return max(0., min(1., t))

def smooth(t):
    t = clamp(t)
    return t*t*(3-2*t)

@lru_cache(None)
def rgb(c):
    if not isinstance(c, str):
        return c
    return tuple(int(c[i:i+2],16)/255 for i in (0,2,4))

def blend(a,b,t):
    t=clamp(t)
    return tuple(x+(y-x)*t for x,y in zip(rgb(a),rgb(b)))

def tint(c,k):
    return tuple(clamp(v*k) for v in rgb(c))

def Q(p):
    x,d,z=p
    return V((x,-d,z))*.01

def W(a,b,t):
    if t<=.001: return a
    if t>=.999: return b
    return {a:1-t, b:t}

def spline(seq,t):
    v=clamp(t)*(len(seq)-1)
    i=min(len(seq)-2,int(v))
    f=v-i
    a,b,c,d=seq[max(0,i-1)],seq[i],seq[i+1],seq[min(i+2,len(seq)-1)]
    return b+f*.5*((c-a)+f*((a*2-b*5+c*4-d)+f*((b-c)*3+d-a)))

def curve(ctrl,n):
    pts=list(map(V,ctrl))
    return [spline(pts,i/n) for i in range(n+1)]

def profile(rows,z):
    i=next((i for i in range(len(rows)-1) if z<=rows[i+1][0]),len(rows)-2)
    t=clamp((z-rows[i][0])/(rows[i+1][0]-rows[i][0]))
    return tuple(x+t*(y-x) for x,y in zip(rows[i][1:],rows[i+1][1:]))

def orth(axis,hint):
    v=V(hint)-axis*axis.dot(V(hint))
    if v.length<.0001:
        return orth(axis,D if abs(axis.y)<.9 else X)
    return v.normalized()

def paint(c,t,u,p):
    return c(t,u,p) if callable(c) else c

def value(a,t):
    return a(t) if callable(a) else a

class Loom:
    def __init__(self,kind):
        self.kind=kind
        self.id=NAMES.index(kind)
        self.scale=(1.004,.979,.963,1.036)[self.id]
        self.dark,self.main,self.pale,self.trim,self.glaze=[
            ('183e3c','7eae58','fff9d9','e6c663','91ae29'),
            ('612739','e66683','fff2ef','f1b669','ad204b'),
            ('641f1c','af3621','ffe9bf','ffc05a','902713'),
            ('815339','da9c3e','fff6da','f4c675','ffb42d')
        ][self.id]
        self.points=[]
        self.faces=[]
        self.colors=[]
        self.bindings=[]
        self.surfaces=[]
        self.smooth=[]
        self.bone='chest'
        self.mat='silk'

    def vertex(self,p,c,w=None):
        self.points.append(Q(p)*self.scale)
        self.colors.append((*rgb(c),1.))
        b=w or self.bone
        self.bindings.append(b(p) if callable(b) else b)
        return len(self.points)-1

    def face(self,f,m=None,reverse=False,flat=False):
        # Reflect depth during conversion to Blender coordinates.
        self.faces.append(tuple(f if reverse else reversed(f)))
        self.surfaces.append(m or self.mat)
        self.smooth.append(not flat)

    def join(self,rows,m,closed=True,caps=False,reverse=False,flat=False):
        n=len(rows[0])
        for a,b in zip(rows,rows[1:]):
            for i in range(n if closed else n-1):
                j=(i+1)%n
                self.face((a[i],a[j],b[j],b[i]),m,reverse,flat)
        if caps:
            self.face(rows[0][::-1],m,reverse,flat)
            self.face(rows[-1],m,reverse,flat)

    def grid(self,fn,n,k,c,m=None,w=None,closed=True,caps=False,reverse=False,flat=False):
        rows=[]
        for j in range(k+1):
            t=j/k
            row=[]
            for i in range(n if closed else n+1):
                u=i/n
                p=V(fn(t,u))
                row.append(self.vertex(p,paint(c,t,u,p),w))
            rows.append(row)
        self.join(rows,m,closed,caps,reverse,flat)

    def lathe(self,rows,c,m=None,n=32,w=None,caps=True,warp=None):
        # z, half width, half depth, optional center depth, optional center x
        def fn(t,u):
            row=rows[round(t*(len(rows)-1))]
            z,r,d,y,x=(*row,0,0)[:5]
            a=tau*u
            p=V((x+r*cos(a), y+d*sin(a), z))
            return warp(p,t,a) if warp else p
        self.grid(fn,n,len(rows)-1,c,m,w,caps=caps)

    def gem(self,p,r,c,m=None,n=12,k=8,w=None,axis=Z,hint=X,flat=False):
        p=V(p)
        rx,ry,rz=r if isinstance(r,(tuple,list,V)) else (r,r,r)
        az=V(axis).normalized()
        ax=orth(az,hint)
        ay=az.cross(ax)
        rows=[]
        for j in range(1,k):
            a=j*pi/k
            row=[]
            for i in range(n):
                b=i*tau/n
                q=p+(ax*(rx*cos(b))+ay*(ry*sin(b)))*sin(a)-az*(rz*cos(a))
                row.append(self.vertex(q,paint(c,j/k,i/n,q),w))
            rows.append(row)
        self.join(rows,m,flat=flat)
        for j,s in ((0,-1),(1,1)):
            q=p+az*(s*rz)
            v=self.vertex(q,paint(c,j,0,q),w)
            row=rows[0 if j==0 else -1]
            for i in range(n):
                self.face((v,row[i-1],row[i]),m,j==0,flat)

    def line(self,pts,r,c,m=None,n=7,w=None,hint=X,aspect=1.,twist=0.,loop=False,caps=True,flat=False):
        pts=list(map(V,pts))
        rows=[]
        align=V(hint)
        for i,p in enumerate(pts):
            t=i/(len(pts) if loop else len(pts)-1)
            f=(pts[(i+1)%len(pts) if loop else min(i+1,len(pts)-1)]-
               pts[i-1 if loop else max(0,i-1)]).normalized()
            align=orth(f,align)
            a=Quaternion(f,value(twist,t))@align
            b=f.cross(a)
            rad=r[i] if isinstance(r,list) else value(r,t)
            row=[]
            for j in range(n):
                u=j/n
                q=p+(a*cos(tau*u)+b*(sin(tau*u)*value(aspect,t)))*rad
                row.append(self.vertex(q,paint(c,t,u,q),w))
            rows.append(row)
        if loop: rows.append(rows[0])
        self.join(rows,m,True,caps and not loop,flat=flat)

    def stroke(self,ctrl,r,c,m=None,n=6,k=12,**opts):
        self.line(curve(ctrl,k),r,c,m,n,**opts)

    def loop(self,p,rx,ry,r,c,m='gold',a=X,b=D,k=24,n=6,**opts):
        self.line([V(p)+V(a)*(rx*cos(tau*i/k))+V(b)*(ry*sin(tau*i/k)) for i in range(k)],
                  r,c,m,n,hint=a,loop=True,**opts)

    def rod(self,a,b,r,c,m=None,n=14,**opts):
        self.line([a,b],r,c,m,n,**opts)

    def choose(self,*choices):
        return choices[self.id]

    def finish(self,rig,title):
        data=bpy.data.meshes.new(title)
        data.from_pydata(self.points,[],self.faces)
        data.update()
        obj=bpy.data.objects.new(title,data)
        bpy.context.collection.objects.link(obj)
        attr=data.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='POINT')
        attr.data.foreach_set('color_srgb',[v for color in self.colors for v in color])
        data.color_attributes.active_color=attr
        used=[k for k in SURFACES if k in set(self.surfaces)]
        for key in used:
            name,rough,metal=SURFACES[key]
            mat=bpy.data.materials.new(name)
            mat.use_nodes=True
            mat.use_backface_culling=False
            tree=mat.node_tree
            paint_node=tree.nodes.new('ShaderNodeVertexColor')
            paint_node.layer_name='Pigment'
            paint_node.location=(-460,320)
            bs=tree.nodes.get('Principled BSDF')
            bs.inputs['Roughness'].default_value=rough
            bs.inputs['Metallic'].default_value=metal
            tree.links.new(paint_node.outputs[0],bs.inputs['Base Color'])
            if key=='spark':
                bs.inputs['Emission Color'].default_value=(1.,.91,.77,1.)
                bs.inputs['Emission Strength'].default_value=.52
            data.materials.append(mat)
        data.polygons.foreach_set('use_smooth',self.smooth)
        data.polygons.foreach_set('material_index',[used.index(m) for m in self.surfaces])
        groups={b.name:obj.vertex_groups.new(name=b.name) for b in rig.data.bones}
        chunks={}
        for i,b in enumerate(self.bindings):
            weights={b:1.} if isinstance(b,str) else b
            assert len(weights)<=4 and abs(sum(weights.values())-1)<1e-5
            for bone,v in weights.items():
                chunks.setdefault((bone,round(v,5)),[]).append(i)
        for (bone,w),verts in chunks.items():
            groups[bone].add(verts,w,'REPLACE')
        obj.parent=rig
        obj.modifiers.new('Silk and joints','ARMATURE').object=rig
        print(title,len(self.points),'vertices',sum(len(f)-2 for f in self.faces),'triangles')
        return obj
