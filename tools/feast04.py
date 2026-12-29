"""04 专有造型，米制。竹屉、食具和海味共用顶点着色，均可离线重建。"""
import bpy
import json
import math
import random
import struct
from math import sin, cos, pi, tau, sqrt
from mathutils import Vector
from pathlib import Path

HERE = Path(__file__).resolve().parents[1] / "build" / "interior-r4"
OUT = HERE/"play/districts/glass_tide/modules/04_rooms/tableware"
assert bpy.app.version[:3]==(4,5,16)
palette = {}
stats = {}
def rgb(hexcode):
    if not isinstance(hexcode,str):
        return Vector(hexcode)
    if hexcode not in palette:
        palette[hexcode] = Vector([((v/255+.055)/1.055)**2.4 for v in bytes.fromhex(hexcode)])
    return palette[hexcode]

def start():
    global points,colors,faces,rng
    bpy.ops.wm.read_factory_settings(use_empty=True)
    points,colors,faces = [],[],[]
    rng = random.Random(409)

def pt(p,c):
    points.append(p)
    colors.append((*rgb(c),1))
    return len(points)-1

def bridge(a,b,wrap=True):
    for i in range(len(a) if wrap else len(a)-1):
        k=(i+1)%len(a)
        f = tuple(dict.fromkeys([a[i],a[k],b[k],b[i]]))
        if len(f)>=3:
            faces.append(f)

def lathe(pos,profile,n=32,scale=(1,1,1),angle=0,detail=None):
    # Blender 坐标 Z 向上，Y 轴为 Godot 的 -Z。
    last=None
    for k,(r,h,c) in enumerate(profile):
        ring=[]
        for i in range(n if r else 1):
            t = i*tau/n
            radius,level,color = detail(t,r,h,c,k,i) if detail else (r,h,c)
            x = scale[0]*cos(t)*radius
            y = scale[1]*sin(t)*radius
            p=(pos[0]+x*cos(angle)-y*sin(angle),pos[1]+x*sin(angle)+y*cos(angle),pos[2]+level*scale[2])
            ring.append(pt(p,color))
        if not r:
            ring*=n
        if last:
            bridge(last,ring)
        last=ring

def oval(p,size,c,n=12,m=7,angle=0,detail=None):
    prof = [(0,-1,rgb(c)*.5)]
    for j in range(1,m):
        a=j*pi/m-pi/2
        prof.append((cos(a),sin(a),rgb(c)*(.86+.14*sin(a))))
    lathe(p,prof+[(0,1,c)],n,size,angle,detail)

def tube(path,r,c,n=6):
    path = list(map(Vector,path))
    ref = Vector((0,0,1))
    last=None
    for i,p in enumerate(path):
        v=(path[min(len(path)-1,i+1)]-path[max(i-1,0)]).normalized()
        if abs(ref.dot(v))>.99:
            ref=Vector((1,0,0))
        side = v.cross(ref).normalized()
        ref = side.cross(v)
        rad = r[i] if isinstance(r,list) else r
        ring = [pt(p+rad*(ref*cos(j*tau/n)+side*sin(j*tau/n)),c) for j in range(n)]
        if last is None:
            faces.append(tuple(reversed(ring)))
        else:
            bridge(last,ring)
        last=ring
    faces.append(tuple(last))

def save(name,rough=.38,metal=0):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(points,[],faces)
    mesh.validate()
    mesh.update()
    attr=mesh.color_attributes.new(name="彩绘",type="BYTE_COLOR",domain="POINT")
    for i,c in enumerate(colors):
        attr.data[i].color=c
    for p in mesh.polygons:
        p.use_smooth=True
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    mesh.color_attributes.active_color=attr
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value=rough
    shader.inputs["Metallic"].default_value=metal
    color=mat.node_tree.nodes.new("ShaderNodeVertexColor")
    color.layer_name=attr.name
    mat.node_tree.links.new(color.outputs["Color"],shader.inputs["Base Color"])
    mesh.materials.append(mat)
    dest=OUT/(name+".glb")
    bpy.ops.export_scene.gltf(filepath=str(dest),export_format="GLB",export_animations=False,
                              export_vertex_color="ACTIVE",export_materials="EXPORT")
    raw=dest.read_bytes()
    info=json.loads(raw[20:20+struct.unpack_from("<I",raw,12)[0]])
    prim=info["meshes"][0]["primitives"][0]
    assert "COLOR_0" in prim["attributes"] and len(raw)<3_000_000
    box=info["accessors"][prim["attributes"]["POSITION"]]
    stats[name]={"bytes":len(raw),"triangles":info["accessors"][prim["indices"]]["count"]//3,
                 "min":box["min"],"max":box["max"]}
    print(name,stats[name])

def band(pos,r,h,width,c,n=36):
    lathe(pos,[(r-width,h,c),(r,h-width,c),(r+width,h,c),(r,h+width,c),(r-width,h,c)],n)

O=(0,0,0)
gold="f3b351"
cream="fff2d1"
jade="116271"
plum="b52822"
def rice():
    start()
    # 釉色沿足圈、莲瓣腹、翻唇和内壁变化。起伏的色带配同一圈小米珠。
    def petals(t,r,h,c,k,i):
        if k in (6,7,8):
            lobes=.5+.5*cos(t*12)
            return r,h+.0038*lobes,rgb(c)*(.78+.22*lobes)
        return r,h,c
    lathe(O,[(0,.006,jade),(.039,.006,jade),(.041,0,jade),(.048,0,"bc7337"),
          (.049,.009,"156067"),(.067,.019,"128490"),(.083,.034,"22a1a1"),
          (.086,.038,cream),(.089,.042,"1d9096"),(.1,.058,jade),(.11,.083,"146576"),
          (.111,.088,gold),(.109,.09,"ffe297"),(.105,.089,cream),(.104,.085,"d2fff1"),
          (.102,.079,"9cdedb"),(.1,.076,jade),(.099,.074,"9cdedb"),(.091,.055,cream),
          (.064,.023,"a1d7cf"),(0,.014,"91babc")],72,detail=petals)
    for i in range(12):
        t=i*tau/12
        oval((.099*cos(t),.099*sin(t),.057),(.0019,.004,.006),gold,7,4,t)
    lathe(O,[(0,.070,"bb6226"),(.064,.070,"ed983e"),(.0968,.070,"ffb840"),
             (.097,.072,"ffcf76"),(0,.071,"dd7421")],36)
    for i in range(7):
        phi = i*tau/6
        radius = .059 if i else 0
        tint=[cream,"fff9e9","ffc5b0",cream,"d8efb1","fff6df","fffaf1"][i]
        oval((radius*cos(phi),radius*sin(phi),.074+rng.uniform(-.003,.003)),
             (.026,.026,.024),tint,16,10)
    for i in range(6):
        t = tau*(i+.5)/6
        oval((.077*cos(t),.077*sin(t),.072),(.005,.009,.0048),plum,8,5,t+.6)
        for j in range(3):
            d=t+j*.19
            oval((.035*cos(d),.035*sin(d),.0716),(.004,.002,.0016),"ffda67",6,3,d)
    # 瓷勺稳放于碗右侧，勺底与柄尾在同一承托平面。
    lathe((.152,.055,0),[(0,0,jade),(.48,0,jade),(.83,.009,"74cbc4"),
          (1,.019,cream),(.97,.022,gold),(.91,.022,cream),(.62,.011,"d4f3e4"),(0,.006,"9fdad1")],
          22,(.031,.044,1))
    tube([(.152,.017,.017),(.152,-.005,.018),(.152,-.075,.011),(.152,-.115,.009)],
         [.008,.006,.007,.009],jade,10)
    for i in range(2):
        tube([(.152,-.079-i*.007,.011),(.152,-.082-i*.007,.0106)],.0077,gold,10)
    save("osmanthus_rice",.24)

def basket():
    start()
    # 两层曲竹，深浅错缝的篾条、压边、两组缝合竹钉。
    def bamboo(t,r,h,c,k,i):
        return r,h,rgb(c)*(.91+.06*sin(5*t+k*.1)+.028*cos(39*t)+.04*sin(4*k))
    for j in range(2):
        p=(0,0,j*.104)
        lathe(p,[(0,0,"8d4f27"),(.174,0,"985626"),(.181,.004,"c37a36"),
            (.182,.009,"f8be64"),(.18,.014,"bf712d"),(.18,.018,"e49744"),
            (.18,.04,"ffd07c"),(.18,.076,"f1a850"),(.18,.092,"de883b"),
            (.182,.095,"ffe09d"),(.182,.101,"ffc276"),(.18,.104,"fee19d"),
            (.17,.104,"ffdb85"),(.169,.099,"e0943b"),(.169,.065,"9f5820"),
            (.15,.06,"df9746"),(0,.06,"bb7537")],48,detail=bamboo)
        for i in range(6):
            t=tau*i/6+j*.91
            for sign in [-1,1]:
                tube([(.18*cos(t+sign*a),.18*sin(t+sign*a),z+p[2])
                      for a,z in [(-.043,.035),(0,.052),(.043,.069)]],.0025,"8b431e",5)
    # 莲叶上放的褶面奶黄包，底部压平。
    lathe(O,[(0,.164,"315d33"),(.161,.164,"658934"),(.16,.167,"869739"),(0,.167,"618038")],30)
    for i in range(7):
        phi=i*tau/6+.17
        dist=.105 if i else 0
        p=(dist*cos(phi),dist*sin(phi),.167)
        tint="fff1cd" if i%3 else "ffc56d"
        lathe(p,[(0,0,"c78942"),(.034,0,"db9c55"),(.047,.016,tint),(.048,.038,tint),
                 (.039,.058,tint),(.021,.072,tint),(.011,.079,"ffe89b"),(.004,.072,"f6c47b"),
                 (0,.068,"bf7723")], 30, detail=lambda t,r,h,c,k,i:
                 (r*(1+.062*sin(10*t+h*18)*max(0,k-2)/4),h,rgb(c)*(1+.084*sin(10*t+h*18)*max(0,k-2)/4)))
        oval((p[0],p[1],.242),(.005,.005,.005),plum,8,4)
    save("bamboo_steamer",.55)

def on_plate(name):
    # 由实际雕花木盘的上表面承托。上层网格复用盘的原点与朝向。
    import sys
    sys.path.insert(0,str(Path(__file__).resolve().parent))
    from convert04 import support
    bpy.ops.import_scene.gltf(filepath=str(OUT/"carved_wooden_plate.glb"))
    plate=bpy.data.objects["carved_wooden_plate"]
    def sit(fn):
        first=len(points)
        initial=len(faces)
        fn()
        probe=bpy.data.meshes.new("底")
        probe.from_pydata(points[first:],[],[tuple(i-first for i in f) for f in faces[initial:]])
        part=bpy.data.objects.new("探针",probe)
        height=support(plate,part)
        for i in range(first,len(points)):
            points[i]=Vector(points[i])+Vector((0,0,height))
        bpy.data.objects.remove(part,do_unlink=True)
        bpy.data.meshes.remove(probe)
    if name=="hawthorn":
        for i in range(7):
            a=i*tau/6+.11
            r=.068 if i else 0
            x,y=r*cos(a),r*sin(a)
            def sweet():
                oval((x,y,.031),(.032,.032,.031),["da3720","ff9320","d32f18"][i%3],14,9)
                tube([(x,y,.06),(x+.004,y+.002,.067)],.0017,"765024",5)
                oval((x-.009,y,.063),(.013,.005,.0018),"6b9239",8,4,a*.1)
            sit(sweet)
    else:
        for x,y,s in [(-.047,-.015,1),(.038,.029,.73),(.044,-.046,.56)]:
            def weight():
                lathe((x,y,0),[(0,0,"8b5420"),(.045,0,"ba803c"),(.046,.012,gold),
                    (.04,.016,"a16d32"),(.031,.06,"966833"),(.025,.067,gold),
                    (.014,.069,"825322"),(.014,.077,"78532b"),(.023,.081,gold),
                    (.022,.093,"ffe5a1"),(0,.093,gold)],24,(s,s,s))
            sit(weight)
    bpy.data.objects.remove(plate,do_unlink=True)
    save(name,.3,.35 if name=="weights" else 0)

def catch():
    start()
    # 青背、珠光侧线与浅腹。鱼侧卧于案上，鱼鳍、眼、鳃线均取自同一剖面。
    prof=[(-.30,.003,.004),(-.281,.034,.023),(-.235,.066,.043),
          (-.173,.096,.058),(-.126,.105,.065),(-.052,.112,.068),
          (.035,.097,.061),(.101,.076,.047),(.164,.048,.033),
          (.207,.027,.019),(.235,.021,.016),(.249,.014,.009),(.254,.001,.001)]
    def spine(x):
        return .01-.017*cos(9*x),.068+.006*sin(7*x+.364)
    def point(x,y):
        for a,b in zip(prof,prof[1:]):
            if a[0]<=x<=b[0]:
                f=(x-a[0])/(b[0]-a[0])
                w,h=[a[i]+f*(b[i]-a[i]) for i in (1,2)]
                mid,z=spine(x)
                return (x,y,z+h*sqrt(max(0,1-((y-mid)/w)**2)))
        raise ValueError(x)
    last=None
    for i,(x,w,h) in enumerate(prof):
        ring=[]
        mid,base=spine(x)
        for k in range(20):
            t=k*tau/20
            u=cos(t)
            c=rgb("fcdfad").lerp(rgb("c4edf1"),min(1,1.66*(u+1)))
            c=c.lerp(rgb("63bdb4"),min(1,max(0,(u+.09)*1.63)))
            c=c.lerp(rgb("316581"),min(1,max(0,(u-.34)*1.7)))
            if i in (2,3):
                c=c.lerp(rgb("269189"),.26)
            ring.append(pt((x,mid+w*u,base+h*sin(t)),c))
        if last:
            bridge(last,ring)
        else:
            faces.append(tuple(reversed(ring)))
        last=ring
    faces.append(tuple(last))
    eye = Vector(point(-.229,.038))
    for level,r,h,c in [(0,.021,.008,"143e4c"),(.004,.017,.006,"ffd673"),(.007,.012,.006,"132132"),(.012,.004,.003,"fffdeb")]:
        oval(eye+Vector((-.005 if level>.015 else 0,0,level)),(r,r,h),c,12,5)
    for dx,c in [(0,"205264"),(.008,"f3c491")]:
        tube([point(-.175+.036*cos(t)+dx,.081*sin(t)) for t in [i*.23 for i in range(-6,7)]],.003,c,5)
    tube([point(x,y) for x,y in [(-.298,.017),(-.281,.008),(-.26,-.001),(-.247,-.007)]],.0024,"603c38")
    # 尾鳍两瓣，中间内收；沿鳍条加浅色脊。给薄鳍厚度以保留轮廓。
    def fan(root,edge):
        mid=Vector(root)
        ribs=[Vector(v) for v in edge]
        for sign in [-1,1]:
            shift=Vector((0,0,.0025*sign))
            start=pt(mid+shift,"165064")
            strip=[pt(q+shift,"fdb669" if i%2==0 else "dc672c") for i,q in enumerate(ribs)]
            for j in range(len(strip)-1):
                ids=(start,strip[j],strip[j+1])
                a,b,c=[Vector(points[i]) for i in ids]
                faces.append(ids if (b-a).cross(c-a).z*sign>0 else tuple(reversed(ids)))
        for q in ribs[::2]:
            tube([mid,q],[.0038,.0013],"ffbb5e",5)
    fan((.21,.015,.07),[(.238,.04,.069),(.315,.115,.059),(.309,.072,.063),
                         (.288,.043,.069),(.271,.014,.07),(.283,-.019,.064),
                         (.308,-.047,.06),(.324,-.089,.045),(.234,-.007,.07)])
    fan((-.018,.074,.068),[(-.106,.072,.068),(-.039,.144,.055),(-.029,.128,.056),
                            (.002,.135,.051),(.026,.106,.064),(.119,.069,.068),(.11,.05,.068)])
    fan((-.115,-.025,.127),[(-.094,-.044,.124),(-.051,-.084,.123),(.011,-.073,.134),
                             (-.044,-.044,.14),(-.084,-.033,.131)])
    # 珠光侧线与错列鳞光。
    tube([point(x,.009+.005*sin(x*26)) for x in [-.13,-.09,-.05,.03,.10,.165,.211]],.0026,"ffe7a1",5)
    for j in range(3):
        for i in range(9-j):
            x=-.108+.029*i+.012*(j%2)
            y=.024+.015*j
            v=point(x,y)
            oval(v,(.008,.004,.0019),rng.choice(["9be6d6","f7e7ac","86c4cd"]),6,3,.37)
    z=min(p[2] for p in points)
    for i,p in enumerate(points):
        points[i]=Vector(p)-Vector((.012,.016,z))
    save("tide_bream",.34,.07)

def generate():
    rice()
    basket()
    for name in ("hawthorn","weights"):
        start()
        on_plate(name)
    catch()
    (HERE/"art04.json").write_text(json.dumps(stats,indent=2),encoding="utf8")

if __name__=="__main__":
    generate()
