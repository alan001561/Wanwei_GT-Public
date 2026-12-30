"""几何剖切与眼裂检查。只算线段和三角形交点，不生成图像。"""
import numpy as np
import orbit08 as o
from cast08 import components, EYES, LIDS


def moved(part, shifts, ids=slice(None)):
    """在 head 局部系中用实际 JOINTS/WEIGHTS 计算眼周的线性蒙皮位移。"""
    return part["cm"][ids]+(shifts[part["JOINTS_0"][ids]]*part["WEIGHTS_0"][ids,:,None]).sum(1)


def selected(cast, part, names):
    return np.any((part["WEIGHTS_0"] > 0) &
                  np.isin(part["JOINTS_0"], [cast.bones.index(n) for n in names]), axis=1)


def front_at(verts, tri, probes):
    """沿指定 XZ 探针解析求最靠前的皮肤深度；眼裂中无交点时返回 -inf。"""
    x, z = np.asarray(probes).T
    xyz = verts[tri]
    mask = ((xyz[:,:,0].min(1)<=x.max()+1.e-6)&(xyz[:,:,0].max(1)>=x.min()-1.e-6)&
            (xyz[:,:,2].min(1)<=z.max()+1.e-6)&(xyz[:,:,2].max(1)>=z.min()-1.e-6))
    if not np.any(mask):
        return np.full(len(x),-np.inf)
    a, b, c = np.moveaxis(xyz[mask], 1, 0)
    b, c = b-a, c-a
    det = b[:,0]*c[:,2]-b[:,2]*c[:,0]
    valid = np.abs(det) > 1e-12
    det = np.where(valid, det, 1.)
    result = []
    for start in range(0, len(x), 64):
        dx = x[start:start+64,None]-a[:,0]
        dz = z[start:start+64,None]-a[:,2]
        u = (dx*c[:,2]-dz*c[:,0])/det
        v = (dz*b[:,0]-dx*b[:,2])/det
        keep = valid & (u >= -1e-8) & (v >= -1e-8) & (u+v <= 1.+1e-8)
        result.extend(np.where(keep, a[:,1]+u*b[:,1]+v*c[:,1], -np.inf).max(axis=1))
    return np.asarray(result)


def head_tri(cast, skin):
    _, root = components(skin["cm"], skin["tri"])
    head = selected(cast, skin, ["head"]) & ((skin["WEIGHTS_0"] > 0).sum(1) == 1)
    main = np.bincount(root[head]).argmax()
    mask = root == main
    x, d, z = skin["cm"][mask].T
    assert x.min() < -9 and x.max() > 9 and z.min() < 136 and z.max() > 156 and d.max() > 10.
    return skin["tri"][mask[skin["tri"][:,0]]]


def silhouette(verts, tri, heights, angles):
    """每个水平截面上，线性插值所有穿越边，再按观察角取正交投影的两端。"""
    a, b = np.moveaxis(verts[tri[:,[0,1,1,2,2,0]].reshape(-1,2)], 1, 0)
    radians = np.deg2rad(angles)
    basis = np.stack([np.cos(radians), -np.sin(radians)])
    sections = []
    for z in heights:
        mask = (a[:,2] < z) != (b[:,2] < z)
        begin, end = a[mask], b[mask]
        ratio = (z-begin[:,2])/(end[:,2]-begin[:,2])
        u = (begin[:,:2] + (end-begin)[:,:2]*ratio[:,None]) @ basis
        sections.append([u.min(0), u.max(0)])
    return np.array(sections)*10.


def contour_check(cast, skin, shut):
    before = cast.part("02_Peach")
    old, new = head_tri(cast,before), head_tri(cast,skin)
    angles = [0,45,90]
    levels = np.linspace(143.6,148.84,107)
    base = silhouette(before["cm"],old,levels,angles)
    probes = [(5.12,144.20),(4.13,147.60),(4.13,147.75),(4.40,148.35)]
    depth = front_at(before["cm"],old,probes)*10.
    def compare(v):
        change = np.max(np.abs(silhouette(v,new,levels,angles)-base),axis=(0,1))
        assert change[0] < .001 and change[2] < .001 and change[1] < 3.
        delta = front_at(v,new,probes)*10.-depth
        assert np.isfinite(delta).all() and delta[0] > 0. and delta[-1] > 0.
        return dict(max_outline_delta_mm=change, profile_offset_mm=delta)
    return dict(angles_deg=angles, sections=len(levels), z_cm=[levels[0],levels[-1]],
                cheek_plate_fold_brow_xz_cm=probes, original_front_mm=depth,
                open=compare(skin["cm"]), shut=compare(shut))


def fold_angle(p):
    """上睑折沟中央的真实周向边，比较内外两个四边面的面积加权法线。"""
    quads = p[[3,4],59:61]
    quads = np.concatenate((quads,p[[4,5],60:58:-1]),axis=1)
    centered = quads-quads.mean(1,keepdims=True)
    n = np.cross(centered,np.roll(centered,1,axis=1)).sum(1)
    n /= np.linalg.norm(n,axis=1,keepdims=True)
    return np.rad2deg(np.arccos(np.clip(n[0]@n[1],-1.,1.)))


def blink_measures(skin, rings, shut):
    results = []
    for side in (-1,1):
        a,b = skin["cm"][rings[side]], shut[rings[side]]
        dif = (b-a)*10.
        gap = (b[0,79:40:-1]-b[0,1:40])*10.
        turn = [np.linalg.norm(q[0,60]-q[1,60])*10. for q in (a,b)]
        width = [np.linalg.norm(q[1,60]-q[2,60])*10. for q in (a,b)]
        angle = [fold_angle(q) for q in (a,b)]
        assert gap[:,2].min()>0 and np.linalg.norm(gap,axis=1).max()<.005
        assert min(turn)>1. and min(width)>1. and angle[0]-angle[1]>20.
        assert np.all(np.diff(dif[:8,60,2])>0) and np.all(np.diff(dif[:8,20,2])<0)
        assert np.all(dif[7:]==0)
        results.append(dict(max_closure_distance_mm=np.linalg.norm(gap,axis=1).max(),
                    min_signed_opening_mm=gap[:,2].min(), upper_rim_to_lash_base_mm=width,
                    inner_return_length_mm=turn,
                    fold_angle_deg=angle, upper_vertical_mm=dif[:,60,2],
                    lower_vertical_mm=dif[:,20,2]))
    return results


def aperture_check(cast, ink, skin, rings, shifts):
    """在眼白自身网格列与湿缘所有拐点查正面覆盖，计入眼白平移误差。"""
    white = selected(cast, ink, ["lidMask"]) & ~selected(cast,ink,["iris.L","iris.R"])
    least = np.inf
    for side in (-1,1):
        mask = white & (side*ink["cm"][:,0]>0)
        x,_,z = ink["cm"][mask].T
        xx,idx = np.unique(side*x,return_inverse=True)
        assert len(xx)==33 and len(z)==462
        lo,hi = np.full_like(xx,np.inf),np.full_like(xx,-np.inf)
        np.minimum.at(lo,idx,z)
        np.maximum.at(hi,idx,z)
        slope = max(np.max(np.abs(np.diff(y)/np.diff(xx))) for y in (lo,hi))
        for shift in shifts:
            edge = moved(skin,shift,rings[side][0])
            dx,_,dz = abs(shift[cast.bones.index("lidMask")])
            for row in (edge[:41],edge[np.r_[0,79:39:-1]]):
                xx2,zz2 = side*row[:,0],row[:,2]
                assert np.all(np.diff(xx2)>0.) and xx[0]+dx < xx2[0] < xx2[-1] < xx[-1]-dx
                points = np.union1d(xx2,xx[(xx>=xx2[0])&(xx<=xx2[-1])])
                z2 = np.interp(points,xx2,zz2)
                margin = min((z2-np.interp(points,xx,lo)).min(),(np.interp(points,xx,hi)-z2).min())
                least = min(least, margin-dz-slope*dx)
    assert least > 0., least
    return least*10.


def peak_check(cast, parts, local, shut, shift):
    """全闭时按所有独立眼球层的实际顶点探测，不把点样本称作逐像素遮挡。"""
    points = []
    for name in ("06_PorcelainInk","07_Spark","08_IrisLight"):
        part = parts[name] if name in parts else cast.part(name)
        eye = selected(cast,part,EYES)
        if name in parts:
            old = cast.part(name)
            original = selected(cast,old,EYES)
            for attr in ("POSITION","COLOR_0","WEIGHTS_0","NORMAL","JOINTS_0"):
                assert np.array_equal(old[attr][original],part[attr][eye])
        points.append(moved(part,shift,eye))
    pts = np.concatenate(points)
    assert len(pts)==2796
    gap = front_at(shut,local,pts[:,[0,2]])-pts[:,1]
    assert np.isfinite(gap).all() and gap.min()>0., gap.min()
    return dict(probed_eye_vertices=len(pts), min_skin_lead_at_samples_mm=gap.min()*10.)


def lash_check(cast, ink, skin, local, shifts):
    mask = selected(cast,ink,LIDS)
    assert mask.sum()==288
    worst = np.inf
    for s in shifts:
        pts = moved(ink,s,mask)
        delta = (pts[:,1]-front_at(moved(skin,s),local,pts[:,[0,2]]))*10.
        assert np.isfinite(delta).all()
        delta = delta.reshape(6,8,6)
        assert (delta[:,0].min(1)<0).all() and (delta[:,0].max(1)>0).all()
        worst = min(worst,delta[:,2:].min())
    assert worst>0., worst
    return dict(anchored_roots=6, checked_samples=len(shifts), min_distal_lead_mm=worst)


def oblique(positions, local, rim, white, triangles, angle):
    """取上下缘间 39 条弦，每条五个点；检查斜穿眼裂的直线是否漏到后脑。"""
    a = np.deg2rad(angle)
    c,s = np.cos(a),np.sin(a)
    mat = np.array([[c,s,0.],[-s,c,0.],[0.,0.,1.]])
    surface = positions @ mat
    pts = surface[rim]
    probes = np.vstack([pts[1:40]*t+pts[79:40:-1]*(1-t) for t in (.05,.25,.5,.75,.95)])
    uv = probes[:,[0,2]]
    hit = np.isfinite(front_at(white@mat,triangles,uv))
    if not hit.all():
        hit[~hit] = np.isfinite(front_at(surface,local,uv[~hit]))
    return np.flatnonzero(~hit)


def angled_check(cast, ink, skin, rings, shifts):
    mask = selected(cast,ink,["lidMask"]) & ~selected(cast,ink,["iris.L","iris.R"])
    triangles = ink["tri"][mask[ink["tri"]].all(1)]
    local = head_tri(cast,skin)
    face = skin["cm"][local]
    local = local[(face[:,:,1].min(1)>0)&(face[:,:,2].min(1)>143)&(face[:,:,2].max(1)<149)]
    # 90° 的两侧共用同一组直线，此检查只看有无前侧交点，不判断可见材质。
    angles = (-65,-55,-45,45,55,65,90)
    misses = 0
    for shift in shifts:
        positions = moved(skin,shift)
        white = moved(ink,shift)
        for side in (-1,1):
            for angle in angles:
                misses += len(oblique(positions,local,rings[side][0],white,triangles,angle))
    assert not misses, misses
    return dict(angles_deg=angles, samples=len(shifts), probes=195*2*len(angles)*len(shifts),
                no_front_hit=misses)


def compare_return(cast, ink, skin, rings, shift):
    """消融对比：只在试接数组临时抵消内翻深度。并非原 GLB 的漏空数。"""
    mask = selected(cast,ink,["lidMask"]) & ~selected(cast,ink,["iris.L","iris.R"])
    tri = ink["tri"][mask[ink["tri"]].all(1)]
    rim = rings[1][0]
    local = head_tri(cast,skin)
    local = local[(skin["cm"][local,1].min(1)>0)]
    xyz = moved(skin,shift)
    white = moved(ink,shift)
    after = oblique(xyz,local,rim,white,tri,45)
    factor = shift[cast.bones.index("lidRise"),2]/6.
    for row in (rings[1][0],rings[-1][0]):
        for idx in row:
            x = abs(skin["cm"][idx,0])
            op,cl = o.wet_return(x,(x-o.CENTER)/(o.HALF-.038))
            xyz[idx,1] += op+(cl-op)*factor
    before = oblique(xyz,local,rim,white,tri,45)
    assert len(before)>0 and len(after)==0
    return dict(idle_frame=40, side=1, degrees=45, probes=195,
                without_return_misses=len(before), with_return_misses=len(after))
