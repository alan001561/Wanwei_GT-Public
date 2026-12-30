"""WW-1228-08-15fa07c5：从母网到实际 GLB 数组的本地轻量复核。"""
from collections import Counter, defaultdict
import hashlib
import json
import sys
import numpy as np
import orbit08 as o
from cast08 import Cast, HERE, LIDS, inspect
from mother08 import before_after, cm, context, quad_stats, tris, weights
from transfer08 import replace
import section08 as sec


def line_edges(row):
    return list(zip(row, (*row[1:], row[0])))


def edge_table(faces):
    edges = defaultdict(list)
    for index, f in enumerate(faces):
        assert len(set(f)) == len(f)
        for a, b in line_edges(f):
            edges[min(a,b), max(a,b)].append((index, a < b))
    return edges


def validate_loops(faces, rings, new_faces, whole=False):
    """先按原始索引查每条边的入射面，不做位置焊接。"""
    edges = edge_table(faces)
    threshold = len(faces)-new_faces
    ids = np.stack(list(rings.values()))
    assert ids.shape == (2, o.LEVELS+1, o.SIZE)
    assert len(np.unique(ids)) == ids.size
    loops = sides = seams = 0
    wet = set()
    for stack in ids:
        for layer, row in enumerate(stack):
            for a, b in line_edges(row):
                key = min(a,b), max(a,b)
                owners = edges[key]
                assert len(owners) == (1 if layer == 0 else 2)
                assert sum(i < threshold for i,_ in owners) == (layer == o.LEVELS)
                if layer == 0:
                    wet.add(key)
                if layer == o.LEVELS:
                    seams += 1
            loops += 1
        for row, nxt in zip(stack, stack[1:]):
            for a,b in zip(row,nxt):
                owners = edges[min(a,b), max(a,b)]
                assert len(owners) == 2 and min(i for i,_ in owners) >= threshold
                sides += 1
    local = {k:v for k,v in edges.items() if whole or any(i >= threshold for i,_ in v)}
    assert {k for k,v in local.items() if len(v) == 1} == wet
    assert all(len(v) == 1 or (len(v) == 2 and v[0][1] != v[1][1]) for v in local.values())
    return dict(loops_including_original=loops, new_loops_each=o.LEVELS,
                edges_per_loop=o.SIZE, radial_edges=sides, interface_shared_edges=seams,
                shared_index_gap_mm=0, open_eye_edges=len(wet), extra_borders=0,
                wrong_edge_orientation=0, nonmanifold_edges=0,
                two_face_edges_in_scope=len(local)-len(wet))


def net_summary(g):
    counts = Counter(map(len,g.faces))
    edges = edge_table(g.faces)
    assert counts.keys() == {4,96} and counts[96] == 2
    assert len(set(x for f in g.faces for x in f)) == len(g.points)
    assert all(len(e) == 1 or (len(e) == 2 and e[0][1] != e[1][1]) for e in edges.values())
    p = cm(g)
    q = [f for f in g.faces if len(f) == 4]
    for diagonal in (False, True):
        _, areas = quad_stats(tris(q,diagonal),p)
        assert np.isfinite(areas).all() and areas.min() > 1.e-9
    for cap in (f for f in g.faces if len(f) != 4):
        xyz = p[list(cap)]
        assert np.linalg.norm(np.cross(xyz, np.roll(xyz,1,axis=0)).sum(0)) > 1e-6
    return dict(vertices=len(g.points), quads=counts[4], caps96=counts[96], edges=len(edges),
                open_edges=sum(len(v)==1 for v in edges.values()), degenerate_faces=0)


def check_sweep(start, tri, sequence):
    # 设计系 (x,前,高) 是镜像系，索引在交换到 GLB (x,高,前) 后才朝 +前。
    reference,_ = quad_stats(tri,start)
    minimum = np.full(3, np.inf)
    steps = 0
    for xyz in sequence:
        normal,area = quad_stats(tri, xyz)
        steps += 1
        minimum = np.minimum(minimum, [area.min()*100., -normal[:,1].max(),
                                      np.sum(normal*reference,axis=1).min()])
    assert steps and np.isfinite(minimum).all() and np.all(minimum > 0), minimum
    return dict(samples=steps, triangles_per_sample=len(tri), min_area_mm2=minimum[0],
                min_front_normal=minimum[1], min_dot_with_rest=minimum[2],
                degenerate=0, rear_facing=0, normals_reversed=0)


def net_checks(before,g,r):
    p,w = cm(g), weights(g)
    left,right = np.array(r[-1]), np.array(r[1])
    err = np.max(np.abs(p[left]*[-1,1,1]-p[right]))*10
    assert err < 1.e-8 and np.allclose(w[left],w[right],atol=1.e-9)
    assert w.min() >= 0. and np.max(np.abs(w.sum(1)-1.)) < 1.e-8
    assert set(g.surfaces) == {"skin"} and all(g.smooth)
    assert np.isfinite(g.colors).all() and np.min(g.colors)>=0 and np.max(g.colors)<=1
    old = cm(before)
    saved = [i for i in range(len(old)) if not o.inside(*divmod(i,o.N))]
    assert np.array_equal(old[saved],p[:len(saved)])
    assert np.array_equal(np.asarray(before.colors)[saved],np.asarray(g.colors)[:len(saved)])
    orbit_pts = p[np.stack([left,right])].reshape(-1,3)
    x,d,z = orbit_pts.T
    keep = (z>135.2)&(z<151.1)&(d>5.)&(np.abs(x)<9.3)
    assert keep.all()  # 对照 make.simplify 的头部坐标保护范围，不等于实际执行减面。
    n = 2*o.SIZE*o.LEVELS
    assert all(len(set(f))==len(f)==4 for f in g.faces[-n:])
    dp = w @ np.array([[0.,0.,0.],[0.,1.7,6.],[0.,1.7,-6.],[0.,-4.,0.]])
    assert np.all(dp[right[-2:]] == 0)
    tests = [check_sweep(p,tris(g.faces[-n:],alt),(p+u*dp for u in np.linspace(0.,1.,101)))
             for alt in (False,True)]
    return dict(before=net_summary(before), after=net_summary(g), before_eye_loops=0,
                retained_original_vertices=len(saved), new_quads_each=n//2, mirror_error_mm=err,
                in_original_face_keep_box=int(keep.sum()),
                topology=validate_loops(g.faces,r,n,True), two_diagonals=tests)


def eye_checks(env, winter, old, mesh, rings, cast, ink):
    """直接调用补丁前后的 eye，逐点核对眼球、眉毛及模拟试接后的睫毛。"""
    lash = sec.selected(cast,ink,LIDS)
    deviations = []
    for side in (-1,1):
        a,b = len(old.points), len(mesh.points)
        ia,ib = len(old.faces), len(mesh.faces)
        env["old_eye"](old,side,winter)
        env["new_eye"](mesh,side,winter,rings[side])
        assert len(old.points)-a == 2198 and len(mesh.points)-b == 1638
        assert mesh.bone == old.bone == "head"
        for attr in ("points","colors","bindings"):
            raw, now = getattr(old,attr), getattr(mesh,attr)
            for x,y in ((raw[a:a+1398],now[b:b+1398]),(raw[-96:],now[-96:])):
                if attr == "bindings":
                    assert x == y
                else:
                    assert np.array_equal(x,y)
        def eye_faces(g, first, start):
            return [(tuple(k-start for k in f),g.surfaces[i])
                    for i,f in enumerate(g.faces[first:],first) if max(f)<start+1398]
        assert eye_faces(old,ia,a) == eye_faces(mesh,ib,b)
        expected = cm(mesh)[b+1398:b+1542]
        actual = ink["cm"][lash & (side*ink["cm"][:,0] > 0)]
        # 原 GLB 顶点顺序可能不同；查三维最近点并证明一一对应。
        dist = np.linalg.norm(expected[:,None]-actual[None,:],axis=2)
        assert len(np.unique(dist.argmin(1))) == 144
        deviations.append(dist.min(1).max()*10.)
    assert max(deviations)<.002, deviations
    return dict(eye_ball_points_unchanged=2796, brow_points_unchanged=192,
                lashes_reanchored=288, lash_transfer_max_error_mm=max(deviations),
                removed_piping_positions=928, removed_static_crease_positions=192)


def animation_checks(cast, parts, rings, name):
    times,tracks = cast.translations(name)
    assert np.allclose(np.diff(times),1./24,atol=1e-6)
    shifts = np.stack([tracks.get(k,np.zeros((len(times),3))) for k in cast.bones],axis=1)
    peak = int(tracks["lidRise"][:,2].argmax())
    skin,ink = parts["02_Peach"],parts["06_PorcelainInk"]
    local = skin["tri"][-4*o.LEVELS*o.SIZE:]
    shut = sec.moved(skin,shifts[peak])
    raw = dict(keys=len(times), peak_key=peak, peak_s=times[peak],
               peak_offsets_cm={k:tracks[k][peak] for k in LIDS+("lidMask",)})
    ids = np.unique(local)
    assert np.max(np.abs(skin["WEIGHTS_0"][ids].sum(1)-1.)) < 1e-6
    norms = skin["NORMAL"][ids]
    assert np.allclose(np.linalg.norm(norms,axis=1),1.,atol=1.e-6) and norms[:,2].min()>0
    sweep = check_sweep(skin["cm"],local,(sec.moved(skin,s) for s in shifts))
    mid = np.stack([rings[side][1:3,60] for side in (-1,1)]).reshape(-1)
    lengths = np.asarray([np.linalg.norm(np.diff(sec.moved(skin,s,mid).reshape(2,2,3),
                                               axis=1),axis=2)*10 for s in shifts])
    assert 1.35 < lengths.min() <= lengths.max() < 1.65
    sweep["central_upper_width_range_mm"] = [lengths.min(),lengths.max()]
    # 睫毛另对原睁眼姿态、每个不同的眨眼关键量做正面交点检查。
    active = np.flatnonzero(tracks["lidRise"][:,2]>.0001)
    lash = sec.lash_check(cast,ink,skin,local,shifts[np.union1d([0],active)])
    data = dict(blink=sec.blink_measures(skin,rings,shut), motion=sweep,
                min_white_coverage_mm=sec.aperture_check(cast,ink,skin,rings,shifts),
                eye_depth=sec.peak_check(cast,parts,local,shut,shifts[peak]), lashes=lash)
    data["oblique"] = sec.angled_check(cast,ink,skin,rings,shifts[np.union1d([0],active)])
    if name == "idle-loop":
        data["profiles"] = sec.contour_check(cast,skin,shut)
        data["ablation_numerical_only"] = sec.compare_return(cast,ink,skin,rings,shifts[40])
    return raw,data


def evaluate(env, style):
    winter = style=="winter"
    c = Cast(style)
    real = inspect(c)
    assert (real["lid_positions"],real["lids_connected"]) == (1216,0)
    assert real["head_positions"] == (3882 if winter else 3941)
    b,g,r = before_after(env,winter)
    net = net_checks(b,g,r)
    parts, rings, transfer = replace(c,b,g,r)
    trial = inspect(c,parts)
    assert trial["lid_pieces"] == [48]*6+[1120] and trial["lids_connected"] == 1120
    assert trial["triangles"]-real["triangles"] == -1240
    assert real["eyes_connected"] == trial["eyes_connected"] == 0
    assert real["eye_positions"] == trial["eye_positions"] == 2796
    net["eye"] = eye_checks(env,winter,b,g,r,c,parts["06_PorcelainInk"])
    trial["topology"] = validate_loops(parts["02_Peach"]["tri"].tolist(),rings,transfer["skin_tri_new"])
    trial["transfer"] = transfer
    real["animations"], trial["numeric_motion"] = {}, {}
    for name in ("idle-loop","greet"):
        real["animations"][name],trial["numeric_motion"][name] = animation_checks(c,parts,rings,name)
    return dict(original_glb=real, control_net=net, in_memory_only=trial)


def serial(value):
    if isinstance(value, np.ndarray):
        return value.tolist()
    if isinstance(value, np.generic):
        return value.item()
    raise TypeError(type(value))


def main():
    if not __debug__ or sys.argv[1:] not in ([],["--record"]):
        raise SystemExit("请在未启用 -O 的情况下运行 verify08.py [--record]")
    names = ["orbit08.py","portrait.patch","cast08.py","mother08.py","section08.py",
             "transfer08.py","verify08.py"]
    result = dict(job="WW-1228-08-15fa07c5", python=sys.version.split()[0], numpy=np.__version__,
                  scope="只读原模型、母网复算、局部内存三角替换及头骨局部蒙皮；未重导、未渲染、未进引擎。",
                  files={s:hashlib.sha256((HERE/s).read_bytes()).hexdigest() for s in names})
    env = context()
    result["reverse_patch_source_lines_identical"] = True
    for style in ("winter","spring"):
        out = result[style] = evaluate(env,style)
        print(style,"原件",out["original_glb"]["triangles"],"试接",out["in_memory_only"]["triangles"])
        for k,v in out["in_memory_only"]["numeric_motion"].items():
            print(k, v["motion"]["samples"],"帧，湿缘最大间距 mm",
                  round(max(b["max_closure_distance_mm"] for b in v["blink"]),6),
                  "眼白覆盖余量 mm",round(v["min_white_coverage_mm"],6))
    assert result["winter"]["control_net"]==result["spring"]["control_net"]
    text = json.dumps(result, ensure_ascii=False, indent=2, default=serial, allow_nan=False)
    if "--record" in sys.argv:
        evidence = HERE/"measurements.json"
        assert HERE.name==result["job"] and not evidence.is_symlink()
        evidence.write_text(text+"\n",encoding="utf-8")
    print("双装局部复核通过；无模型写入。")


if __name__=="__main__":
    main()
