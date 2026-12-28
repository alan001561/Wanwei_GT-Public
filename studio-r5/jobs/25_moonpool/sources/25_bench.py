"""镜鳞幽潭的米制工坊。用背景模式写 Blender 母件与直读的三角面，完全不渲染。"""
import bpy
import struct
import json
import math
import hashlib
from pathlib import Path
from math import pi, sin, cos, tau, sqrt
from mathutils import Vector as V

ROOT = Path(__file__).resolve().parent.parent
TARGET = ROOT / "project/districts/glass_deep/25_moonpool/25_workshop.w25"
assert ROOT.name == '25_moonpool' or (ROOT/'project').is_dir()
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = 1.0
bpy.context.preferences.filepaths.save_version = 0
bpy.context.preferences.filepaths.use_auto_save_temporary_files = False
for obj in list(scene.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
print('Blender', bpy.app.version_string, '工坊', 'X东 Y上 Z南 → X东 Z上 -Y南')
print('本机接口', bpy.types.Mesh.__name__, hasattr(bpy.types.Mesh, "from_pydata"))
materials = {}
objects = []
sections = []
inventory = []
STONE, SALT, WOOD, GLAZE, METAL, WEAVE, LIGHT, PEARL, LEAF, DARK, SKIN, FOAM, MOSS, SOUP = range(14)
CYAN='a6dfd9'
GOLD='e6ac59'
RED='bc542d'
OAK='663827'
COPPER='a8643b'
RATTAN='d59557'
STRAW='f2cca0'
JADE='218984'
INK='1d3845'
RIM='eee4bc'
FIRE='ff9941'
GLASS='d6f0df'
TILE='65818b'

def srgb(c):
    return tuple(i / 255. for i in bytes.fromhex(c))

def mat(c, k):
    if (c,k) in materials:
        return materials[(c,k)]
    m=bpy.data.materials.new('25_%02d_'%k+c)
    m.use_nodes=True
    shader=m.node_tree.nodes.get("Principled BSDF")
    col=tuple(((x+.055)/1.055)**2.4 if x>.04045 else x/12.92 for x in srgb(c))+(1.,)
    m.diffuse_color=col
    shader.inputs["Base Color"].default_value=col
    shader.inputs["Roughness"].default_value={METAL:.29,GLAZE:.2,SOUP:.14,SKIN:.26,SALT:.39}.get(k,.72)
    shader.inputs["Metallic"].default_value=.62 if k==METAL else 0.
    if k in (LIGHT,PEARL,SALT,FOAM):
        shader.inputs["Emission Color"].default_value=col
        shader.inputs["Emission Strength"].default_value={LIGHT:1.28,PEARL:.48,SALT:.21,FOAM:.3}[k]
    if k in (STONE,WOOD,DARK,WEAVE,MOSS,SALT):
        noise=m.node_tree.nodes.new('ShaderNodeTexNoise')
        noise.location=(-530,-190)
        noise.inputs["Scale"].default_value={WOOD:12.,STONE:7.,WEAVE:110.}.get(k,17.)
        noise.inputs["Detail"].default_value=3.
        bump=m.node_tree.nodes.new("ShaderNodeBump")
        bump.location=(-270,-40)
        bump.inputs["Strength"].default_value=.25
        bump.inputs["Distance"].default_value=.022
        m.node_tree.links.new(noise.outputs["Fac"],bump.inputs["Height"])
        m.node_tree.links.new(bump.outputs["Normal"],shader.inputs["Normal"])
    materials[(c,k)]=m
    return m

def god(p):
    return V((p.x,p.z,-p.y))

def blender(p):
    return V((p[0],-p[2],p[1]))

def begin(name, text, group='器作'):
    global verts, faces, uv, slots, indices, active, title, family
    verts,faces,uv,slots,indices=[],[],[],[],[]
    active='25_'+name
    title=text
    family=group

def vertex(p, u=0., v=0.):
    verts.append(blender(p))
    uv.append((u,v))
    return len(verts)-1

def face(ids,c,k):
    if (c,k) not in slots:
        slots.append((c,k))
    faces.append(tuple(ids))
    indices.append(slots.index((c,k)))

def grid(rows,c,k,closed=True,reverse=False):
    n=len(rows[0])
    ring=[]
    for j,row in enumerate(rows):
        row_ix=[vertex(p,i/(n if closed else n-1),j/(len(rows)-1)) for i,p in enumerate(row)]
        if j:
            for i in range(n if closed else n-1):
                h=(i+1)%n
                ids=[ring[i],row_ix[i],row_ix[h],ring[h]]
                face(ids[::-1] if reverse else ids,c,k)
        ring=row_ix

def pot(at,profile,c,k,n=24,z=1.,flute=0.,wave=0.):
    rows=[]
    for j,(r,y) in enumerate(profile):
        row=[]
        for i in range(n):
            t=tau*i/n
            rr=max(.00005,r)*(1+flute*cos(t*8))
            rise=wave*sin(t*5+.28*j)
            row.append(V(at)+V((rr*cos(t),y+rise,rr*z*sin(t))))
        rows.append(row)
    grid(rows,c,k)

def egg(p,r,c,k,n=12,l=6):
    pot(p,[(r[0]*math.cos(pi*(i/l-.5)), r[1]*math.sin(pi*(i/l-.5))) for i in range(l+1)],c,k,n,r[2]/r[0])

def tube(pts,r,c,k,n=6,end=None,cap=True):
    pts=list(map(V,pts))
    rows=[]
    u=V((0,1,0))
    for i,p in enumerate(pts):
        d=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        if abs(d.dot(u))>.98:
            u=V((1,0,0)) if abs(d.x)<.8 else V((0,0,1))
        v=d.cross(u).normalized()
        u=v.cross(d).normalized()
        rr=r if end is None else r+(end-r)*i/(len(pts)-1)
        rows.append([p+rr*(u*cos(tau*j/n)+v*sin(tau*j/n)) for j in range(n)])
    grid(rows,c,k,True,True)
    if cap:
        head=[vertex(p,i/n,0) for i,p in enumerate(rows[0])]
        tail=[vertex(p,i/n,1) for i,p in enumerate(rows[-1])]
        face(head[::-1],c,k)
        face(tail,c,k)

def rim(p,r,w,c=GOLD,k=METAL,z=1.,n=32):
    tube([V(p)+V((cos(tau*i/n)*r,0,sin(tau*i/n)*r*z)) for i in range(n+1)],w,c,k,5,cap=False)

def fins(root,rays,color,k,bulge=0.):
    p=V(root)
    path=[V(q) for q in rays]
    rows=[[p.lerp(q,.012) for q in path],[p.lerp(q,.55)+V((0,bulge,0)) for q in path],path]
    grid(rows,color,k,False)

def finish(flex=0.):
    mesh=bpy.data.meshes.new(active)
    mesh.from_pydata(verts,[],faces)
    for c,k in slots: mesh.materials.append(mat(c,k))
    for i,f in enumerate(mesh.polygons):
        f.material_index=indices[i]
        f.use_smooth=len(f.vertices)==4 and slots[indices[i]][1] not in (DARK,STONE)
    layer=mesh.uv_layers.new(name="25_米纹")
    for loop in mesh.loops: layer.data[loop.index].uv=uv[loop.vertex_index]
    mesh.validate(verbose=False)
    mesh.update()
    mesh.calc_loop_triangles()
    obj=bpy.data.objects.new(active+'_'+title,mesh)
    col_name='25_'+family
    group=bpy.data.collections.get(col_name)
    if group is None:
        group=bpy.data.collections.new(col_name)
        scene.collection.children.link(group)
    group.objects.link(obj)
    obj.location=(len(objects)%4*2.5,len(objects)//4*2.75,0.)
    obj["尺寸制"]="米"
    obj["交互名"]=title
    obj["摆尾参数"]=flex
    objects.append(obj)
    # 独立保留材质接缝和法线拆点，反转每一个三角的绕序供 Godot 正面使用。
    table={}
    vertex_bytes=bytearray()
    triangles=[]
    normals=mesh.corner_normals
    minp=V((1e6,1e6,1e6))
    maxp=V((-1e6,-1e6,-1e6))
    for tri in mesh.loop_triangles:
        c,k=slots[tri.material_index]
        if tri.area<1e-12: continue
        for li in (tri.loops[0],tri.loops[2],tri.loops[1]):
            vi=mesh.loops[li].vertex_index
            p=god(mesh.vertices[vi].co)
            normal=god(normals[li].vector).normalized()
            if normal.length<.9: normal=god(tri.normal).normalized()
            assert all(math.isfinite(x) for x in (*p,*normal))
            assert normal.length>.99,active
            minp=V(tuple(map(min,minp,p)))
            maxp=V(tuple(map(max,maxp,p)))
            data=struct.pack("<10f4B",*p,*normal,*uv[vi],float(k),flex,*bytes.fromhex(c),255)
            if data not in table:
                table[data]=len(table)
                vertex_bytes.extend(data)
            triangles.append(table[data])
    key=active.encode("ascii")
    part=struct.pack('<III',len(key),len(table),len(triangles))+key+vertex_bytes+struct.pack('<%dI'%len(triangles),*triangles)
    sections.append(part)
    dimensions=lambda v:[round(float(x),5) for x in v]
    row={'id':active,'名称':title,'网格顶点':len(mesh.vertices),'运行顶点':len(table),'三角面':len(triangles)//3,'包围下界':dimensions(minp),'包围上界':dimensions(maxp),'摘要':hashlib.sha256(part).hexdigest()}
    inventory.append(row)
    print(active,title,len(triangles)//3,'面',row['包围下界'],row['包围上界'])

def seat():
    begin('seat','月牙石钓座')
    pot((0,0,0),[(.001,.003),(.486,0),(.518,.05),(.495,.108),(.433,.138),(.38,.263),(.43,.337),(.509,.365),(.522,.415),(.465,.462),(.001,.466)],'617680',STONE,36,.79,.026,.003)
    rim((0,.12,0),.453,.013,'b8cdbe',SALT,.79)
    rim((0,.352,0),.477,.016,CYAN,SALT,.79)
    pot((0,.457,0),[(.06,.001),(.441,.003),(.43,.025),(.326,.041),(.001,.043)],'bc9051',WEAVE,36,.77,.018)
    for j in range(7):
        r=.08+.044*j
        rim((0,.504-.013*(j/7)**2,0),r,.0055,'eac47b' if j%3 else '966136',WEAVE,.775,20)
    for i in range(12):
        a=2*pi*i/12
        x,z=.433*cos(a),.343*sin(a)
        tube([(x*1.05,.107,z*1.05),(x*.89,.212,z*.89),(x*.99,.328,z*.99)],.012,GOLD if i%2 else '85aca6',METAL,5)
    tube([(.53*cos(pi*i/18),.43+.21*sin(pi*i/18),.399*sin(pi*i/18)) for i in range(19)],.038,OAK,WOOD,9)
    for side in (-1,1):
        tube([(side*.425,.025,.084),(side*.519,.427,.05)],.038,COPPER,METAL,7)
    finish()

def scaled_fish(number,name,tint,ventral,fin,length,girth,width,tail,crest,streamer=False):
    begin('fish%d'%number,name,'水生物')
    # 根节点朝正 X，尾端弯曲权重沿负 X 连续增长。
    sections=[(-.36,.079,.16),(-.29,.005,.32),(-.18,.001,.68),(-.04,.04,.96),(.082,.034,1.),(.205,.012,.78),(.274,-.024,.50),(.317,-.014,.17),(.328,0,.013)]
    rings=[]
    for x,y,r in sections:
        ring=[]
        for i in range(14):
            a=tau*i/14
            ring.append(vertex((length*x,girth*(y+r*cos(a)),width*r*sin(a)),x+.5,i/14))
        rings.append(ring)
    for j in range(len(rings)-1):
        for i in range(14):
            a,b=rings[j:j+2]
            h=(i+1)%14
            color=ventral if 4<=i<=9 else tint
            if i in (3,10):color='d4fbf3'
            face((a[i],a[h],b[h],b[i]),color,PEARL if i in (3,10) else SKIN)
    face(rings[0][::-1],tint,SKIN)
    face(rings[-1],tint,SKIN)
    for sign in (-1,1):
        for scale,c,k in [(1.,GOLD,METAL),(.71,INK,GLAZE),(.31,'fffad7',PEARL)]:
            z=sign*(.66+.15*(1.-scale))*width
            egg((length*(.228+.009*(1.-scale)),.23*girth,z),(.118*girth*scale,.119*girth*scale,.076*girth*scale),c,k,8,4)
        finbase=V((.12*length,-.12*girth,.89*width*sign))
        fins(finbase,[(length*x,girth*y,width*z*sign) for x,y,z in [(.095,-.28,1.08),(.005,-.80,1.61),(-.104,-.98,1.78),(-.096,-.64,1.35),(-.067,-.28,.91)]],fin,SKIN,.03)
        tube([finbase,(0,-.73*girth,1.61*width*sign),(-.104*length,-.98*girth,1.78*width*sign)],.008,ventral,PEARL,4,.001)
        tube([(.168*length,.57*girth*math.cos(pi*i/6),sign*width*(.71+.19*math.sin(pi*i/6))) for i in range(7)],.004,fin,SKIN,4)
        if streamer:
            tube([(.28*length,-.3*girth,.45*width*sign),(.20*length,-1.2*girth,1.2*width*sign),(-.04*length,-1.6*girth,1.2*width*sign),(-.33*length,-1.32*girth,1.8*width*sign)],.008,ventral,PEARL,5,.001)
    for side in (-1,1):
        finbase=(-.32*length,0.,0.)
        arc=[(-.33,.08),(-.404,.57),(-.52,1.),(-.487,.52),(-.432,.04)]
        fins(finbase,[(x*length,tail*y*side,.016*sin(x*41)) for x,y in arc],fin,SKIN)
        tube([finbase,(-.413*length,tail*.53*side,.004),(-.52*length,tail*side,-.005)],.011,ventral,PEARL,5,.001)
    ray=[(.122,.93),(.04,1.+crest),(-.129,1.+crest*.64),(-.197,.96),(-.265,.45)]
    fins((-.043*length,.49*girth,0),[(length*x,girth*y,0) for x,y in ray],fin,SKIN)
    tube([(length*x,girth*y,0) for x,y in ray],.005,ventral,PEARL,4,.002)
    finish(1.)

def rayfish():
    begin('fish3','云页鳐','水生物')
    egg((.04,0,0),(.458,.087,.251),'77ccce',SKIN,16,7)
    for s in (-1,1):
        wing=[(.39,0,.14),(.22,.026,.313),(-.16,.037,.71),(-.30,.084,.808),(-.23,.046,.55),(-.37,-.012,.17)]
        fins((.0,.0,0),[(x,y,z*s) for x,y,z in wing],'438799',SKIN,.074)
        tube([(x,y,z*s) for x,y,z in wing],.013,'e2fbd4',PEARL,4,.004)
        for i in range(5):
            egg((.14-.058*i,.074+i*.004,s*(.235+i*.076)),(.046-i*.005,.01,.024),'aee7c8',PEARL,7,3)
        egg((.292,.068,.084*s),(.036,.027,.034),INK,GLAZE,8,4)
    tube([(-.243,0,0),(-.48,.03,0),(-.78,.045,.069),(-1.04,.108,.048)],.042,CYAN,SKIN,7,.002)
    finish(2.)

def medusa():
    begin('fish2','茶灯水母','水生物')
    pot((0,0,0),[(.01,.014),(.187,-.01),(.221,.019),(.178,.043),(.157,.141),(.118,.207),(.071,.23),(.001,.238)],'ffc895',PEARL,24,1.,.06,.008)
    for j in range(8):
        a=j*tau/8
        tube([(r*cos(a),y,r*sin(a)) for r,y in [(.2,.01),(.17,.105),(.124,.208),(.011,.244)]],.005,'fff2b5',PEARL,4)
        tube([(.146*cos(a)+.027*sin(a+i),.02-(.029+.009*(j%3))*i,.146*sin(a)+.015*cos(a-i)) for i in range(10)],.013,'ffd09d',SKIN,5,.003)
    egg((0,.007,0),(.084,.101,.084),'fff6be',LIGHT)
    finish(3.)

def snail():
    begin('fish5','花瓷翼螺','水生物')
    egg((.043,.011,0),(.137,.06,.082),'9bdab6',SKIN,10,6)
    for s in [-1,1]:
        pts=[]
        for j in range(38):
            a=pi*4.17*j/37
            r=.127*(1.-.88*j/37)
            pts.append((-.01+r*cos(a),.132+r*sin(a),s*(.024+.002*j)))
        tube(pts,.04,'bb8dc6',GLAZE,7,.021)
        egg((-.02,.132,.019*s),(.114,.115,.084),'7d92ce',SKIN,12,6)
        tube([(.13,.04,.027*s),(.198,.14,.06*s)],.009,CYAN,SKIN,4,.005)
        egg((.199,.134,.062*s),(.015,.016,.015),GOLD,PEARL,7,4)
        fins((0,0,0),[(.11,0,.04*s),(.04,.015,.161*s),(-.096,.062,.224*s),(-.11,0,.09*s)],'7dc8ad',PEARL,.03)
    finish(2.)

def shrimp():
    begin('fish6','流苏晶虾','水生物')
    for i in range(6):
        t=i/6
        egg((.14-t*.4,.024+.065*sin(t*pi)-.091*t,0),(.094-.045*t,.062-.036*t,.054-.024*t),'f9a486' if i%2==0 else 'ffe8ac',SKIN,8,5)
    for s in (-1,1):
        for i in range(4):
            x=.136-.059*i
            tube([(x,0,.029*s),(x+.012,-.039,.06*s),(x-.05,-.105,.107*s)],.009,'ffd096',PEARL,4,.003)
        tube([(.196,.045,.038*s),(.29,.15,.132*s),(.18,.236,.209*s),(-.085,.178,.235*s)],.007,'fff2d3',PEARL,4,.001)
        egg((.18,.068,.052*s),(.017,.021,.017),INK,GLAZE,8,4)
        fins((-.175,-.04,0),[(-.213,-.029,0),(-.312,.012,.055*s),(-.29,-.067,.082*s),(-.224,-.088,0)],'ffba86',SKIN)
    finish(1.)

def basket():
    begin('basket','漏编竹鱼篓')
    pot((0,0,0),[(.01,.002),(.23,.002),(.27,.15),(.246,.31),(.192,.425),(.167,.47),(.16,.445),(.181,.41),(.21,.31),(.22,.09),(.01,.062)],'6e492f',WEAVE,24,.91,.025)
    for i in range(18):
        a=tau*i/18
        tube([(r*cos(a),y,r*.91*sin(a)) for r,y in [(.23,.008),(.271,.152),(.25,.308),(.183,.466)]],.009,RATTAN,WEAVE,5)
    for j in range(13):
        y=.01+.032*j
        r=.27-.81*(y-.15)**2
        tube([((r+.008*cos(pi*i))*cos(tau*i/36),y,(r+.008*cos(pi*i))*sin(tau*i/36)*.91) for i in range(37)],.011,STRAW if j%4==0 else RATTAN,WEAVE,4,cap=False)
    rim((0,.465,0),.18,.021,STRAW,WEAVE,.9)
    tube([(.23*cos(pi*i/16),.32+.397*sin(pi*i/16),.037*sin(tau*i/16)) for i in range(17)],.019,COPPER,WEAVE,7)
    tube([(.16,.455,.09),(.218,.31,.148),(.223,.17,.178)],.012,RED,WEAVE,6)
    egg((.222,.157,.183),(.041,.051,.035),CYAN,GLAZE)
    finish()

def lantern():
    begin('lamp','鱼骨纱灯')
    pot((0,0,0),[(0,.002),(.126,.002),(.17,.022),(.134,.055),(.146,.077),(.148,.103)],OAK,WOOD,16)
    profile=[(.132,.089),(.181,.135),(.223,.225),(.214,.34),(.174,.431),(.126,.492)]
    pot((0,0,0),profile,'ffbf59',LIGHT,24,1,.055)
    for i in range(12):
        a=i*tau/12
        tube([((r+.006)*cos(a),y,(r+.006)*sin(a)) for r,y in profile],.0065,OAK,WOOD,5)
    for y,r in [(.102,.153),(.485,.143),(.27,.223)]: rim((0,y,0),r,.0095,GOLD,METAL)
    pot((0,0,0),[(.124,.482),(.17,.537),(.167,.56),(.096,.575),(.03,.628),(.008,.643)],COPPER,METAL,16)
    tube([(.122*cos(pi*i/12),.567+.20*sin(pi*i/12),0) for i in range(13)],.009,GOLD,METAL,5)
    finish()

def stove():
    begin('stove','青铜耳白釉鱼灶')
    pot((0,0,0),[(.012,.001),(.634,.001),(.706,.06),(.69,.138),(.62,.186),(.57,.695),(.639,.739),(.66,.815),(.61,.85),(.29,.843),(.24,.51),(.048,.48)],'536771',STONE,32,1.,.022)
    for h,r in [(.117,.70),(.196,.625),(.731,.631),(.836,.64)]:
        rim((0,h,0),r,.019,COPPER,METAL)
    for j in range(12):
        a=tau*j/12
        if abs(cos(a))<.60 and sin(a)>0: continue
        tube([(.62*cos(a),.211,.62*sin(a)),(.591*cos(a),.692,.591*sin(a))],.015,'94b0aa',STONE)
    egg((0,.392,.577),(.343,.237,.068),INK,DARK,20,10)
    egg((0,.347,.634),(.242,.154,.026),FIRE,LIGHT,16,7)
    tube([(.339*cos(pi*i/15),.337+.298*sin(pi*i/15),.641-.035*sin(pi*i/15)) for i in range(16)],.041,COPPER,METAL)
    for i in range(5):
        x=i*.099-.21
        tube([(x*.6,.297,.606),(x,.220,.862-.04*(i%3))],.041,OAK,WOOD,8)
        tube([(x*.6,.296,.69),(x*.56,.390,.677),(x*.71,.473+.064*sin(i*2.1),.673)],.026,'ffc461',LIGHT,6,.002)
    pot((0,0,0),[(.003,.738),(.286,.758),(.371,.834),(.436,1.03),(.434,1.114),(.46,1.153),(.461,1.183),(.42,1.191),(.402,1.14),(.393,1.022),(.308,.862),(.006,.831)],'acd5bd',GLAZE,40,1,.009)
    for h,r in [(1.132,.45),(1.18,.459),(.949,.416)]:
        rim((0,h,0),r,.009,GOLD,METAL)
    for i in range(10):
        a=tau*i/10
        tube([(.442*cos(a+j*.012),1.037+.041*sin(pi*j/12),.442*sin(a+j*.012)) for j in range(-10,11)],.008,JADE,GLAZE,4)
    for s in [-1,1]:
        tube([(s*(.424+.167*sin(pi*j/14)),1.019+.087*sin(pi*j/14),.127*cos(pi*j/14)) for j in range(15)],.028,COPPER,METAL,9)
    pot((0,0,0),[(.409,1.085),(.304,1.088),(.001,1.088)],'f9c578',SOUP,32)
    for j in range(10):
        a=j*tau/10
        rim((.235*cos(a),1.092,.28*sin(a)),.029,.009,'669c53',LEAF,.77,9)
    tube([(.07,1.081,.046),(.206,1.297,.279),(.345,1.572,.553)],.023,OAK,WOOD,8,.037)
    egg((.298,1.49,.476),(.046,.056,.057),GOLD,METAL)
    finish()

def soup():
    begin('soup','镜鳞双葱鱼羹')
    pot((0,0,0),[(.006,0),(.091,0),(.103,.023),(.102,.033),(.152,.056),(.198,.109),(.228,.17),(.231,.19),(.225,.196),(.212,.18),(.18,.122),(.135,.09),(.003,.078)],GLASS,GLAZE,40,1,.019)
    rim((0,.184,0),.228,.0048,GOLD,METAL)
    rim((0,.142,0),.217,.006,JADE,GLAZE)
    rim((0,.025,0),.10,.005,JADE,GLAZE)
    for i in range(14):
        a=i*tau/14
        egg((.203*cos(a),.116,.203*sin(a)),(.009,.013,.009),JADE,GLAZE,7,4)
    pot((0,0,0),[(.208,.16),(.14,.161),(.003,.162)],'f3ce89',SOUP,36)
    for i in range(4):
        x=.045*i-.078
        egg((x,.17,.035-.024*i),(.043,.024,.093),'fff3ce',GLAZE,14)
        tube([(x+.017*cos(pi*j/8),.181+.012*sin(pi*j/8),.088-.024*i-.015*j) for j in range(9)],.005,'69918e',SKIN,5)
    for j in range(14):
        a=j*tau/14
        rim((.146*cos(a),.173,.14*sin(a)),.013,.004,'5a963f' if j%2 else 'b2d97e',LEAF,.7,8)
    for j in range(6):
        egg((.017*j-.051,.193+.008*sin(j),.022*sin(j*2)),(.012,.009,.012),'e67536',SOUP,8,4)
    finish()

seat()
basket()
lantern()
stove()
soup()
scaled_fish(0,'月梭鲥','76c1c5','edf9d7','9ae0d5',.96,.107,.062,.161,.53)
scaled_fish(1,'盏纹鳅','74938a','ebbf6a','b6794d',.83,.057,.046,.093,.33,True)
medusa()
rayfish()
scaled_fish(4,'青穗鲹','4298a7','daf9e7','ceeb83',.71,.096,.054,.162,1.21)
snail()
shrimp()
scaled_fish(7,'紫霞绸尾','897fca','ffc6bc','a997df',1.11,.186,.093,.37,.61,True)
data=b'MP25'+struct.pack('<II',1,len(sections))+b''.join(sections)
TARGET.write_bytes(data)
meta={'Blender':bpy.app.version_string,'轴':'运行时 X 东 Y 上 Z 南。母件 X 东 Z 上 Y 北。','单位':'米','物件':inventory,'字节':len(data),'sha256':hashlib.sha256(data).hexdigest()}
(ROOT/'proof/25_workshop.json').write_text(json.dumps(meta,ensure_ascii=False,indent=2),encoding='utf8')
file=str(ROOT/'sources/25_workshop.blend')
bpy.ops.wm.save_as_mainfile(filepath=file,compress=True,check_existing=False)
print('母件已保存',len(objects),'个，可运行网格',len(data),'字节')
