"""WW-1228-08-15fa07c5 · 糖葫芦双装共用。设计单位 cm，坐标 x / 前深 / 高。

只替换头部原经纬网中的两个小矩形。内缘是独立眼球前的真实开口；
上下各 40 段，共用两个眼角，外一环直接引用原索引。无 Blender 导入。
"""
from math import cos, sin, pi, sqrt, exp, tau

CENTER, HALF = 4.13, 2.59
N = 96
K0, K1, J0, J1 = 3, 25, 32, 50
HALF_ARC = K1-K0 + J1-J0
SIZE = HALF_ARC*2
LEVELS = 8
LASH_ANCHORS = (49, 45, 42)
ROOT_INSET = .05


def window(side, k, j):
    """从鼻梁向颞侧数列；正侧在原 96 列网格的第 38 列之前。"""
    return j, 38-side*k


def perimeter(side):
    # 从内眦经下睑、外眦回到上睑；两侧的三维绕序相反。
    keys = ([(K0, j) for j in range(40, J0, -1)] +
            [(k, J0) for k in range(K0, K1)] +
            [(K1, j) for j in range(J0, J1)] +
            [(k, J1) for k in range(K1, K0, -1)] +
            [(K0, j) for j in range(J1, 40, -1)])
    return [window(side, k, j) for k, j in keys]


def inside(j, col):
    return J0 < j < J1 and K0 < abs(col-38) < K1


def removed_cell(j, col):
    return J0 <= j < J1 and K0 < abs(col+.5-38) < K1


def lid_weights(dy, dz):
    """把目标位移分解到原三根平移骨，不让眼眶沾上 lidMask 或 iris。"""
    z = dz/6.
    span = max(abs(z), dy/1.7)
    sink = (1.7*span-dy)/4.
    w = {"head": 1.-span-sink, "lidRise": (span+z)*.5,
         "lidFall": (span-z)*.5, "lidDepth": sink}
    if min(w.values()) < -1e-7:
        raise ValueError(("眼睑行程越界", dy, dz))
    return {bone: value for bone, value in w.items() if value > 1.e-8}


def lids(a):
    f = max(0., 1.-a*a)
    h = 145.81+.285*a
    return h-1.015*f**.73, h+1.39*f**.68


def closure(a):
    # 睑板中段沿原闭合弧运动，两端逐渐回到眼角韧带的固定高度。
    # 否则半闭时内眦会越过实际眼白的下沿，露出面皮后的空隙。
    return 145.81+.285*a+(-.25+.025*a+.056*a*a)*(1.-a*a)


def wet_return(x,a):
    """内翻深度（睁、闭），沿外眦逐渐变薄；单位 cm。"""
    lateral = x-(CENTER-HALF+.038)
    canal = exp(-(lateral/.88)**2)
    return .35+.03*canal-.20*max(0.,a-.25), .064+.065*canal+.31*exp(-(lateral/.085)**2)


def ring_point(i, level, shore, depth):
    """单眼正半轴。各层依次为湿缘、睑沿、睫根、睑板、折沟、眶骨和两层过渡。"""
    t = min(i, SIZE-i)/HALF_ARC
    # 在两端留出微小横向采样距离，避免闭眼后眼角端面被挤成针尖。
    a = -.85*cos(pi*t)+.15*(2*t-1.)
    f = sqrt(max(0., 1.-a*a))
    up = i > HALF_ARC
    sign = 1 if up else -1
    z0 = lids(a)[int(up)]
    arch = closure(a)
    bulge = max(0., 1.-a*a-((z0-146.01)/1.91)**2)
    # 眼白外缘缩进接缝；内翻处到睫根既有厚度也有前后深差。
    mx = CENTER+(HALF-.038)*a
    mz = z0-sign*.044*f
    sx, _, sz = shore
    tx = (.0, .026, .091, .205, .332, .515, .715, .895)[level]
    tz = (.0, .032, .104, .218, .354, .528, .72, .895)[level]
    x = mx+(sx-mx)*tx
    z = mz+(sz-mz)*tz
    # 鼻端与颞端点只有一份，折沟在两眼角之前自然消失。
    strength = f**.78
    base = (.034, .162, .198, .116, .015, .015, .01, .003)[level]
    upper = (.012, .026, .055, .037, -.066, .046, .080, .018)[level]
    lower = (-.016, -.023, -.041, -.023, -.043, .039, .051, .012)[level]
    lift = base + strength*(upper if up else lower)
    lift += .398*bulge*(1., 1., .94, .61, .18, .04, 0., 0.)[level]
    # 上眶弓由眉心向眉尾退；下眶托接原 5.12 cm 颊峰，不改变头宽和鼻高。
    lobe = exp(-((x-(4.4 if up else 5.12))/(3.23 if up else 3.09))**2)
    lift += lobe*strength*(0., 0., 0., 0., .003, .019, .031, .006)[level]
    d = depth(x, z)+lift
    # 上下湿缘不焊死。五位权重和单精度坐标下留微米级余量，防止两缘交叉。
    pull = (1., .982, .907, .67, .312, .152, .059, .0)[level]
    if level == 2 and up:
        # 睫根与睑沿一起下移，避免睑板前缘在合拢时被拉宽。
        pull += .06*sqrt(strength)
    # 随眼角的切线带动相邻睑板，不能把不同横坐标的条带都压在同一高度。
    slope = (.31+.612*a-.075*a*a-.224*a**3)/(HALF-.038)
    end_z = z+(arch-mz+(x-mx)*slope)*pull
    if level == 0 and i not in (0, HALF_ARC):
        end_z += sign*.000125
    if level in (1, 2) and i in (0, HALF_ARC):
        # 沿闭合弧的第一段外推眼角，两个可能的剖分方向均不产生反向尖片。
        neighbor = a*(.85*cos(pi/HALF_ARC)+.15*(1.-2./HALF_ARC))
        reach = (sx-mx)*.026
        end_z = arch+reach*(arch-closure(neighbor))/((a-neighbor)*(HALF-.038))
    end_lift = (.041, .11, .143, .103, .061, .048, .035, .003)[level]
    end_lift += sign*strength*(.0, .022, .028, .013, .007, .003, .0, .0)[level]
    end_d = depth(x, end_z)+lift+(end_lift-lift)*pull
    if level == 0:
        # 湿缘向眼窝内翻，睁眼时藏在眼白后；合拢时回到睑沿，保留内眦泪沟。
        start, finish = wet_return(x,a)
        d -= start
        end_d -= finish
    return (x, d, z), lid_weights(end_d-d, end_z-z)


def pigment(tone, mix, p, i, level):
    s = min(i, SIZE-i)/HALF_ARC
    strength = sin(pi*s)**.55
    c = tone(0, 0, p)
    if level == 0:
        return mix(c, "8f4749", .78)
    if level == 1:
        return mix(c, "391725" if i > HALF_ARC else "995048", .91)
    if level == 2:
        return mix(c, "391725" if i > HALF_ARC else "b46255", (.98 if i > HALF_ARC else .33)*strength)
    if level == 4:
        return mix(c, "b6605b", (.36 if i > HALF_ARC else .13)*strength)
    return c


def lash(g, rings, j, vec):
    """保持原六束笔型，根部埋入 0.5 mm 并复用对应睫根的骨权重。"""
    root = rings[2][LASH_ANCHORS[j]]
    x, y, z = g.points[root]
    return vec((100*x, -100*y-ROOT_INSET, 100*z)), g.bindings[root]


def stitch(side, border, positions, depth, add, face):
    """外圈只借原点，绝不焊接近邻。返回所有环的实际索引供检查。"""
    if len(set(border)) != SIZE:
        raise ValueError("眼眶切口不是一条简单环")
    rings = []
    for level in range(LEVELS):
        row = []
        for i, v in enumerate(border):
            raw = positions[v]
            p, w = ring_point(i, level, (abs(raw[0]), raw[1], raw[2]), depth)
            row.append(add((side*p[0], p[1], p[2]), w, i, level))
        rings.append(row)
    rings.append(border)
    for inner, outer in zip(rings, rings[1:]):
        for i in range(SIZE):
            j = (i+1) % SIZE
            q = (inner[i], inner[j], outer[j], outer[i])
            face(q if side > 0 else q[::-1])
    return rings


def head(g, lines, warp, vec, tone, depth, mix):
    """等价复用 Loom.lathe 的采样和两端封口，只在眼孔换流向。"""
    if len(lines) != 69 or abs(lines[40][0]-145.4) > .001:
        raise ValueError("非 1227 版面部横截面，拒绝应用")
    grid, positions = {}, {}
    for j, (height, rx, rd, center) in enumerate(lines):
        t = j/(len(lines)-1)
        for col in range(N):
            if inside(j, col):
                continue
            u = col/N
            a = tau*u
            p = warp(vec((rx*cos(a), center+rd*sin(a), height)), t, a)
            v = g.vertex(p, tone(t, u, p), "head")
            grid[j, col] = v
            if J0 <= j <= J1:
                positions[v] = tuple(p)
    for j in range(len(lines)-1):
        for col in range(N):
            if not removed_cell(j, col):
                n = (col+1) % N
                g.face((grid[j, col], grid[j, n], grid[j+1, n], grid[j+1, col]), "skin")
    g.face([grid[0, i] for i in reversed(range(N))], "skin")
    g.face([grid[len(lines)-1, i] for i in range(N)], "skin")

    def add(p, weights, i, level):
        return g.vertex(vec(p), pigment(tone, mix, p, i, level), weights)

    return {s: stitch(s, [grid[k] for k in perimeter(s)], positions, depth, add,
                      lambda q: g.face(q, "skin")) for s in (-1, 1)}
