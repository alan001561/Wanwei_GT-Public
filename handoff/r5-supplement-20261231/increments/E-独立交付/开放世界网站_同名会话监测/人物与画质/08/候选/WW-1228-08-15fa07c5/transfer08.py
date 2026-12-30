"""把母网局部增量试接到两套实际 GLB 的三角索引，全部在内存。"""
import numpy as np
import orbit08 as o
from cast08 import Cast, LIDS, compact, inspect, without_pipes, components
from mother08 import before_after, cm, context, quad_stats, tris, weights


def attach_lashes(cast, skin, rings):
    ink = without_pipes(cast)
    _, root = components(ink["cm"],ink["tri"])
    mask = np.any(np.isin(ink["JOINTS_0"], [cast.bones.index(k) for k in LIDS])
                  & (ink["WEIGHTS_0"]>0), axis=1)
    assert mask.sum() == 288
    for side in (-1,1):
        groups = [np.flatnonzero(root == k) for k in np.unique(root[mask & (side*ink["cm"][:,0]>0)])]
        groups.sort(key=lambda ids: side*ink["cm"][ids,0].mean())
        assert len(groups) == 3
        for ids, col in zip(groups,o.LASH_ANCHORS):
            assert len(ids)==48
            old = ink["cm"][ids].reshape(8,6,3).mean(1)
            assert (side*np.diff(old[:,0]) > 0).all()
            pin = rings[side][2,col]
            offset = skin["cm"][pin]-[0.,o.ROOT_INSET,0.]-old[0]
            ink["POSITION"][ids] += (offset[[0,2,1]]/100.).astype("f4")
            for k in ("WEIGHTS_0","JOINTS_0"):
                ink[k][ids] = skin[k][pin]
    ink["cm"] = ink["POSITION"][:,(0,2,1)].astype(float)*100.
    return ink


def replace(cast, original, mesh, rings):
    skin = cast.part("02_Peach")
    ix = [(j, k) for s in (-1, 1) for j in range(o.J0, o.J1+1)
          for k in [38-s*h for h in range(o.K0, o.K1+1)]]
    local = cm(original)[[o.N*j+k for j,k in ix]]
    # 双精度复算与原 Blender float32 只差微量。先经 x、高格查找，再核三轴。
    key = lambda xyz: map(tuple, np.rint(xyz[:, [0,2]]*1000).astype(int))
    lookup = {q: i for i, q in enumerate(key(skin["cm"]))}
    ids = np.array([lookup[q] for q in key(local)])
    err = np.max(np.abs(local-skin["cm"][ids]))
    assert err < .00005 and len(set(ids)) == len(ix)
    assert np.all(skin["JOINTS_0"][ids, 0] == cast.bones.index("head"))
    assert np.all(skin["WEIGHTS_0"][ids, 0] == 1)
    removed = np.isin(skin["tri"], ids).all(axis=1)
    assert removed.sum() == 4*(o.K1-o.K0)*(o.J1-o.J0)
    result, keep = compact(skin, removed)
    old2new = {int(x): i for i, x in enumerate(keep)}
    grid = dict(zip(ix, ids))
    assert set(range(len(skin["cm"]))) - set(keep) == {
        grid[k] for k in ix if o.inside(*k)}
    n = len(keep)
    rings2, add = {}, []
    remap = np.full(len(mesh.points), -1, np.int32)
    for side in (-1, 1):
        boundary = [old2new[grid[k]] for k in o.perimeter(side)]
        remap[rings[side][-1]] = boundary
        add.extend(v for row in rings[side][:-1] for v in row)
    remap[add] = np.arange(n, n+len(add))
    for side in (-1, 1):
        rings2[side] = remap[rings[side]]
    cut = remap[tris(mesh.faces[-2*o.SIZE*o.LEVELS:])]
    assert cut.min() >= 0
    neww = np.round(weights(mesh)[add], 5)
    neww = (neww/neww.sum(1)[:,None]).astype("f4")
    newj = np.broadcast_to([cast.bones.index(k) for k in ("head",)+LIDS], neww.shape)
    newj = np.where(neww > 0, newj, 0).astype("u1")
    newp = (cm(mesh)[add, :][:, (0,2,1)]/100).astype("f4")
    # 仅为数据通路提供同一套顶点颜料；此处不模拟 Blender 的遮蔽烘入。
    color = np.round(np.asarray(mesh.colors)[add,:3]*255)/255.
    color = np.where(color <= .04045, color/12.92, ((color+.055)/1.055)**2.4).astype("f4")
    for attr, extra in (("WEIGHTS_0",neww), ("JOINTS_0",newj), ("POSITION",newp),
                        ("COLOR_0",color), ("tri",cut)):
        result[attr] = np.concatenate([result[attr], extra])
    result["cm"] = result["POSITION"][:,(0,2,1)].astype(float)*100
    tri = result["tri"]
    a, b, c = np.moveaxis(result["POSITION"][tri].astype(float), 1, 0)
    cr = np.cross(b-a,c-a)
    accum = np.zeros_like(result["cm"])
    for j in range(3):
        np.add.at(accum,tri[:,j],cr)
    normals = np.zeros_like(result["POSITION"])
    normals[:n] = result["NORMAL"]
    touched = np.unique(cut)
    m = accum[touched]
    norms = np.linalg.norm(m, axis=1)
    assert norms.min() > 1e-12
    normals[touched] = m/norms[:,None]
    result["NORMAL"] = normals
    assert np.min(normals[touched,2]) > 0
    ink = attach_lashes(cast,result,rings2)
    return {"02_Peach": result, "06_PorcelainInk": ink}, rings2, {
        "mapped":len(ids), "coordinate_error_mm":float(err*10),
        "skin_tri_removed":int(removed.sum()), "skin_tri_new":len(cut),
        "unchanged_outer_skin_vertices":int(n-2*o.SIZE)}


if __name__ == "__main__":
    env = context()
    for name in ("winter", "spring"):
        c = Cast(name)
        b, g, r = before_after(env, name=="winter")
        data, indices, info = replace(c, b, g, r)
        print(name, info)
        print(inspect(c, data))
