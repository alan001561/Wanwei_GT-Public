"""Blender: sculpt the twisted shore pines and the flowering canopy by the slipway.
Coordinates in metres, Y up. No background planes, leaf cards or alpha cutouts.
"""
import bpy
from mathutils import Vector as V
from math import pi, tau, sin, cos, sqrt, exp
from pathlib import Path
from random import Random
import os

UP=V((0,1,0))
NORTH=V((0,0,1))
OUT=Path(os.environ["WANWEI_WHARF_REVIEW"]).resolve()
OUT.mkdir(parents=True,exist_ok=True)
random=Random(16341)
uniform=random.uniform

def tone(text):
    return V(tuple(int(text[j:j+2],16)/255 for j in (0,2,4)))

def flat(a):
    return V((cos(a),0,sin(a)))

def sample(points,t):
    x=(len(points)-1)*t
    i=min(len(points)-2,int(x))
    f=x-i
    a,b,c,d=points[max(0,i-1)],points[i],points[i+1],points[min(len(points)-1,i+2)]
    return b+.5*f*((c-a)+f*(2*a-5*b+4*c-d+f*(3*(b-c)+d-a)))

class Form:
    def __init__(self,name):
        self.name=name
        self.vertices=[]
        self.pigment=[]
        self.faces=[]
        self.uv=[]

    def vertex(self,v,c,wind=0.,side=0.):
        x,y,z=v
        self.vertices.append((x,-z,y))
        self.pigment.extend([min(1.,max(0.,k)) for k in c]+[1.])
        self.uv.append((side,wind))
        return len(self.vertices)-1

    def tube(self,path,base,end,grain,width=9,cuts=10,wind=0.,bark=False):
        path=list(map(V,path))
        last=[]
        u=V((1,.13,.08))
        for j in range(cuts+1):
            t=j/cuts
            p=sample(path,t)
            line=(sample(path,min(1,t+.003))-sample(path,max(0,t-.003))).normalized()
            u=(u-line*line.dot(u)).normalized()
            v=line.cross(u)
            row=[]
            rad=end+(base-end)*(1-t)**1.27
            for i in range(width):
                a=tau*i/width
                f=cos(5*a+t*3.4)+.53*sin(8*a-2.7*t)
                n=u*cos(a)+v*sin(a)
                scar=(1+.105*f+.027*sin(16*a)) if bark else 1.
                value=.82+.11*n.y+.065*f+.065*t
                row.append(self.vertex(p+n*(rad*scar),grain*value,t*wind,i/width))
                if j:
                    k=(i-1)%width
                    if i:self.faces.append((last[k],last[i],row[i],row[k]))
            if j:self.faces.append((last[-1],last[0],row[0],row[-1]))
            else:self.faces.append(tuple(reversed(row)))
            last=row
        self.faces.append(tuple(last))

    def save(self):
        data=bpy.data.meshes.new(self.name)
        data.from_pydata(self.vertices,[],self.faces)
        assert not data.validate()
        data.update()
        data.polygons.foreach_set('use_smooth',[True]*len(self.faces))
        attr=data.color_attributes.new(name='Wash',type='BYTE_COLOR',domain='POINT')
        attr.data.foreach_set('color_srgb',self.pigment)
        data.color_attributes.active_color=attr
        uv=data.uv_layers.new(name="Gust")
        uv.data.foreach_set("uv",[x for loop in data.loops for x in self.uv[loop.vertex_index]])
        obj=bpy.data.objects.new(self.name,data)
        bpy.context.collection.objects.link(obj)
        mat=bpy.data.materials.new(self.name+"_paint")
        mat.use_nodes=True
        mat.use_backface_culling=False
        tree=mat.node_tree
        color=tree.nodes.new("ShaderNodeVertexColor")
        color.layer_name="Wash"
        bs=tree.nodes.get("Principled BSDF")
        bs.inputs["Roughness"].default_value=.77
        tree.links.new(color.outputs[0],bs.inputs["Base Color"])
        data.materials.append(mat)
        print(self.name,len(self.vertices),"vertices",sum(len(f)-2 for f in self.faces),"triangles",flush=True)
        return obj

def blade(g,p,end,w,c,side,wind=.8):
    mid=p.lerp(end,.49)
    d=side.normalized()*w
    a=g.vertex(p,c*.67,wind*.78,.02)
    b=g.vertex(mid+d,c*.91,wind*.9,.17)
    spine=g.vertex(mid+UP*w*.42,c*1.12,wind*.9,.49)
    tip=g.vertex(end,c,wind,.92)
    e=g.vertex(mid-d,c*.81,wind*.9,.81)
    g.faces.extend([(a,b,spine),(spine,b,tip),(tip,e,spine),(spine,e,a)])

def bough(g,p,r,c,close):
    # 叶冠内层不是光滑椭球：扁平分层、偏冠，迎风尖和背风缘分开。
    axis=uniform(0,tau)
    n=16 if close else 9
    tip=g.vertex(p+UP*r*.37,c*1.14,.47,.39)
    prev=[]
    for j in range(3 if close else 2):
        row=[]
        for i in range(n):
            angle=i*tau/n+axis+.037*j
            offset=flat(angle)
            scale=uniform(.78,1.18)*(.83+.19*sin(angle*4+axis))
            offset*=scale*[.61,1.,.73][j]
            offset+=UP*([.19,.004,-.143][j]+uniform(-.117,.13))
            shade=uniform(.87,1.11)*[1.,.84,.66][j]
            row.append(g.vertex(p+offset*r,c*shade,.46+.1*j,i/n))
        for i in range(n):
            if j:g.faces.append((prev[i-1],prev[i],row[i],row[i-1]))
            else:g.faces.append((tip,row[i],row[i-1]))
        prev=row
    bottom=g.vertex(p-UP*.275*r,c*.42,.27,.21)
    for i in range(n):
        g.faces.append((bottom,row[i-1],row[i]))
    # 成簇的细针叶打散外廓，远档仍有不规则的尖端剪影。
    for j in range(31 if close else 7):
        a=uniform(0,tau)
        d=flat(a)
        reach=uniform(.54,1.06)
        start=p+d*(reach*r*.68)+UP*r*uniform(-.04,.145)
        for k in range(4 if close else 1):
            delta=flat(a+uniform(-.45,.45))*uniform(.19,.47)+UP*uniform(-.16,.28)
            blade(g,start,start+delta*r,r*uniform(.032,.113),c*uniform(.69,1.36),flat(a+1.57))

def pine(close=False):
    g=Form("CloudPine" if close else "CloudPineFar")
    stem=tone("765856")
    path=[(0,-.43,0),(.16,1.07,.1),(.34,1.81,.45),(.19,3.26,.77),
          (.44,4.18,.34),(.41,5.26,.37),(.12,6.05,.91),(.08,6.83,.76)]
    g.tube(path,.424,.06,stem,14 if close else 7,28 if close else 9,bark=True)
    for i in range(9 if close else 5):
        a=i*2.3994+.34
        r=flat(a)*uniform(.75,1.28)
        g.tube([(.05,.61,.05),r*.42+UP*.17,r-UP*.27],.185,.045,stem,7,6 if close else 3)
    # 随机数序列与叶片细节解耦，远近档的每个分枝着生点、方向一致。
    seq=Random(641)
    for j in range(15):
        f=.29+.69*j/14
        center=sample(list(map(V,path)),f)
        a=j*2.4+seq.uniform(-.38,.38)
        d=flat(a)
        b=flat(a+1.57)
        reach=(3.51-2.64*f)*seq.uniform(.73,1.16)
        arm=center+d*reach*.68+UP*seq.uniform(.1,.55)
        end=center+reach*d+UP*seq.uniform(.45,.87)+b*.18
        g.tube([center,arm-d*.34-UP*.26,arm,end],.148-.066*f,.027,stem,7 if close else 4,7 if close else 3)
        color=tone("20575c").lerp(tone("7da174"),.13+.5*f+seq.uniform(-.15,.14))
        for k in range(3):
            p=end if not k else arm+b*(k*2-3)*.59+UP*seq.uniform(.12,.49)
            if k:g.tube([arm-d*.3,p],.06,.023,stem,6 if close else 3,3 if close else 1)
            bough(g,p,(1.21-.37*f)*seq.uniform(.8,1.18),color,close)
    g.save()

def wisteria():
    """A wind-bent tree over the outer corner, with a separate climbing vine."""
    wood=Form("Vinewood")
    petals=Form("Lilac")
    leaves=Form("Feathery")
    bark=tone("7c5651")
    path=list(map(V,[(0,-.64,0),(0,.23,0),(-.33,.86,-.17),(-.51,1.71,-.49),
                     (-.39,2.58,-.51),(-.61,3.11,.23),(-.97,3.68,1.22),
                     (-.82,4.14,2.05),(-.59,4.76,3.19)]))
    wood.tube(path,.494,.037,bark,21,49,bark=True)
    for j in range(9):
        d=flat(j*tau/9+uniform(-.12,.14))
        p=(-.09*V((1,0,1))+UP*uniform(.31,.86))
        wood.tube([p,d*.43+UP*.22,d*.83+UP*.045,d*1.17-UP*.18],uniform(.109,.228),.021,bark,9,10,bark=True)
    for j in range(4):
        vine=[]
        for k in range(47):
            t=k/46
            point=sample(path,t)
            tangent=(sample(path,min(1.,t+.01))-sample(path,max(0.,t-.01))).normalized()
            dx=tangent.cross(NORTH).normalized()
            dz=tangent.cross(dx)
            angle=t*12.+j*1.57+.7*sin(5*t)
            vine.append(point+(dx*cos(angle)+dz*sin(angle))*(.49*(1.-t)**1.22+.05))
        wood.tube(vine,uniform(.048,.099),.009,tone("97685b"),9,72,bark=True)
    for i in range(14):
        t=.38+.59*i/13
        origin=sample(path,t)
        d=flat(i*2.4+.4)
        perp=UP.cross(d)
        end=origin+d*uniform(1.41,2.64)+UP*uniform(.42,1.59)
        if end.z>1.2:end.y=max(end.y,4.22)
        bend=origin.lerp(end,.52)+perp*.29+UP*.49
        arm=[origin,origin.lerp(bend,.51)+UP*.15,bend,end+UP*.19,end+d*.38]
        wood.tube(arm,.172-.11*t,.019,bark,10,18,bark=True)
        for j in range(6):
            root=sample(arm,.26+.14*j)
            orient=d*.58+perp*(1. if j%2 else -1.)
            branch=root+orient*uniform(.42,.93)+UP*uniform(-.24,.52)
            wood.tube([root,root.lerp(branch,.54)+UP*.17,branch],.034,.008,bark,6,5)
            for k in range(7):
                angle=k*2.4+j
                axis=flat(angle)
                shoot=branch+axis*uniform(.51,.92)+UP*uniform(-.33,.36)
                mid=shoot.lerp(branch,.56)+UP*.18
                wood.tube([branch,mid,shoot],.009,.002,tone("627047"),4,4)
                base=tone("315765").lerp(tone("91b56b"),uniform(.06,.96))
                for n in range(11):
                    f=.11+.086*n
                    p=sample([branch,mid,shoot],f)
                    span=axis.cross(UP)*(1 if n%2 else -1)
                    delta=span*uniform(.097,.189)+axis*.117+UP*(.085-.204*f)
                    blade(leaves,p,p+delta,.039+uniform(.0,.025),base*(.78+.4*f),axis+UP*.18,.84*f)
            if end.y<2.52 or uniform(0,1)<.29:continue
            for k in range(2 if j%3==0 else 1):
                tip=branch+orient*.12*k
                length=uniform(.44,1.08)
                wood.tube([branch,tip-UP*length*.4,tip-UP*length+NORTH*.085],.011,.002,tone("718266"),5,6,.81)
                for n in range(49):
                    a=n*2.399+uniform(-.12,.12)
                    f=n/49
                    r=uniform(.07,.176)*(1-.69*f)
                    point=tip+NORTH*(.084*f*f)-UP*length*f
                    reach=flat(a)*r-UP*.076
                    c=tone("7153ab").lerp(tone("e3dbff"),.24+.68*f)
                    c*=uniform(.79,1.13)
                    blade(petals,point,point+reach,r*.4,c,flat(a+pi/2),f)
                    blade(petals,point+reach*.51,point+reach*.84+UP*.025,r*.43,c*1.17,flat(a+pi/2),f)
    for part in [wood,leaves,petals]:part.save()

def export():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.preferences.filepaths.use_auto_save_temporary_files=False
    pine(True)
    pine(False)
    wisteria()
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/"CloudHarbor.blend"),compress=True)
    result=bpy.ops.export_scene.gltf(filepath=str(OUT/"CloudHarbor.glb"),export_format="GLB",
        export_yup=True,export_vertex_color="ACTIVE",export_materials="EXPORT",export_texcoords=True,
        export_cameras=False,export_lights=False,export_extras=False,export_animations=False)
    assert result=={"FINISHED"}

if __name__=="__main__":
    export()
