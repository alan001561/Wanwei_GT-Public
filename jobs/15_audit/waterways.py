"""Full-width navigation check, independently of the chart generator.

Check a conservative superset of the vertices used in interpolation. The
control net for an open block is entirely submerged; convex interpolation
cannot produce a shoal shallower than its shallowest control point.
"""
import argparse
import hashlib
import json
import math
import struct
import zlib
from pathlib import Path

import numpy as np

from audit_tool import expected_owner
from delivery_io import read_json
from terrain_seams import gate_segments

SPEC = json.loads(Path(__file__).with_name("world_spec.json").read_bytes())
ROUTE_PATH = "districts/glass_tide/modules/13_sailing/route_manifest.json"
COAST_PATH = "voyage/coast/shoals.bin"
MANDATORY = {"W0_arrival","WC_main","CE_main","CS_main","CN_main","outer_ring"}
GATE_RING = ("NW","NN","NE","EN","ES","SE","SW","WS")
CODES = {"open":"O", "site":"S", "apron":"A", "channel":"C", "gate":"G"}
# Independent GT-1.1 survey windows (ix, iz, side). Never infer the measured
# footprint from the delivery's own mask, sample names or aggregate counts.
SITES = ((60,60,8), (23,63,2), (26,23,2), (63,25,2), (104,22,2),
         (103,65,2), (100,103,2), (61,102,2), (23,104,2))
# The order is also the saved course id. Trunk, departure, landing, width,
# leg count, intermediate gate (if any). A shortened trip is not a landing.
TRIPS = {
    "west":    ("W0_arrival",[-14848,-1024],[-16365,-1024],24,1,None),
    "celadon": ("W0_arrival",[-10496,-1024],[-10240,-153],20,3,None),
    "terrace": ("W0_arrival",[-8576,-384],[-9472,-9878],24,7,"NW"),
    "glacier": ("CN_main",[1152,-4096],[6,-9666],12,9,None),
    "kiln":    ("CN_main",[1152,-4096],[10496,-10124],24,8,"NE"),
    "arch":    ("CE_main",[4096,896],[10240,439],20,7,None),
    "abyss":   ("CE_main",[4096,896],[9482,9976],24,8,"ES"),
    "lagoon":  ("CS_main",[-768,4096],[-533,9948],20,4,None),
    "salt":    ("CS_main",[-768,4096],[-9984,10496],24,7,"SW"),
    "ring":    ("W0_arrival",[-8576,-384],[-10048,-4096],128,3,None),
}
MAIN_LEGS = {"W0_arrival":16,"WC_main":3,"CN_main":7,"CE_main":9,"CS_main":7,"outer_ring":41}


def planned_sources():
    """Reconstruct the row-major mask without loading the producer or its plan."""
    chart = np.full((128,128), "open", dtype=object)

    def stamp(x, z, margin, source):
        left, top = (math.floor((v-margin)/256)+64 for v in (x,z))
        right, bottom = (math.floor((v+margin)/256)+65 for v in (x,z))
        chart[max(0,top):bottom, max(0,left):right] = source

    # Western channel: 32 m stations, including both endpoints, 48 m buffer.
    west = SPEC["west_harbor_route_xz_m"] + [SPEC["control_points"]["Dock"]]
    for (x,z),(a,b) in zip(west,west[1:]):
        length = math.hypot(a-x,b-z)
        for distance in range(0,math.ceil(length),32):
            t = distance/length
            stamp(x+(a-x)*t,z+(b-z)*t,48,"channel")
        stamp(a,b,48,"channel")
    for x,z in SPEC["gates"].values():
        stamp(x,z,65,"gate")
    for x,z,n in SITES:
        chart[z-1:z+n+1,x-1:x+n+1] = "apron"
        chart[z:z+n,x:x+n] = "site"
    return chart.ravel().tolist()


def check_coverage(ready, stats):
    declared = ready.get("coverage")
    demand(isinstance(declared,dict) and declared.keys()==stats.keys(), "ready.coverage 字段不完整或多余")
    for key,actual in stats.items():
        demand(type(declared[key]) is type(actual) and declared[key]==actual,
               f"ready.coverage.{key} 与重算结果不符，实为 {actual}")


def demand(ok,message):
    if not ok:
        raise ValueError(message)


def verified(file, expected, side):
    raw = file.read_bytes()
    demand(len(raw)==4*side**2 and hashlib.sha256(raw).hexdigest()==expected,
           "高程文件长度或摘要不符 "+file.name)
    return np.frombuffer(raw,dtype="<i4").reshape(side,side)


class Waterways:
    def __init__(self,root,ready=None):
        self.root = root
        doc = read_json(root/"tiles_index.json")
        demand(isinstance(doc,dict) and doc.get("scope")=="full" and doc.get("tile_size_m")==256
               and type(doc.get("height_sampling_m")) is int and doc["height_sampling_m"]==1,
               "全图必须为 256 米块、一米采样")
        demand(isinstance(doc.get("tiles"),list) and len(doc["tiles"])==128**2, "海图必须有 16384 个地址")
        planned = planned_sources()
        self.mask = "".join(CODES[kind] for kind in planned)
        if ready is not None:
            mask = ready.get("hydrography")
            demand(isinstance(mask,str) and len(mask)==128**2 and set(mask)<=set(CODES.values()),
                   "ready.hydrography 必须为 16384 位 OSACG 行序字符串")
        sea = doc["sea"]
        demand((sea["model"],sea["side"],sea["step_m"],sea["path"])==
               ("tidal_banks_v1",513,64,"sea_lattice.i32"),"未知外海")
        grid = self.grid = verified(root/"sea_lattice.i32",sea["sha256"],513)
        demand(grid.min()>=12000 and grid.max()<=96000 and np.ptp(grid)>10000,
               "外海基准网超界或退化")
        for i in [0,192,320,512]:
            demand(np.all(grid[:,i]==12000) and np.all(grid[i,:]==12000),"区界海床偏离 12 米")
        self.fields = {}
        self.aprons = {}
        self.index_digest = hashlib.sha256((root/"tiles_index.json").read_bytes()).hexdigest()
        self.kind = {}
        self.shallow = {}
        self.samples = {}
        required_files = {"sea_lattice.i32":sea["sha256"]}
        for i,t in enumerate(doc["tiles"]):
            ix,iz = key = i%128,i//128
            name = f"x{ix:03d}_z{iz:03d}"
            demand(isinstance(t,dict) and type(t.get("ix")) is int and type(t.get("iz")) is int
                   and (t["ix"],t["iz"])==key and name==t.get("id") and t.get("owner")==expected_owner(ix,iz),
                   f"地址顺序、坐标或归属不符 [{i}] {name}")
            demand(t.get("source")==planned[i],f"来源冒充 {name}，应为 {planned[i]}")
            if ready is not None:
                demand(mask[i]==self.mask[i], f"ready.hydrography[{i}] 与来源不符 {name}")
            self.kind[key]=t["source"]
            if t["source"]=="site":
                self.samples[t["owner"]+"_"+name+".bin"] = key
            if t["terrain"]=="ground":
                demand(t["source"] in ("site","apron","channel","gate") and t["path"]=="tiles/"+name,
                       "缺少采样来源 "+name)
                heights = verified(root/"tiles"/name/"height_mm.i32",t["height_sha256"],257)
                required_files[t["path"]+"/height_mm.i32"] = t["height_sha256"]
                required_files[t["path"]+"/edges.json"] = t["edges_sha256"]
                self.fields[key]=heights
                demand(heights.min()>=-1000000 and heights.max()<=1000000,"高程越界 "+name)
                self.shallow[key]=-int(heights.max())
                if t["source"]=="apron":
                    self.aprons[key]=(int(t["owner"]), t["height_sha256"],self.shallow[key]<=4000)
            else:
                demand(t["terrain"]=="ocean" and t["source"]=="open"
                       and not {"path","height_sha256","edges_sha256"}.intersection(t),"未定义海域 "+name)
                self.shallow[key]=int(grid[iz*4:iz*4+5,ix*4:ix*4+5].min())
        if ready is not None and "files" in ready:
            # The engine looks up exact, case-sensitive res:// keys, including on Windows.
            listed = {f["path"]:f["sha256"] for f in ready["files"]
                      if f["path"].startswith("tiles/") or f["path"]=="sea_lattice.i32"}
            demand(listed==required_files, "ready.files 的测深路径或摘要与海图不符")
        self.receipt = doc["survey"]["samples"]
        self.stats = {"ground":len(self.fields),"analytic":len(self.kind)-len(self.fields)}

    def check_coast(self,blob):
        demand(len(blob)>=8 and blob[:4]==b"COA5","海岸缓存头不符")
        length=struct.unpack_from("<I",blob,4)[0]
        demand(0<length<=1024**2 and length+8<=len(blob),"海岸目录越界")
        doc=json.loads(blob[8:8+length])
        demand(isinstance(doc,dict) and doc.get("index")==self.index_digest,"海岸与海图版本不同")
        cells=doc.get("cells")
        demand(isinstance(cells,list) and len(cells)==len(self.aprons),"海岸块数不符")
        offset=draws=0
        for key,c in zip(sorted(self.aprons),cells):
            owner,digest,visible=self.aprons[key]
            demand(isinstance(c,dict) and all(type(c.get(k)) is int for k in ("x","z","region"))
                   and (c["x"],c["z"])==key and c["region"]==owner and c.get("source")==digest,
                   f"海岸坐标、归属或采样已变 {key}")
            demand(("offset" in c)==visible, f"岸坡可见性不同 {key}")
            if not visible:
                continue
            demand(owner in (2,6,7,8) and all(type(c.get(k)) is int for k in ("offset","size","raw"))
                   and c["offset"]==offset and 0<c["size"]<=len(blob)-8-length-offset
                   and 16<c["raw"]<=8388608, f"岸坡包越界 {key}")
            start=8+length+offset
            packet=blob[start:start+c["size"]]
            demand(hashlib.sha256(packet).hexdigest()==c.get("digest"),f"岸坡包已损坏 {key}")
            try:
                unpack=zlib.decompressobj()
                raw=unpack.decompress(packet,c["raw"]+1)
            except zlib.error as exc:
                raise ValueError(f"岸坡压缩流损坏 {key}") from exc
            demand(len(raw)==c["raw"] and unpack.eof and not unpack.unused_data,f"岸坡字节数错误 {key}")
            n,indices,seams,rows=struct.unpack_from("<4I",raw)
            demand(0<n<=257**2 and indices>0 and not (indices%3 or seams%3 or rows%3)
                   and 16+n*24+indices*4+seams*12+4*257*12+rows*4==len(raw),f"岸坡结构错误 {key}")
            ids=np.frombuffer(raw,"<u4",count=indices,offset=16+24*n)
            lines=np.frombuffer(raw,"<u4",count=rows,offset=len(raw)-4*rows).reshape(-1,3)
            demand(ids.max()<n and len(lines)>0 and lines.max()<256
                   and np.all(lines[:,1]<=lines[:,2]) and np.all(lines[1:,0]>lines[:-1,0]),
                   f"岸坡网格下标越界 {key}")
            offset+=c["size"]
            draws+=1
        demand(8+length+offset==len(blob),"岸坡包有未登记数据")
        return {"aprons":len(cells),"draws":draws}

    def check_samples(self):
        demand(isinstance(self.receipt,dict) and self.samples.keys()==self.receipt.keys(),
               "实测来源凭据与地块不符")
        # The 259x259 sampler receipt includes a one-metre halo. Reassemble it
        # from the neighbouring tiles' inner rows/columns, including corners.
        strips = (slice(-2,-1),slice(None),slice(1,2))
        for name,(x,z) in self.samples.items():
            field = np.block([[self.fields[x+i,z+j][rows,cols] for i,cols in enumerate(strips,-1)]
                              for j,rows in enumerate(strips,-1)])
            demand(hashlib.sha256(field.tobytes()).hexdigest()==self.receipt[name], "实测来源摘要不符 "+name)

    def segment(self,a,b,width,depth,measured=False):
        demand(all(isinstance(p,list) and len(p)==2 and all(type(v) in (int,float) and
                   -16384<=v<16384 for v in p) for p in (a,b)), "非法航点或航段越界")
        x,z = a
        dx,dz = b[0]-x,b[1]-z
        length = math.hypot(dx,dz)
        demand(length>0, "航段长度为零")
        ux,uz = dx/length,dz/length
        # A lattice vertex can be as far as sqrt(2)m from a covered point.
        radius = width*.5+math.sqrt(2)
        pad = math.sqrt(2)
        low = math.inf
        worst = first = None
        ground_points = open_blocks = 0
        for iz in range(max(0,64+math.floor((min(z,b[1])-radius)/256)),
                        min(128,65+math.floor((max(z,b[1])+radius)/256))):
            for ix in range(max(0,64+math.floor((min(x,b[0])-radius)/256)),
                            min(128,65+math.floor((max(x,b[0])+radius)/256))):
                x0,z0 = (ix-64)*256,(iz-64)*256
                cx,cz = x0+128-x,z0+128-z
                spread = 128*(abs(ux)+abs(uz))
                along = cx*ux+cz*uz
                if abs(cx*uz-cz*ux)>radius+spread or along< -spread-pad or along>length+spread+pad:
                    continue
                key = ix,iz
                if key not in self.fields and not measured:
                    open_blocks += 1
                    if self.shallow[key]<low:
                        low,worst = self.shallow[key],[x0,z0]
                    continue
                px = np.arange(x0,x0+257)[None,:]-x
                pz = np.arange(z0,z0+257)[:,None]-z
                along = px*ux+pz*uz
                mask = (np.abs(px*uz-pz*ux)<=radius)&(along>=-pad)&(along<=length+pad)
                if not mask.any():
                    continue
                demand(key in self.fields,f"必测航道在 {key} 缺少实测")
                ground_points += int(mask.sum())
                values = -self.fields[key]
                m = int(np.min(values,where=mask,initial=1000001))
                if m<low:
                    j,i = np.argwhere(mask & (values==m))[0]
                    low,worst = m,[int(x0+i),int(z0+j)]
                if m<depth*1000:
                    j,i = np.unravel_index(np.argmin(np.where(mask&(values<depth*1000),along,np.inf)),mask.shape)
                    d = float(along[j,i])
                    if first is None or d<first["distance"]:
                        first = dict(distance=round(d,2),point=[int(x0+i),int(z0+j)],depth_mm=int(values[j,i]))
        demand(math.isfinite(low),"航段未覆盖")
        return dict(a=a,b=b,min_depth_bound_mm=low,bound_location=worst,first_failure=first,
                    ground_vertices=ground_points,analytic_blocks=open_blocks)

    def interfaces(self):
        # Pure-sea neighbours share the very same five controls. For hybrid
        # boundaries independently reconstruct all 257 metres on that line.
        counts = dict(ground_edges=0,sea_edges=0,mixed_edges=0,outer_edges=0,cross_terrain=0)
        u = np.arange(257)
        j = np.minimum(u//64,3)
        f = np.clip((u-j*64-1)/62,0,1)
        f = f**2*(3-2*f)
        for (x,z),kind in self.kind.items():
            for dx,dz in ((1,0),(0,1)):
                a,b = (x,z),(x+dx,z+dz)
                if b not in self.kind:
                    continue
                if a not in self.fields and b not in self.fields:
                    counts["sea_edges"]+=1
                elif a in self.fields and b in self.fields:
                    counts["ground_edges"]+=1
                    if (dx and x+1 in (48,80)) or (dz and z+1 in (48,80)):
                        counts["cross_terrain"]+=1
                else:
                    counts["mixed_edges"]+=1
                    field = self.fields[a if a in self.fields else b]
                    k = -1 if a in self.fields else 0
                    if dx:
                        profile = self.grid[z*4:z*4+5,4*(x+1)]
                        rim = field[:,k]
                    else:
                        profile = self.grid[4*(z+1),x*4:x*4+5]
                        rim = field[k,:]
                    expected = -np.rint(profile[j]*(1-f)+profile[j+1]*f)
                    demand(np.array_equal(expected,rim),f"实测与开放海域衔接错误 {a}/{b}")
            for edge,outside in enumerate([x==0,z==0,x==127,z==127]):
                if outside:
                    counts["outer_edges"]+=1
                    if (x,z) in self.fields:
                        h = self.fields[x,z]
                        demand(np.all((h[:,0],h[0,:],h[:,-1],h[-1,:])[edge]==-12000),"外缘海床错误")
        demand(sum(counts[k] for k in ("ground_edges","sea_edges","mixed_edges"))==2*127*128
               and counts["outer_edges"]==512 and counts["cross_terrain"]>=12,
               "未验证全部接口或跨区采样不足")
        self.stats.update(counts)

    def gates(self,routes):
        gates = {g["id"]:g for g in routes["gates"]}
        demand(len(gates)==len(routes["gates"]) and gates.keys()==SPEC["gates"].keys(),"缺失或重复通水口")
        # Include W0: on the world boundary there is no opposite tile for
        # the normal neighbour seam comparison to catch missing half-gates.
        for (ix,iz),kind in self.kind.items():
            if kind!="gate":
                continue
            name = f"x{ix:03d}_z{iz:03d}"
            edges = read_json(self.root/"tiles"/name/"edges.json")["edges"]
            for side,line in (("W",ix),("E",ix+1),("N",iz),("S",iz+1)):
                required = gate_segments(ix,iz,side,SPEC["gates"]) if line in (0,48,80,128) else []
                demand(edges[side]["waterways"]==required,f"通水口边记录错误 {name}:{side} 应为 {required}")
        for code,(x,z) in SPEC["gates"].items():
            gate = gates[code]
            demand(gate["position"]==[x,z] and gate["width_m"]==128 and gate["bed_y"]==-12,
                   f"通水口规格错误 {code}")
            vertical = code in ("W0","WC","NN","NE","CE","SE","SW")
            for offset in range(-64,65):
                for inset in ([0,1] if code=="W0" else [-1,0,1]):
                    px,pz = (x+inset,z+offset) if vertical else (x+offset,z+inset)
                    key = px//256+64,pz//256+64
                    demand(self.kind.get(key)=="gate" and self.fields[key][pz%256,px%256]==-12000,
                           f"通水口 {code} 未测或净深不符 {(px,pz)}")
        self.stats["gates"] = sorted(gates)

    def routes(self,manifest):
        demand(manifest["contract"]==SPEC["contract"] and manifest["owner"]=="13_sailing"
               and manifest["water_level"]==0 and manifest["island_origin"]==[0,0,0]
               and manifest["block_size_m"]==256, "航图坐标系或归属不符")
        self.interfaces()
        self.gates(manifest)
        routes = {r["id"]:r for r in manifest["routes"]}
        demand(len(routes)==len(manifest["routes"]) and routes.keys()==MANDATORY,"航线缺失、重复或多余")
        harbor = manifest["harbor"]
        junction = harbor["deep_junction"]
        dock = SPEC["control_points"]["Dock"]
        west = SPEC["west_harbor_route_xz_m"]
        demand(harbor["dock"]==dock and routes["W0_arrival"]["points"]==west+[dock]
               and junction==west[10] and harbor["channel"]=="W0_arrival"
               and harbor["mooring"]==[-120,64],"西进港或深水接驳断开")
        report = {}
        for code,r in routes.items():
            points = r["points"]
            stops = r["mid_stops"]
            demand(len(points)==MAIN_LEGS[code]+1 and len(stops)=={"W0_arrival":3,"outer_ring":4}.get(code,2)
                   and [p for p in points[1:-1] if p in stops]==stops,"无效航段或停靠点 "+code)
            if code=="W0_arrival":
                specs = (48,3,96)
            elif code=="outer_ring":
                specs = (128,12,256)
                ring = [SPEC["gates"][g] for g in GATE_RING]
                demand(points[0]==points[-1]==ring[0] and [p for p in points[:-1] if p in ring]==ring,
                       "外环未闭合或漏经过通水口")
            elif code.endswith("_main"):
                specs = (128,12,160)
                demand(points[0]==junction and points[-1]==SPEC["gates"][code[:2]],"主线断开 "+code)
            else:
                raise ValueError("未定义验收标准 "+code)
            width,depth,radius = r["width_m"],r["min_depth_m"],r["turn_radius_m"]
            demand(all(type(v) in (int,float) and math.isfinite(v) and v>=limit
                       for v,limit in zip((width,depth,radius),specs)),"降低航道要求 "+code)
            legs = [self.segment(a,b,width,depth,code=="W0_arrival") for a,b in zip(points,points[1:])]
            bad = [s for s in legs if s["first_failure"] or s["min_depth_bound_mm"]<depth*1000]
            demand(not bad,f"航道净深不足 {code} {bad[:1]}")
            report[code] = dict(width=width,depth=depth,segments=legs)
        self.stats["segments"] = sum(len(r["segments"]) for r in report.values())
        excursions = manifest["excursions"]
        demand([v["id"] for v in excursions]==list(TRIPS),"环岛行程缺失或顺序错误")
        spurs = {}
        for i,trip in enumerate(excursions):
            name = trip["id"]
            points = [trip["leave"],*trip["approach"]]
            trunk,leave,landing,width,count,gate = TRIPS[name]
            demand(trip["trunk"]==trunk and points[0]==leave and leave in routes[trunk]["points"]
                   and len(points)==count+1 and points[-1]==landing and (not gate or SPEC["gates"][gate] in points)
                   and ("loop" in trip)==(name=="ring"),name+" 支线断开或未抵达终点")
            demand(type(trip["port"]) is int and trip["port"]==i%9
                   and math.isfinite(trip["width_m"]) and trip["width_m"]>=width,
                   name+" 港口或宽度不符")
            if i==9:
                demand(trip["loop"]=="outer_ring" and routes[trip["loop"]]["points"][0]==points[-1],
                       "环航接驳断开")
            depth = 12 if i==9 else 3
            legs = [self.segment(a,b,trip["width_m"],depth) for a,b in zip(points,points[1:])]
            bad = [s for s in legs if s["first_failure"] or s["min_depth_bound_mm"]<depth*1000]
            demand(not bad,f"{name} 近岸净深不足 {bad[:1]}")
            spurs[name]=legs
        self.stats["approaches"] = sum(len(legs) for legs in spurs.values())
        return {"stats":self.stats,"routes":report,"excursions":spurs}


def check(root,manifest=None,*,ready=None,coast=None):
    """The assembly producer checks a bare survey; recovery passes its verified ready in memory."""
    path = manifest if manifest else root/ROUTE_PATH
    if ready is None and (root/"ready.json").is_file():
        ready = read_json(root/"ready.json")
        demand(isinstance(ready,dict),"ready.json 必须为对象")
    if (root/"voyage").is_dir():
        demand(ready is not None and isinstance(ready.get("files"),list),"航行项目缺少 ready.json 或 files")
    chart = Waterways(root,ready)
    result = chart.routes(read_json(path))
    chart.check_samples()
    if (root/"voyage").is_dir():
        demand(any(f["path"]==COAST_PATH for f in ready["files"]),"清单缺少海岸缓存")
        coast=root/COAST_PATH
    if coast is not None:
        result["coast"]=chart.check_coast(coast.read_bytes())
    if ready is not None:
        check_coverage(ready,result["stats"])
    result["hydrography"] = {"addresses":len(chart.mask),
                            "counts":{code:chart.mask.count(code) for code in CODES.values()},
                            "ready_checked":ready is not None}
    return result


if __name__=="__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("folder",type=Path)
    parser.add_argument("--manifest",type=Path)
    parser.add_argument("--out",type=Path)
    args = parser.parse_args()
    result = check(args.folder,args.manifest)
    if args.out:
        with args.out.open("x",encoding="utf-8") as f:
            json.dump(result,f,ensure_ascii=False,indent=2)
    print("WATERWAYS PASS",result["stats"])
