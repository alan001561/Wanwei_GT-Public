"""A 组独立曲面库。基础扫掠和赋权从同项目 D 组 atelier.py 本地快照改写。
造型坐标为厘米，X 向画面右、D 向镜头、Z 向天，落盘转成米制。
"""
from math import sin, cos, pi, tau, sqrt, atan2, exp, radians, floor
from functools import lru_cache
import bpy
from mathutils import Vector as V, Quaternion

X, D, Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
GOLD, LIGHT, BRONZE = 'e8a951', 'ffe3a0', 'a66130'
IVORY, LINEN, INK = 'fff2d9','e6cdab','25161d'
Y,H,G,ZG='youtiao','hongshu','guokui','zongzi'
NAMES=(Y,H,G,ZG)
def pick(c,*args): return args[NAMES.index(c)]
def size(c): return pick(c,.994,.952,1.061,1.018)
def side(s): return '.L' if s>0 else '.R'
def bell(x,w): return exp(-(x/w)**2)
def lerp(a,b,t): return a+(b-a)*t
def pn(t,f=1): return max(0,sin(pi*t))**f
SURFACES = {
    'silk': ('Silk_Damask', .67, .015),
    'skin': ('Warm_Porcelain', .8, 0),
    'hair': ('Combed_Hair', .54, .065),
    'gold': ('Hammered_Gold', .32, .57),
    'glass': ('Glazed_Jewel', .23, .16),
    'ink': ('Eye_Paint', .79, 0),
    'spark': ('Catchlight', .25, .0),
    'hide': ('Oiled_Leather',.56, .035),
    'crust': ('Toasted_Crust',.57,.01),
    'leaf': ('Bamboo_Leaf',.47,.04),
    'ember': ('Sugar_Heart',.31,.08),
    'jade': ('Moon_Jade',.29,.09),
}

def textile(key):
    """Integer frequencies and wrapped noise give tileable detail without source images."""
    import numpy as np
    n=384
    j,i=np.mgrid[:n,:n]/n
    rng=np.random.default_rng(132+list(SURFACES).index(key))
    def noise(k):
        tile=rng.normal(size=(k,k))
        x,y=(i*k).astype(int),(j*k).astype(int)
        s=i*k-x
        t=j*k-y
        s=s*s*(3-2*s)
        t=t*t*(3-2*t)
        return lerp(lerp(tile[y,x],tile[y,(x+1)%k],s),
                    lerp(tile[(y+1)%k,x],tile[(y+1)%k,(x+1)%k],s),t)
    f=rng.normal(size=(n,n))
    if key=='silk':
        base=.923+.039*np.cos(64*tau*i)*np.cos(64*tau*j)+.021*np.cos(92*tau*(i+j))+.018*f
        diamond=np.cos(4*tau*i)+np.cos(4*tau*j)
        base+=.038*np.cos(12*diamond)*np.exp(-2*diamond**2)+.017*noise(12)
    elif key=='hide':
        base=.9+.04*noise(30)+.033*noise(125)+.024*f+.026*noise(7)
    elif key=='crust':
        base=.95+.053*noise(6)+.027*noise(15)+.037*noise(64)+.03*f
        base-=.23*np.clip(noise(24)+.47*noise(102)-1.3,0,1)
    else:
        base=.954+.022*np.sin(69*tau*i+np.cos(2*tau*j))+.043*np.cos(20*tau*i+np.sin(tau*j))+.012*f
    pix=np.ones((n,n,4),np.float32)
    for k in range(3):
        pix[:,:,k]=np.clip(base,0,1)**((.68,1.05,1.6)[k] if key=='crust' else 1.)
    img=bpy.data.images.new('A_'+key,width=n,height=n,alpha=False)
    img.pixels.foreach_set(pix.ravel())
    img.update()
    img.pack()
    return img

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
    def __init__(self,c):
        self.c=c
        self.scale=size(c)
        self.transform=None
        self.points=[]
        self.faces=[]
        self.colors=[]
        self.bindings=[]
        self.surfaces=[]
        self.smooth=[]
        self.bone='chest'
        self.mat='silk'

    def vertex(self,p,c,w=None):
        p=self.transform(p) if self.transform else p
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

    def finish(self,rig,title):
        import numpy as np
        data=bpy.data.meshes.new(title)
        data.from_pydata(self.points,[],self.faces)
        assert not data.validate(verbose=True)
        data.update()
        obj=bpy.data.objects.new(title,data)
        bpy.context.collection.objects.link(obj)
        attr=data.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='POINT')
        attr.data.foreach_set('color_srgb',[v for color in self.colors for v in color])
        data.color_attributes.active_color=attr
        uv=data.uv_layers.new(name="Woven")
        xyz=np.asarray(self.points,dtype=np.float32)
        ids=np.empty(len(data.loops),dtype=np.int32)
        data.loops.foreach_get('vertex_index',ids)
        # Continuous bias-cut projection keeps neighboring cloth and trim aligned.
        flat=xyz @ np.array([[6.25,.43],[-3.87,2.91],[.2,6.25]],np.float32)
        uv.data.foreach_set('uv',flat[ids].ravel())
        used=[key for key in SURFACES if key in set(self.surfaces)]
        for key,(name,rough,metal) in SURFACES.items():
            if key not in used: continue
            mat=bpy.data.materials.new(self.c+'_'+name)
            mat.use_nodes=True
            mat.use_backface_culling=False
            tree=mat.node_tree
            paint_node=tree.nodes.new('ShaderNodeVertexColor')
            paint_node.layer_name='Pigment'
            paint_node.location=(-460,320)
            bs=tree.nodes.get('Principled BSDF')
            bs.inputs['Roughness'].default_value=rough
            bs.inputs['Metallic'].default_value=metal
            if key in ('silk','hide','crust','leaf'):
                tex=tree.nodes.new('ShaderNodeTexImage')
                tex.image=textile(key)
                tex.location=(-820,-60)
                paint_node.location=(-800,260)
                mul=tree.nodes.new('ShaderNodeMixRGB')
                mul.blend_type='MULTIPLY'
                mul.inputs[0].default_value=1.
                mul.location=(-380,250)
                tree.links.new(tex.outputs[0],mul.inputs[1])
                tree.links.new(paint_node.outputs[0],mul.inputs[2])
                tree.links.new(mul.outputs[0],bs.inputs['Base Color'])
            else:
                tree.links.new(paint_node.outputs[0],bs.inputs['Base Color'])
            if key in ('spark','ember','jade'):
                bs.inputs['Emission Color'].default_value={'spark':(1.,.91,.77,1.),'ember':(1.,.18,.019,1.),'jade':(.24,.76,.43,1.)}[key]
                bs.inputs['Emission Strength'].default_value={'spark':.54,'ember':.55,'jade':.32}[key]
            data.materials.append(mat)
        data.polygons.foreach_set('use_smooth',self.smooth)
        data.polygons.foreach_set('material_index',[used.index(m) for m in self.surfaces])
        groups={b.name:obj.vertex_groups.new(name=b.name) for b in rig.data.bones}
        chunks={}
        for i,b in enumerate(self.bindings):
            weights={b:1.} if isinstance(b,str) else b
            assert len(weights)<=4 and abs(sum(weights.values())-1)<1e-5
            for bone,v in weights.items():
                chunks.setdefault((bone,round(v,4)),[]).append(i)
        for (bone,w),verts in chunks.items():
            groups[bone].add(verts,w,'REPLACE')
        obj.parent=rig
        obj.modifiers.new('Silk and joints','ARMATURE').object=rig
        print(title,len(self.points),'vertices',sum(len(f)-2 for f in self.faces),'triangles')
        return obj
