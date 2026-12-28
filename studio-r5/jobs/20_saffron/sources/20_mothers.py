"""金蕊岩城 / Blender 4.5 LTS。只做母件与三角化数据，无灯光烘焙或渲染。"""
from pathlib import Path
import json
import math
import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parent / "mothers"
OUT.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.unit_settings.system = "METRIC"
sc.unit_settings.scale_length = 1.0
bpy.context.preferences.filepaths.save_version = 0
tau, pi, sin, cos = math.tau, math.pi, math.sin, math.cos
palette = {
    "leaf": "61783f", "fern": "91aa62", "root": "295e55",
    "crocus": "bd84ce", "lilac": "f7b6da", "ivory": "fff0d4",
    "stigma": "ff4219", "seed": "ffbe27", "gold": "ffcc62", "brass": "dca151",
    "copper": "bb6240", "flame": "ffbf59", "jade": "268984", "iron": "61424a"
}
materials = {}
for key, col in palette.items():
    m = bpy.data.materials.new("20_saffron_" + key)
    m.diffuse_color = tuple((int(col[i:i+2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1.0,)
    m.metallic = .82 if key in ("gold", "brass", "iron", "copper") else .0
    m.roughness = .31 if m.metallic else .63
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = m.diffuse_color
    bs.inputs["Metallic"].default_value = m.metallic
    bs.inputs["Roughness"].default_value = m.roughness
    if key == "flame":
        bs.inputs["Emission Color"].default_value = m.diffuse_color
        bs.inputs["Emission Strength"].default_value = .68
    materials[key] = m

data, verts, faces, uvs, ids = {}, [], [], [], []


def polar(a, r, h, tangent=0.):
    return (r*cos(a)-tangent*sin(a), r*sin(a)+tangent*cos(a), h)


def grid(u_count, v_count, pos, label):
    base = len(verts)
    for j in range(v_count+1):
        for i in range(u_count+1):
            u, v = i/u_count, j/v_count
            verts.append(pos(u, v))
            uvs.append((u, v))
            if i and j:
                k = base + j*(u_count+1)+i
                faces.append((k-u_count-2, k-u_count-1, k, k-1))
                ids.append(label(i, j) if callable(label) else label)


def sweep(curve, radius, mat, n=6, steps=6):
    def pos(u, v):
        c = Vector(curve(v))
        tangent = (Vector(curve(min(1, v+.001))) - Vector(curve(max(0, v-.001)))).normalized()
        b = tangent.cross(Vector((1, 0, 0)) if abs(tangent.x)<.9 else Vector((0, 1, 0))).normalized()
        return tuple(c+radius(v)*(cos(tau*u)*b + sin(tau*u)*tangent.cross(b)))
    grid(n, steps, pos, mat)


def finish(name, x):
    me = bpy.data.meshes.new("20_saffron_" + name)
    me.from_pydata(verts, [], faces)
    assert not me.validate(verbose=True)
    slots = sorted(set(ids))
    for k in slots:
        me.materials.append(materials[k])
    uv = me.uv_layers.new(name="20_saffron_UV")
    for poly, key in zip(me.polygons, ids):
        poly.material_index = slots.index(key)
        poly.use_smooth = True
        for l in poly.loop_indices:
            uv.data[l].uv = uvs[me.loops[l].vertex_index]
    me.update()
    ob = bpy.data.objects.new(me.name, me)
    sc.collection.objects.link(ob)
    ob.location.x = x
    me.calc_loop_triangles()
    # Blender 的 +Z 转为 Godot 的 +Y。仅对图集导出副本三角化。
    pts = [[round(co, 7) for co in (v.co.x, v.co.z, -v.co.y)] for v in me.vertices]
    triangles = [[*list(t.vertices), slots[t.material_index]] for t in me.loop_triangles if t.area>1e-11]
    data[name] = {"v":pts, "f":triangles}
    print("20_saffron", name, len(pts), len(triangles), "Y", min(v[1] for v in pts), max(v[1] for v in pts))
    verts.clear()
    faces.clear()
    ids.clear()
    uvs.clear()


# 山地番红花。两轮各三瓣，内轮较立，外轮卷边，三根柱头分叉。
sweep(lambda t: (.008*sin(t*pi)**2, 0., .17*t), lambda t: .004+.006*t*t, "leaf", 6, 4)
for k in range(6):
    a = tau*k/6+.115
    reach = .092 if k%2 else .058
    height = .082 if k%2 else .124
    def petal(u, t):
        s = 2*u-1
        w = (.002+.041*sin(pi*t)**.63)*(1+.12*t)
        r = .004 + reach*t**1.42 - .011*sin(pi*t)*s*s
        return polar(a, r, .155+height*t+.018*sin(pi*t)-.014*s*s*t+.004*cos(6*u*pi)*t, s*w)
    grid(6, 7, petal, lambda i,j: "ivory" if j==1 else "lilac" if i in (3,4) or j>=7 else "crocus")
for k in range(3):
    a=tau*k/3+.4
    sweep(lambda t: polar(a, .004+.048*t*t, .174+.122*t-.02*t**4),
          lambda t:.0017+.0028*t**5, "stigma", 5, 5)
    sweep(lambda t: polar(a+.63, .003+.023*t, .171+.081*t),
          lambda t:.002+.003*t*t, "seed", 5, 3)
for k in range(5):
    a = tau*k/5+.25
    grid(2, 5, lambda u,t: polar(a, .003+(.075+.016*(k%3))*t**1.7+.003*abs(u-.5),
        (.214+.021*(k%2))*sin(1.94*t), (.5-u)*(.002+.019*(1-t*t))), "fern" if k%2 else "leaf")
finish("crocus", -.32)

# 拢焰灯。轮廓从接地铜脚到收束挂环，八根金丝扣住两层光罩。
profile=[(.002,0,"iron"),(.105,0,"brass"),(.11,.024,"gold"),(.084,.042,"copper"),
         (.06,.072,"brass"),(.132,.103,"gold"),(.146,.13,"flame"),(.169,.235,"flame"),
         (.141,.326,"flame"),(.116,.362,"jade"),(.162,.384,"brass"),(.165,.406,"gold"),
         (.084,.448,"copper"),(.078,.477,"gold"),(.023,.524,"brass"),(.002,.534,"gold")]
for (r,h,m),(rr,hh,_) in zip(profile,profile[1:]):
    grid(16,1,lambda u,t: polar(tau*u, r+(rr-r)*t,h+(hh-h)*t),m)
for k in range(8):
    a = k*tau/8
    sweep(lambda t: polar(a, .132+.039*sin(pi*t), .105+.262*t), lambda t: .006, "brass", 4, 6)
    sweep(lambda t: polar(a+.17*sin(t*tau), .149+.022*sin(t*pi), .128+.203*t), lambda t: .003, "copper", 4, 7)
sweep(lambda t: (.047*cos(tau*t), 0., .553+.047*sin(tau*t)), lambda t:.007, "iron", 5, 12)
finish("lantern", .32)
assert all(abs(min(p[1] for p in a["v"])) < .00001 for a in data.values())
(OUT / "20_botany.json").write_text(json.dumps(data,ensure_ascii=False,separators=(",",":")),encoding="utf-8")
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "20_saffron.blend"), compress=True, relative_remap=False)
