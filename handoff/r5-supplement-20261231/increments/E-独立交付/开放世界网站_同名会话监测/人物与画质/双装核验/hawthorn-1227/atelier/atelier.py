"""Curve lofts and painted surfaces for Tanghulu. Design space in cm, +depth towards viewer."""
from math import sin, cos, pi, tau, sqrt, atan2, exp, radians
from functools import lru_cache
import bpy
from mathutils import Vector as V, Quaternion
from mathutils.bvhtree import BVHTree

X, D, Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
GOLD, LIGHT, BRONZE = 'edaa49', 'ffe29a', 'a55424'
RED, WINE, SNOW, FUR = 'c32227', '71122b', 'fff2dc', 'ffe7cd'
SKIN, ROSE, INK = 'ffdbbf', 'fa8879', '301321'
SURFACES = {
    'silk': ('01_Brocade', .65, .015),
    'skin': ('02_Peach', .71, 0),
    'hair': ('03_InkSilk', .68, .0),
    'gold': ('04_Gilt', .36, .394),
    'syrup': ('05_HardCandy', .254, .08),
    'ink': ('06_PorcelainInk', .78, 0),
    'spark': ('07_Spark', .25, .0),
    'lacquer': ('08_IrisLight', .33, .0),
    'down': ('09_SnowDown', .95, .0),
}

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
    def __init__(self):
        self.points=[]
        self.faces=[]
        self.colors=[]
        self.bindings=[]
        self.surfaces=[]
        self.smooth=[]
        self.bone='chest'
        self.mat='silk'

    def vertex(self,p,c,w=None):
        self.points.append(Q(p))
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
        return rows

    def sewn(self,rows,t,u,offset=.17):
        """Place an embroidery point over a sampled sleeve section."""
        k=min(len(rows)-2,int(t*(len(rows)-1)))
        a=t*(len(rows)-1)-k
        v=(u%1)*len(rows[0])
        j=int(v)
        def point(row):
            p=self.points[row[j]].lerp(self.points[row[(j+1)%len(row)]],v-j)
            center=(self.points[row[0]]+self.points[row[len(row)//2]])*.5
            return p+(p-center).normalized()*(.01*offset)
        p=point(rows[k]).lerp(point(rows[k+1]),a)
        return V((p.x,-p.y,p.z))*100

    def stroke(self,ctrl,r,c,m=None,n=6,k=12,**opts):
        self.line(curve(ctrl,k),r,c,m,n,**opts)

    def loop(self,p,rx,ry,r,c,m='gold',a=X,b=D,k=24,n=6,**opts):
        self.line([V(p)+V(a)*(rx*cos(tau*i/k))+V(b)*(ry*sin(tau*i/k)) for i in range(k)],
                  r,c,m,n,hint=a,loop=True,**opts)

    def rod(self,a,b,r,c,m=None,n=14,**opts):
        self.line([a,b],r,c,m,n,**opts)

    def finish(self,rig,title):
        data=bpy.data.meshes.new(title)
        data.from_pydata(self.points,[],self.faces)
        data.update()
        obj=bpy.data.objects.new(title,data)
        bpy.context.collection.objects.link(obj)
        self.occlusion(data)
        attr=data.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='POINT')
        attr.data.foreach_set('color_srgb',[v for color in self.colors for v in color])
        data.color_attributes.active_color=attr
        for key,(name,rough,metal) in SURFACES.items():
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
                bs.inputs['Emission Strength'].default_value=.075
            data.materials.append(mat)
        data.polygons.foreach_set('use_smooth',self.smooth)
        data.polygons.foreach_set('material_index',[list(SURFACES).index(m) for m in self.surfaces])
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

    def occlusion(self,mesh):
        """Short-range hemisphere sampling on the authored mesh, baked into pigment."""
        tree=BVHTree.FromPolygons(self.points,self.faces)
        surface=[None]*len(self.points)
        for f,m in zip(self.faces,self.surfaces):
            for v in f:
                surface[v]=m
        steps=14
        rays=[]
        for i in range(steps):
            z=sqrt((i+.5)/steps)
            r=sqrt(1-z*z)
            rays.append(V((r*cos(2.4*i),r*sin(2.4*i),z)))
        amounts={'silk':.225,'skin':.079,'hair':.195,'gold':.193,'syrup':.23,'down':.22}
        dark=[0.]*len(self.points)
        for i,v in enumerate(mesh.vertices):
            mat=surface[i]
            if mat not in amounts or v.normal.length<.9:
                continue
            n=v.normal
            rotation=Z.rotation_difference(n)
            origin=v.co+n*.00041
            reach=.047 if mat!='skin' else .034
            shade=0
            for direction in rays:
                hit=tree.ray_cast(origin,rotation@direction,reach)[3]
                if hit is not None:
                    shade+=1-hit/reach
            dark[i]=shade/steps
        # One-ring smoothing keeps the AO continuous over skinny triangles.
        around=dark[:]
        counts=[1]*len(dark)
        for edge in mesh.edges:
            i,j=edge.vertices
            around[i]+=dark[j]
            around[j]+=dark[i]
            counts[i]+=1
            counts[j]+=1
        for i,(r,g,b,alpha) in enumerate(self.colors):
            a=amounts.get(surface[i],0)*(.52*dark[i]+.48*around[i]/counts[i])
            self.colors[i]=(r*(1-.83*a),g*(1-1.06*a),b*(1-.91*a),alpha)
