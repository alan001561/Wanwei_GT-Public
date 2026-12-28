"""仅供收件端反例使用的解析函数场。没有人物、游戏工程或可发布的快照。

根据 GT-1.1 规格独立生成可重复的数值输入；不读取、替换、缓存任何组的地形。
所有缓坡均在边内两米以外，边、内侧一米与外圈有解析解。
"""
import hashlib
import json
from pathlib import Path

import numpy as np
from audit_tool import SPEC, expected_edge_id, expected_owner
from waterways import GATE_RING, MAIN_LEGS, ROUTE_PATH, TRIPS, planned_sources


def write(path: Path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return hashlib.sha256(data).hexdigest()


def encoded(obj):
    return json.dumps(obj, separators=(",", ":")).encode()


def stations(a, b, legs):
    # 测试折线独立于正式航线；输出不含首点、含末点。
    return [[round(p+(q-p)*i/legs) for p,q in zip(a,b)] for i in range(1, legs+1)]


def chart_routes():
    gates = SPEC["gates"]
    dock = SPEC["control_points"]["Dock"]
    west = SPEC["west_harbor_route_xz_m"]
    junction = west[10]
    routes = []
    for code, legs in MAIN_LEGS.items():
        if code == "W0_arrival":
            chain = west + [dock]
        elif code == "outer_ring":
            ring = [gates[g] for g in GATE_RING] + [gates[GATE_RING[0]]]
            chain = [ring[0]]
            for i, (a,b) in enumerate(zip(ring,ring[1:])):
                chain += stations(a,b,6 if i == 0 else 5)
        else:
            chain = [junction] + stations(junction, gates[code[:2]], legs)
        count = {"W0_arrival":3,"outer_ring":4}.get(code,2)
        routes.append(dict(id=code, points=chain, mid_stops=chain[1:1+count],
                           width_m=48 if code=="W0_arrival" else 128,
                           min_depth_m=3 if code=="W0_arrival" else 12, turn_radius_m=256))
    excursions = []
    for i, (name, (trunk,leave,landing,width,count,gate)) in enumerate(TRIPS.items()):
        if gate:
            branch = [gates[gate]] + stations(gates[gate], landing, count-1)
        elif name == "arch":
            branch = stations(leave, [10240,512], count-1) + [landing]
        else:
            branch = stations(leave, landing, count)
        item = dict(id=name, port=i%9, leave=leave, trunk=trunk, width_m=width, approach=branch)
        if name=="ring":
            item["loop"]="outer_ring"
        excursions.append(item)
    return dict(contract="GT-1.1", owner="13_sailing", water_level=0, island_origin=[0,0,0],
                block_size_m=256, routes=routes, excursions=excursions,
                harbor=dict(dock=dock, channel="W0_arrival", mooring=[-120,64], deep_junction=junction),
                gates=[dict(id=k, position=p, width_m=128, bed_y=-12) for k,p in gates.items()])


def gate_intervals():
    # 从各个口向两端逐米分配，而非调用被测的逐边裁切函数。
    intervals = {}
    for name,(x,z) in SPEC["gates"].items():
        vertical = name in ("W0","WC","NN","NE","CE","SE","SW")
        along, fixed = (z,x) if vertical else (x,z)
        for metre in range(along-64, along+64):
            row = metre//256 + 64
            col = fixed//256 + 64
            edge_id = f"V{col:03}_{row:03}" if vertical else f"H{row:03}_{col:03}"
            intervals.setdefault((edge_id,name), []).append(metre % 256)
    return {edge:[dict(id="gt_gate_"+name, y_mm=0, offset_mm=(min(m)+max(m)+1)*500,
                       width_mm=len(m)*1000)] for (edge,name),m in intervals.items()}


def make_chart(root):
    """约 95 MB，调用方负责置于本组临时目录并在最后清理。"""
    routes = chart_routes()
    write(root / ROUTE_PATH, encoded(routes))
    gates = gate_intervals()
    u = np.arange(257)
    profile = np.sin(np.pi*np.clip((u-1)/254,0,1))**2
    slope = np.outer(profile,profile)
    grid = np.full((513,513), 12000, dtype="<i4")
    # 远离所有测区，在纯解析海域放置一段连续的深水槽。
    grid[340:381,40:81] += np.rint(24000*np.outer(np.hanning(41),np.hanning(41))).astype("<i4")
    sea = dict(model="tidal_banks_v1",side=513,step_m=64,path="sea_lattice.i32",
               sha256=write(root / "sea_lattice.i32", grid.tobytes()))
    samples, records = {}, []
    material = hashlib.sha256(np.ones(257, dtype="<u4").tobytes()).hexdigest()
    normal = hashlib.sha256(np.tile(np.array([0,32767,0],dtype="<i2"),257).tobytes()).hexdigest()
    for i, kind in enumerate(planned_sources()):
        x,z = i%128,i//128
        key = f"x{x:03}_z{z:03}"
        owner = expected_owner(x,z)
        entry = dict(id=key, ix=x, iz=z, owner=owner, source=kind, terrain="ocean")
        records.append(entry)
        if kind == "open":
            continue
        folder = root / "tiles" / key
        field = -12000 - np.rint((1024+i)*slope).astype("<i4")
        if kind == "site":
            halo = np.pad(field, 1, mode="constant", constant_values=-12000)
            samples[f"{owner}_{key}.bin"] = hashlib.sha256(halo.tobytes()).hexdigest()
        edges = {}
        for side in "NESW":
            edge_id = expected_edge_id(x,z,side)
            edges[side] = dict(edge_id=edge_id, order="x" if side in "NS" else "z",
                               material_sha256=material, normal_sha256=normal,
                               roads=[], waterways=gates.get(edge_id,[]))
        doc = dict(version=1, tile_id=key, has_ground=True, edges=edges,
                   origin_xz_m=[(x-64)*256,(z-64)*256])
        entry.update(terrain="ground", path="tiles/"+key,
                     height_sha256=write(folder/"height_mm.i32",field.tobytes()),
                     edges_sha256=write(folder/"edges.json",encoded(doc)))
    index = dict(scope="full",version=1,tiles=records,sea=sea,tile_size_m=256,height_sampling_m=1,
                 survey={"samples":samples}, test_only="GT15_ANALYTIC_FIXTURE")
    write(root/"tiles_index.json",encoded(index))
