"""在角色根节点固定的场景中复算鞋底运动。只取本项目的独立模型，逐件执行。"""
import os, sys, json, math, hashlib, mmap, datetime, shutil
from pathlib import Path

for key in ("OMP_NUM_THREADS","MKL_NUM_THREADS","OPENBLAS_NUM_THREADS","NUMEXPR_NUM_THREADS"):
    os.environ[key]="1"
sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
BASE=HERE.parent
sys.path.insert(0,str(BASE/"模型核验"))
import 核对角色 as gl
import numpy as np

def digest(p):
    with p.open("rb") as f:return hashlib.file_digest(f,'sha256').hexdigest()

def path_for(key):
    index=gl.KEYS.index(key)
    row,=[r for r in json.loads((BASE/"人物验收数据.json").read_text("utf8"))["rows"] if r["key"]==key]
    p=gl.getpath(index,"开发源件") if index<8 else BASE/row["model"]
    assert index<8 or p.resolve().is_relative_to(BASE)
    assert p.name==key+".glb" and digest(p)==row["sha256"]
    return p,row["sha256"]

def unit(q):
    n=np.linalg.norm(q)
    assert n>1e-10
    return q/n

def lerp_quat(q,r,t):
    q=unit(q);r=unit(r)
    c=float(q@r)
    if c<0:c=-c;r=-r
    if c>.999999:return unit(q+(r-q)*t)
    angle=math.acos(c)
    return (math.sin((1-t)*angle)*q+math.sin(t*angle)*r)/math.sin(angle)

def to_matrix(trs):
    assert 'matrix' not in trs
    x,y,z,w=unit(np.asarray(trs.get("rotation",(0.,0.,0.,1.)),dtype=float))
    m=np.eye(4)
    m[:3,:3]=np.asarray([
        [1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],
        [2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],
        [2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])*np.asarray(trs.get("scale",(1.,1.,1.)))
    m[:3,3]=trs.get("translation",(0.,0.,0.))
    return m

def sample(v,times,values,mode,prop):
    assert mode in ("LINEAR","STEP")
    ix=int(times.searchsorted(v,side="right"))-1
    if ix<0:return values[0]
    if mode=='STEP' or ix>=len(times)-1:return values[ix]
    u=(v-times[ix])/(times[ix+1]-times[ix])
    if prop=='rotation':return lerp_quat(values[ix],values[ix+1],u)
    return values[ix]+(values[ix+1]-values[ix])*u

def anatomy(model):
    d=model.doc;skin,=d["skins"];joints=skin["joints"];nodes=d["nodes"]
    parent={child:i for i,n in enumerate(nodes) for child in n.get("children",[])}
    assert len(parent)==sum(len(n.get("children",[])) for n in nodes)
    indices={nodes[n]["name"]:j for j,n in enumerate(joints)}
    feet=[indices["foot.L"],indices["foot.R"]]
    ibm=np.array(list(model.fetch(skin['inverseBindMatrices']))).reshape((-1,4,4)).transpose(0,2,1)
    assert len(ibm)==len(joints)
    data=[];mesh,=d["meshes"]
    for prim in mesh["primitives"]:
        att=prim["attributes"];assert "targets" not in prim and "JOINTS_1" not in att
        if d['accessors'][att['POSITION']]['min'][1]>.05:continue
        for xyz,jj,ww in zip(*(model.fetch(att[k]) for k in ("POSITION","JOINTS_0","WEIGHTS_0")),strict=True):
            if xyz[1]>.05:continue
            major=jj[ww.index(max(ww))]
            if major not in feet:
                assert xyz[1]>.0025,("足底受到非足骨主导",major,xyz)
                continue
            assert .99998<sum(ww)<1.00002 and min(ww)>=0 and max(jj)<len(joints)
            data.append((xyz,jj,ww,major))
    assert data
    xyz,jidx,weights,side=map(np.asarray,zip(*data))
    points=np.column_stack((xyz,np.ones(xyz.shape[0])))
    w=weights/weights.sum(axis=1,keepdims=True)
    feet_index={nodes[joints[j]]['name']:np.flatnonzero(side==j) for j in feet}
    pads={}
    for k,ix in feet_index.items():
        floor=xyz[ix,1].min();assert abs(floor)<.003,(k,floor)
        pads[k]=ix[xyz[ix,1]<=floor+.002]
        assert len(pads[k])>=3
    active=sorted(set(jidx[w>0].tolist()))
    visit=[]
    def include(n,seen):
        if n in visit:return
        assert n not in seen
        if n in parent:include(parent[n],seen|{n})
        else:assert n in d["scenes"][d.get("scene",0)]["nodes"]
        visit.append(n)
    for j in active:include(joints[j],set())
    # 按骨骼合并预乘了权重的绑定点，避免为每一帧建立庞大的矩阵数组。
    cohorts=[]
    for j in active:
        influence=np.sum(w*(jidx==j),axis=1)
        ix=np.flatnonzero(influence>0.)
        local=(points[ix]@ibm[j].T)*influence[ix,None]
        cohorts.append((joints[j],ix,local))
    def posed(tracks,t):
        transforms={}
        for n in visit:
            state=nodes[n].copy()
            for prop,params in tracks.get(n,{}).items():
                state[prop]=sample(t,*params,prop)
            cur=to_matrix(state)
            transforms[n]=transforms[parent[n]]@cur if n in parent else cur
        out=np.zeros_like(xyz)
        for n,ix,local in cohorts:out[ix]+=local@transforms[n][:3].T
        assert np.all(np.isfinite(out))
        return out
    baseline=posed({},0)
    residual=float(np.linalg.norm(baseline-xyz,axis=1).max())
    assert residual<.0001,("逆绑定矩阵不能还原站姿",residual)
    return feet_index,pads,posed,set(visit),baseline,residual

def measure(model):
    feet,pads,pose,used,rest,residual=anatomy(model)
    results={}
    for clip in model.doc["animations"]:
        name=clip["name"];tracks={};seconds=0.;keys=set()
        for channel in clip["channels"]:
            target=channel["target"];s=clip["samplers"][channel["sampler"]]
            times=np.array(list(model.fetch(s['input'])))[:,0]
            assert np.all(np.diff(times)>0) and times[0]>=0
            seconds=max(seconds,float(times[-1]));n=target["node"]
            if n not in used:continue
            values=np.array(list(model.fetch(s["output"])))
            assert len(times)==len(values) and target['path'] in ("translation","rotation","scale")
            keys.update(times.tolist())
            slot=tracks.setdefault(n,{})
            assert target['path'] not in slot
            slot[target['path']]=(times,values,s.get("interpolation","LINEAR"))
        assert 0<seconds<=15
        first=pose(tracks,0.)
        times=sorted(keys|{i/48. for i in range(math.ceil(seconds*48))}|{seconds})
        sides={k:dict(vertices=len(foot),pad_vertices=len(pads[k]),lowest=1e6,highest=-1e6,
                      peak_xz=0.,peak_y=0.,peak_at=0.,end_gap=0.) for k,foot in feet.items()}
        for t in times:
            cur=pose(tracks,t)
            for k,foot in feet.items():
                part=sides[k];pad=pads[k]
                lower=float(cur[foot,1].min())*1000
                part["lowest"]=min(part["lowest"],lower)
                part["highest"]=max(part["highest"],lower)
                delta=(cur[pad]-first[pad])*1000
                xz=float(np.linalg.norm(delta[:,[0,2]],axis=1).max())
                if xz>part['peak_xz']:part['peak_xz']=xz;part['peak_at']=t
                part['peak_y']=max(part['peak_y'],float(np.max(np.abs(delta[:,1]))))
                if t==seconds:part['end_gap']=float(np.linalg.norm(delta,axis=1).max())
        for part in sides.values():
            part["review"]=max(part["peak_xz"],part["peak_y"],abs(part['lowest']),abs(part['highest']))>5.
            for k,v in part.items():
                if isinstance(v,float):part[k]=round(v,6)
        results[name]=dict(seconds=seconds,frames=len(times),feet=sides)
    assert len(results)==2 and "greet" in results and set(results)&{"idle","idle-loop"}
    return dict(clips=results,units="mm",fps=48,residual_mm=round(1000*residual,7),
                root="固定于原点，应用场景层级、动作与逆绑定矩阵",review=any(v["review"] for c in results.values() for v in c["feet"].values()))

def run(key):
    assert __debug__ and key in gl.KEYS and HERE.drive.upper()=="E:"
    space=shutil.disk_usage(HERE);assert space.free-max(space.total*.15,50*2**30)>64*2**20
    path,h=path_for(key);code=digest(Path(__file__))
    out=HERE/(key+".json");assert out.resolve().parent==HERE and not out.is_symlink()
    if out.exists():
        r=json.loads(out.read_text("utf8"));assert r["sha256"]==h and r["script"]==code
        return r
    with path.open('rb') as f,mmap.mmap(f.fileno(),0,access=mmap.ACCESS_READ) as raw:
        result=measure(gl.Binary(raw))
    result.update(time=datetime.datetime.now().astimezone().isoformat(timespec='seconds'),key=key,sha256=h,script=code)
    assert digest(path)==h
    with out.open('x',encoding='utf8') as f:json.dump(result,f,ensure_ascii=False,indent=2)
    return result

if __name__=='__main__':
    assert len(sys.argv)==2
    r=run(sys.argv[1])
    print(r['key'],'需复核' if r['review'] else '未超出 5 毫米',r['clips'])
