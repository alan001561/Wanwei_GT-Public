"""Deterministic deep banks, island aprons and survey footprints in island metres."""
import math
import numpy as np

from survey_input import SPEC, sites

MODEL = "tidal_banks_v1"
STEP = 64
EXTENT = 16384
N = EXTENT*2//STEP+1


def banks():
    """A compact control lattice, NOT a substitute for authored shallow samples.

    The old tidal channels run NE/SW. Break the two long submerged ridges
    into headlands with meanders and an intersecting shelf-wave field.
    """
    z,x = np.mgrid[-EXTENT:EXTENT+1:STEP,-EXTENT:EXTENT+1:STEP]
    u = x*.74+z*.67 + 294*np.sin(z/769)+103*np.cos(x/485)
    v = z*.74-x*.67 + 245*np.sin(x/984)-116*np.cos(z/494)
    banks = np.sin(u/749)*np.cos(v/1829) + .48*np.sin(u/202+v/512)
    ridges = np.abs(np.sin(u/267+np.sin(v/544)))*np.cos(v/787)
    depth = 48.0 + 14.5*banks - 8.2*ridges + 2.8*np.sin(x/97-z/142)
    # GT requires a symmetric, level 12m sill along the regional interfaces.
    d = np.minimum.reduce((np.abs(np.abs(x)-4096),np.abs(np.abs(z)-4096),
                           EXTENT-np.abs(x),EXTENT-np.abs(z)))
    t = np.clip(d / 256,0,1)
    return np.rint(12000+(depth*1000-12000)*t*t*(3-2*t)).astype("<i4")


def sample_axis(a):
    q = np.clip(a+EXTENT,0,2*EXTENT)
    i = np.minimum(q//STEP,N-2)
    # Hold the first and last metre. Opposing inner strips must also match.
    f = np.clip((q-i*STEP-1)/(STEP-2),0,1)
    return i, f*f*(3-2*f)


def bed(grid, x, z):
    i,u = sample_axis(x)
    j,v = sample_axis(z)
    top = grid[j,i]*(1-u)+grid[j,i+1]*u
    bottom = grid[j+1,i]*(1-u)+grid[j+1,i+1]*u
    return -np.rint(top*(1-v)+bottom*v).astype("<i4")


def cells_in_box(x0,z0,x1,z1):
    for z in range(max(0,math.floor(z0/256)+64),min(128,math.floor(z1/256)+65)):
        for x in range(max(0,math.floor(x0/256)+64),min(128,math.floor(x1/256)+65)):
            yield x,z


def footprint(plan):
    if plan["open_water_model"]!=MODEL or not 64<=plan["coast_transition_m"]<=240:
        raise ValueError("未定义的开放海域模型或收坡距离")
    coverage = {}
    # Survey the full western approach plus a safe turning allowance at junctions.
    points = SPEC["west_harbor_route_xz_m"]+[SPEC["control_points"]["Dock"]]
    for (x,z),(a,b) in zip(points,points[1:]):
        for i in range(math.ceil(math.hypot(a-x,b-z)/32)+1):
            t = min(1,i*32/math.hypot(a-x,b-z))
            cx,cz = x+t*(a-x),z+t*(b-z)
            for key in cells_in_box(cx-48,cz-48,cx+48,cz+48):
                coverage[key] = "channel"
    for gx,gz in SPEC["gates"].values():
        for key in cells_in_box(gx-65,gz-65,gx+65,gz+65):
            coverage[key] = "gate"
    for site in plan["sites"]:
        x,z,w,h = site["rect"]
        for iz in range(z-1,z+h+1):
            for ix in range(x-1,x+w+1):
                if not (0<=ix<128 and 0<=iz<128):
                    raise ValueError("无空间生成岛岸过渡")
                coverage[ix,iz] = "apron"
    coverage.update(dict.fromkeys(sites(plan),"site"))
    return coverage


def terrain(plan, source, grid):
    kinds = footprint(plan)
    expected = set(sites(plan))
    if expected != source.keys():
        raise ValueError("采样块与规划不符")
    charts = {key:a.copy() for key,a in source.items()}
    skirts = {}
    for s in plan["sites"]:
        ix,iz,w,h = s["rect"]
        # Include the measured one-metre border. The first offshore sample
        # is also used to compute the last land vertex's normal.
        land = np.empty((256*h+3,256*w+3), dtype="<i4")
        for j in range(h):
            for i in range(w):
                land[j*256:j*256+259,i*256:i*256+259]=source[ix+i,iz+j]
        for j in range(-1,h+1):
            for i in range(-1,w+1):
                key = ix+i,iz+j
                if key not in source:
                    if key in skirts:
                        raise ValueError("海岸过渡重叠")
                    skirts[key] = (land, (ix-64)*256-1, (iz-64)*256-1)
    for key,kind in kinds.items():
        if kind == "site":
            continue
        ix,iz = key
        x = (ix-64)*256+np.arange(-1,258)[None,:]
        z = (iz-64)*256+np.arange(-1,258)[:,None]
        field = bed(grid,x,z)
        if kind == "apron":
            land,x0,z0 = skirts[key]
            u = np.clip(x-x0,0,land.shape[1]-1)
            v = np.clip(z-z0,0,land.shape[0]-1)
            distance = np.hypot(x-x0-u,z-z0-v)
            # Recessed coves and wave-cut spurs decay exactly to the offshore
            # model. The profile is sampled from the measured rim, not a wall.
            shelf = 0.84+.08*np.sin(x/42+z/69)+.05*np.cos(z/18-x/34)
            t = np.clip(distance / (shelf*plan["coast_transition_m"]),0,1)
            s = t*t*(3-2*t)
            ripples = 1100*np.sin(.129*x+.087*z)*np.cos(.04*z-.055*x)*4*s*(1-s)
            field = np.rint(land[v,u]*(1-s)+field*s+ripples).astype("<i4")
        if field.min()==field.max():
            raise ValueError(f"外海高程退化 {key}")
        charts[key] = field
    for (ix,iz),a in charts.items():
        for key,head,tail in [((ix+1,iz),a[1:-1,-3:],(slice(1,-1),slice(3))),
                              ((ix,iz+1),a[-3:,1:-1],(slice(3),slice(1,-1)))]:
            if key in charts and not np.array_equal(head,charts[key][tail]):
                raise ValueError(f"海床过渡接缝不符 {(ix,iz)} → {key}")
    return charts,kinds
