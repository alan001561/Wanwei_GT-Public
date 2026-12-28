"""铜铃栈城手艺间。用 Blender 后台建可编辑米制母件，烘出不依赖导入器的网格。"""
import bpy
import json
import math
import struct
import hashlib
from pathlib import Path
from math import sin, cos, pi, tau
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "project/districts/glass_deep/22_bellarch"
V = Vector
UP = V((0, 1, 0))
X = V((1, 0, 0))
Z = V((0, 0, 1))

# 类别与运行时 22_skin.gdshader 对齐。RGB 是颜料的 sRGB 值，最后一位为材质号。
P = {
    "榆木": ("a26135", 0), "沉木": ("532e23", 0), "梓木": ("d19555", 0),
    "漆红": ("973a29", 1), "墨漆": ("253840", 1), "朱砂": ("cd5131", 1),
    "熟铜": ("c98b44", 2), "鎏金": ("f2bd62", 2), "青铜": ("43877b", 3),
    "铜绿": ("296156", 3), "石": ("445968", 4), "布": ("e6d0a1", 5),
    "橙灯": ("ffaf49", 6), "白米": ("ffe9bf", 8), "青瓷": ("9bd9bd", 8),
    "釉边": ("1e6263", 8), "荷叶": ("679443", 10), "麻": ("c49159", 11),
    "铁": ("313e45", 15), "蜜": ("ee8838", 8), "梅": ("a72b26", 8)
}
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.name = "22_手艺间"
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = 1.0
M = {}
for title, (hexcode, mode) in P.items():
    rgb = [int(hexcode[k:k + 2], 16) / 255 for k in (0, 2, 4)]
    mat = bpy.data.materials.new("22_" + title)
    mat.diffuse_color = tuple(c ** 2.2 for c in rgb) + (1.0,)
    mat.use_nodes = True
    bs = mat.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = mat.diffuse_color
    bs.inputs["Metallic"].default_value = .73 if mode in (2, 3, 15) else .02
    bs.inputs["Roughness"].default_value = .24 if mode in (1, 2, 8) else .62
    if mode == 6:
        bs.inputs["Emission Color"].default_value = mat.diffuse_color
        bs.inputs["Emission Strength"].default_value = 1.7
    M[title] = mat

def frame(axis):
    w = V(axis).normalized()
    u = w.cross(X if abs(w.x) < .86 else UP).normalized()
    return u, w.cross(u).normalized(), w

class Piece:
    def __init__(self, name, origin):
        self.name, self.origin = name, origin
        self.pts, self.ix, self.panels, self.color, self.uv = [], {}, [], [], []
        self.smooth = []

    def face(self, pts, pigment, ref=None, smooth=False, tex=None):
        pts = [V(p) for p in pts]
        n = (pts[1] - pts[0]).cross(pts[2] - pts[0])
        if n.length < 1e-10:
            raise ValueError((self.name, pts))
        if tex is None:
            u = (pts[1] - pts[0]).normalized()
            v = n.normalized().cross(u)
            tex = [((p - pts[0]).dot(u), (p - pts[0]).dot(v)) for p in pts]
        if ref is not None and n.dot(V(ref)) < 0:
            pts.reverse()
            tex = list(reversed(tex))
        face = []
        for p in pts:
            key = tuple(round(v, 6) for v in (p.x, -p.z, p.y))
            if key not in self.ix:
                self.ix[key] = len(self.pts)
                self.pts.append(key)
            face.append(self.ix[key])
        self.panels.append(face)
        self.color.append(pigment)
        self.smooth.append(smooth)
        self.uv.extend(tex)

    def turn(self, c, profile, pigment, axis=UP, sides=20, caps=True, smooth=True, phase=0):
        c = V(c)
        u, v, w = frame(axis)
        rings = []
        for h, r in profile:
            rings.append([c + h * w + r * (cos(tau * j / sides + phase) * u +
                           sin(tau * j / sides + phase) * v) for j in range(sides)])
        dist = 0
        for k in range(len(rings)-1):
            a, b = rings[k:k+2]
            r = profile[k][1]
            nd = dist + (a[0] - b[0]).length
            for j in range(sides):
                l = (j+1) % sides
                u0 = j * tau * r / sides
                u1 = (j + 1) * tau * r / sides
                self.face([a[j], a[l], b[l], b[j]], pigment, smooth=smooth,
                          tex=[(u0, dist), (u1, dist), (u1, nd), (u0, nd)])
            dist = nd
        if caps:
            self.face(rings[0], pigment, -w)
            self.face(rings[-1], pigment, w)

    def rod(self, a, b, r, pigment="熟铜", sides=8):
        a, b = V(a), V(b)
        length = (b - a).length
        self.turn(a, [(0, r), (length, r)], pigment, (b-a), sides, smooth=False)

    def beam(self, a, b, width, depth, pigment, ref=UP):
        a, b = V(a), V(b)
        w = (b-a).normalized()
        if abs(w.dot(ref)) > .99:
            ref = Z
        u = w.cross(ref).normalized()
        v = u.cross(w).normalized()
        hw, hd = width * .5, depth * .5
        r = min(hw, hd)*.29
        section = [(hw-r, -hd), (hw, -hd+r), (hw, hd-r), (hw-r, hd),
                   (-hw+r, hd), (-hw, hd-r), (-hw, -hd+r), (-hw+r, -hd)]
        p = [u * x + v * y for x, y in section]
        for i, q in enumerate(p):
            n = p[(i+1) % 8]
            self.face([a+q, b+q, b+n, a+n], pigment, q+n)
        self.face([a+q for q in p], pigment, -w)
        self.face([b+q for q in p], pigment, w)

    def rim(self, c, rad, thick, pigment, axis=UP, sides=20, seg=6):
        p = [(thick * sin(tau*j/seg), rad + thick * cos(tau*j/seg)) for j in range(seg+1)]
        self.turn(c, p, pigment, axis, sides, caps=False)

    def done(self):
        data = bpy.data.meshes.new("22_" + self.name)
        data.from_pydata(self.pts, [], self.panels)
        if data.validate(verbose=False):
            raise ValueError(self.name + " 网格未通过校验")
        palette = list(dict.fromkeys(self.color))
        for label in palette:
            data.materials.append(M[label])
        for i, poly in enumerate(data.polygons):
            poly.material_index = palette.index(self.color[i])
            poly.use_smooth = self.smooth[i]
        uv = data.uv_layers.new(name="22_米制展开")
        for loop, val in zip(uv.data, self.uv):
            loop.uv = val
        data.update()
        obj = bpy.data.objects.new("22_" + self.name, data)
        obj["轴向"] = "母件 +Z 上。运行时 +Y 上；原点为挂点或落地点"
        scene.collection.objects.link(obj)
        obj.location = self.origin
        return obj

def bell():
    a = Piece("余音铃", (0, 0, 1.5))
    a.rim((0,-.095,0), .099, .025, "熟铜", Z, 16)
    a.turn((0,0,0), [(-.76,.34),(-.72,.345),(-.65,.29),(-.5,.254),(-.27,.224),
                     (-.21,.18),(-.18,.113),(-.16,.05)], "青铜", sides=24, caps=False)
    a.turn((0,0,0), [(-.748,.316),(-.53,.227),(-.265,.199)], "铜绿", sides=24, caps=False)
    for y, r, t in [(-.74,.34,.018),(-.653,.289,.012),(-.341,.236,.009),(-.25,.214,.015)]:
        a.rim((0,y,0),r,t,"鎏金",sides=24)
    for i in range(12):
        d = V((cos(tau*i/12),0,sin(tau*i/12)))
        t = d.cross(UP)
        q = d*.26-UP*.503
        a.face([q-UP*.12+d*.026,q+t*.041,q+UP*.13-d*.018,q-t*.041],"熟铜",d)
        a.rod(q,q+d*.022,.019,"鎏金",6)
    a.rod((0,-.18,0),(0,-.91,0),.019,"铁")
    a.turn((0,-.82,0), [(-.075,.028),(-.03,.068),(.04,.061),(.075,.02)],"熟铜",sides=10)
    for i in (-1,1):
        a.face([(0,-.88,0),(.058*i,-.92,0),(.092*i,-1.21,.065),(0,-1.14,.1)],"朱砂",Z)
    return a.done()

def wheel():
    a = Piece("复槽轮", (2, 0, 1.4))
    a.turn((0,0,0), [(-.38,.18),(-.35,.29),(-.28,.22),(.28,.22),(.35,.29),(.38,.18)],"沉木",Z,20)
    for i in range(10):
        d=V((sin(i*tau/10),cos(i*tau/10),0))
        a.beam(d*.18, d*1.07,.165,.18,"榆木",Z)
        a.rod(d*.91-Z*.15,d*.91+Z*.15,.045,"鎏金",8)
    a.turn((0,0,0), [(-.19,1.129),(-.16,1.18),(-.084,1.18),(-.057,1.073),
               (.057,1.073),(.084,1.18),(.16,1.18),(.19,1.129),(.19,.924),(-.19,.924),(-.19,1.129)],
           "榆木",Z,32,caps=False,smooth=False)
    for s in (-1,1):
        a.rim((0,0,s*.194),1.085,.036,"青铜",Z,32)
        a.rim((0,0,s*.351),.235,.021,"熟铜",Z)
        a.rod((0,0,s*.37),(0,0,s*.46),.132,"铁",12)
    return a.done()

def box():
    a=Piece("三层提食", (4,0,0))
    for i in range(3):
        y=.025+i*.171
        a.turn((0,y,0),[(0,.302),(.019,.335),(.14,.344),(.156,.331),(.168,.303)],"漆红",sides=16,smooth=False)
        a.rim((0,y+.144,0),.34,.014,"熟铜",sides=16)
        a.rim((0,y+.032,0),.338,.009,"墨漆",sides=16)
    a.turn((0,0,0),[(.534,.316),(.551,.352),(.574,.347),(.607,.218),(.614,.09)],"青铜",sides=16)
    a.rim((0,.568,0),.348,.012,"鎏金",sides=16)
    for x in (-.37,.37):
        a.beam((x,.029,0),(x,.78,0),.087,.059,"沉木")
        a.rod((x,.47,-.052),(x,.47,.052),.036,"熟铜")
    a.beam((-.413,.018,0),(.413,.018,0),.09,.036,"沉木")
    a.beam((-.397,.784,0),(.397,.784,0),.087,.072,"梓木")
    a.rim((0,.856,0),.076,.015,"熟铜",Z,16)
    for z in (-1,1):
        a.face([(0,.246,z*.351),(-.084,.302,z*.351),(0,.368,z*.351),(.084,.302,z*.351)],"鎏金",Z*z)
        a.rod((0,.303,z*.345),(0,.303,z*.368),.028,"梅",8)
    return a.done()

def lamp():
    a=Piece("鱼腹灯",(5,0,1.5))
    a.rod((0,0,0),(0,-.196,0),.018,"麻")
    a.turn((0,0,0),[(-.935,.122),(-.876,.227),(-.769,.309),(-.501,.344),
            (-.32,.284),(-.216,.127)],"橙灯",sides=12,smooth=False)
    for i in range(6):
        d = V((cos(i*tau/6),0,sin(i*tau/6)))
        pts=[d*r+UP*h for h,r in [(-.91,.179),(-.769,.317),(-.501,.352),(-.32,.292),(-.23,.162)]]
        for p,q in zip(pts,pts[1:]):
            a.rod(p,q,.009,"漆红",5)
    for h in (-.92,-.224):
        a.turn((0,h,0),[(-.063,.12),(-.022,.214),(.026,.205),(.072,.078)],"青铜",sides=12)
        a.rim((0,h,0),.209,.01,"熟铜",sides=12)
    a.turn((0,-1,0),[(-.229,.046),(-.032,.025),(.053,.021)],"朱砂",sides=8)
    return a.done()

def bowl():
    a=Piece("梅子饭",(6,0,0))
    a.turn((0,0,0),[(0,.078),(.023,.081),(.039,.124),(.091,.179),(.161,.198),
                   (.171,.193),(.16,.182),(.108,.161)],"青瓷",sides=24,caps=False)
    a.rim((0,.168,0),.194,.007,"釉边",sides=24)
    a.turn((0,0,0),[(.109,.155),(.175,.169),(.207,.128),(.224,.05)],"白米",sides=16)
    a.turn((.03,.219,0),[(-.016,.034),(.007,.041),(.037,.026)],"梅",sides=10)
    for i in range(24):
        t=tau*i/24
        c=V((.116*cos(t),.206,.116*sin(t)))
        a.rod(c,c+V((cos(t+.7),0,sin(t+.7)))*.023,.008,"蜜" if i%7==0 else "白米",5)
    for z in (.22,.258):
        a.rod((-.24,.012,z),(.24,.012,z+.055),.011,"榆木")
    return a.done()

def vessel():
    a=Piece("盐釉瓮",(7,0,0))
    a.turn((0,0,0),[(0,.238),(.021,.274),(.104,.285),(.411,.384),(.614,.366),
           (.735,.245),(.788,.188),(.821,.218),(.856,.218),(.859,.177)],"釉边",sides=16)
    a.turn((0,.835,0),[(0,.214),(.046,.238),(.081,.162),(.099,.045)],"布",sides=12,smooth=False)
    for y,r in [(.775,.207),(.423,.382)]:
        a.rim((0,y,0),r,.022,"麻",sides=16)
    a.face([(-.1,.41,.389),(.1,.41,.389),(.085,.623,.37),(-.085,.623,.37)],"朱砂",Z)
    a.face([(-.065,.511,.385),(0,.457,.391),(.065,.511,.385),(0,.574,.38)],"布",Z)
    return a.done()

def cargo():
    a=Piece("竹箍粮包",(8,0,0))
    a.turn((0,0,0),[(0,.328),(.045,.371),(.224,.416),(.603,.394),(.702,.328),(.718,.215)],
        "布",sides=12,smooth=False)
    for y,r in [(.11,.395),(.167,.41),(.49,.409),(.543,.406)]:
        a.rim((0,y,0),r,.019,"麻",sides=12,seg=5)
    for i in range(6):
        d=V((cos(tau*i/6),0,sin(tau*i/6)))
        a.rod(d*.37+UP*.035,d*.418+UP*.215,.015,"麻",5)
        a.rod(d*.418+UP*.215,d*.402+UP*.601,.015,"麻",5)
        a.rod(d*.402+UP*.601,d*.304+UP*.719,.015,"麻",5)
    return a.done()

def boat():
    a=Piece("穿浪驳",(12,0,1))
    # 原点是水线，船首朝 +Z。两端上翘，舷板留出吃水。
    stations=[(-8,.41,.84),(-6.9,1.34,.47),(-5,1.88,.12),(-2,2.02,0),(2,2.02,0),
              (5,1.85,.16),(6.9,1.22,.62),(8,.234,1.14)]
    sections=[]
    for z,r,h in stations:
        sections.append([V((x*r,y+h,z)) for x,y in [(-1,1.09),(-.985,.66),(-.92,.17),
                        (-.81,-.247),(-.54,-.67),(.54,-.67),(.81,-.247),(.92,.17),(.985,.66),(1,1.09)]])
    for k,(p,q) in enumerate(zip(sections,sections[1:])):
        for i in range(len(p)-1):
            a.face([p[i],q[i],q[i+1],p[i+1]],["漆红","沉木","榆木","墨漆","沉木","墨漆","榆木","沉木","漆红"][i],
                V((p[i].x, p[i].y-1.5, 0)))
        for i in (0,-1):
            a.beam(p[i],q[i],.16,.15,"熟铜")
        for i in (1,-2):
            a.beam(p[i],q[i],.068,.078,"青铜")
        for i in range(5):
            def deck(t, j):
                return p[j].lerp(q[j], t)-UP*.023
            l=i/5
            r=(i+1)/5
            a.face([deck(l,0),deck(l,-1),deck(r,-1),deck(r,0)], "榆木" if (i+k)%3 else "梓木",UP)
    a.face(sections[0],"青铜",-Z)
    a.face(sections[-1],"青铜",Z)
    for x in (-1.6,1.6):
        for z in (-3,-.1,2.8):
            a.beam((x,1.037,z),(x,3.51,z),.147,.147,"沉木")
        a.beam((x,3.45,-3.6),(x,3.45,3.33),.18,.145,"榆木")
    for i in range(11):
        z=-3.6+i*.625
        for j in range(8):
            pts=[V((-1.92+.48*t,3.365+.813*sin(pi*t/8),zz)) for t,zz in
                 [(j,z),(j+1,z),(j+1,z+.625),(j,z+.625)]]
            a.face(pts,"青铜" if i%4 else "布",UP)
            if i%5==0:
                a.rod(pts[0],pts[1],.048,"梓木",6)
    a.beam((0,1.65,6.97),(0,4.06,6.97),.144,.15,"沉木")
    a.beam((-.72,3.94,6.97),(.72,3.94,6.97),.092,.089,"熟铜")
    for x in (-.52,.52):
        a.turn((x,3.41,6.97),[(-.4,.09),(-.22,.232),(.16,.236),(.43,.084),(.54,.026)],"橙灯",sides=10)
    for side in (-1,1):
        a.rod((0,2.33,7.51),(side*1.84,1.19,4.97),.044,"麻",6)
        a.rim((side*1.983,.66,-2.45),.322,.083,"麻",X,16,6)
        a.rim((side*1.983,.66,2.45),.322,.083,"麻",X,16,6)
    return a.done()

def knot():
    a=Piece("双扣绳结",(9,0,.5))
    for j in range(4):
        a.rim((0,j*.088,0),.26,.055,"麻",sides=16,seg=6)
    for s in (-1,1):
        prev=None
        for k in range(17):
            t=tau*k/16
            p=V((s*(.16-.13*cos(t)),.139+.13*sin(t),.265+.063*sin(2*t)))
            if prev is not None:
                a.rod(prev,p,.029,"麻",6)
            prev=p
    a.rod((0,.18,.301),(-.14,-.239,.349),.033,"麻")
    return a.done()

def pack(objs):
    # 保留三角角点法线与 UV。Blender 正三角序转 Godot 正面顺时针。
    target=OUT/"22_craft.b22"
    records={}
    content=bytearray(b"BE22")+struct.pack("<I",len(objs))
    for obj in objs:
        m=obj.data
        m.calc_loop_triangles()
        name=obj.name.encode("utf-8")
        content.extend(struct.pack("<II",len(name),len(m.loop_triangles)*3))
        content.extend(name)
        corners=m.corner_normals
        for tri in m.loop_triangles:
            pig=m.materials[tri.material_index].name[3:]
            rgb,mode=P[pig]
            rgba=bytes.fromhex(rgb)+bytes([mode])
            for lid in (tri.loops[0],tri.loops[2],tri.loops[1]):
                p=m.vertices[m.loops[lid].vertex_index].co
                n=corners[lid].vector
                uv=m.uv_layers.active.data[lid].uv
                assert .999 < n.length < 1.001
                content.extend(struct.pack("<8f",p.x,p.z,-p.y,n.x,n.z,-n.y,*uv))
                content.extend(rgba)
        pts=[(v.co.x,v.co.z,-v.co.y) for v in m.vertices]
        records[obj.name]={"三角":len(m.loop_triangles),"下界":[min(t) for t in zip(*pts)],
          "上界":[max(t) for t in zip(*pts)],"色板":[m.name for m in m.materials]}
    target.write_bytes(content)
    report={"版本":bpy.app.version_string,"单位":"米","朝上":"+Y","母件":records,
            "总字节":len(content),"sha256":hashlib.sha256(content).hexdigest()}
    (ROOT/"proof/22_母件.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print("22 母件", len(objs), "三角", sum(v["三角"] for v in records.values()), report["sha256"])

objects=[f() for f in (bell,wheel,box,lamp,bowl,vessel,cargo,boat,knot)]
pack(objects)
bpy.context.preferences.filepaths.save_version=0
scene.render.filepath="//22_仅供主控排期"
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"sources/22_手艺间.blend"),compress=True,copy=True)
