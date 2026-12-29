"""从交件字节反解物性、几何及波形，检查索引、接环、峰值、去重和色彩约定。"""
from quay36_geometry import *
import numpy as np
from collections import Counter
from hashlib import sha256

def table(name):return json.loads((DATA/("36_"+name+".json")).read_text(encoding="utf-8"))
def bank(name):return (DATA/("36_"+name+".w36")).read_bytes()
def sha(raw):return sha256(raw).hexdigest()
errors=[]
def check(ok,what):
    if not ok:errors.append(what)

def fields():
    text=bank("pbr")
    check(len(text)==2048*1024*4,"物性场长度")
    atlas=np.frombuffer(text,np.uint8).reshape((1024,2048,4))
    ledger=table("materials")
    items={}
    for q in ledger:
        k=q["index"];name=q["key"]
        x=(k%8)*256;y=(k//8)*256
        m=atlas[y:y+256,x:x+256,:]
        check(name==MATS[k][0] and q["lo"]==MATS[k][1] and q["hi"]==MATS[k][2],name+" 色阶")
        limits=[[int(m[:,:,i].min()),int(m[:,:,i].max())] for i in range(4)]
        check(q["ranges"]==limits and min(v[1]-v[0] for v in limits)>1,name+" 通道范围")
        n=m.astype(np.float32)
        edge=np.concatenate([abs(n[0]-n[-1]),abs(n[:,0]-n[:,-1])],axis=0).mean(0)
        interior=(np.abs(n[:-1]-n[1:]).mean((0,1))+np.abs(n[:,1:]-n[:,:-1]).mean((0,1)))*.5
        rel=(edge/np.maximum(interior,.1))
        check(rel.max()<2.5,name+" 物性场边界突变")
        items[name]={"sha256":sha(m.tobytes()),"range":limits,
                     "edge_to_inner_delta":[round(float(a),4) for a in rel]}
    check(len(items)==len(set(v["sha256"] for v in items.values()))==32,"物性场内容去重")
    return items

def sounds():
    text=bank("sound")
    ledger=table("sound")
    items={};pointer=0
    counts=Counter()
    for name,q in ledger.items():
        end=pointer+q["bytes"]
        check(q["offset"]==pointer and end<=len(text) and q["bytes"]%2==0,name+" PCM 地址")
        raw=text[pointer:end]
        values=np.frombuffer(raw,"<i2").astype(np.int32)
        audio=values/32767.
        pointer=end
        peak=float(abs(audio).max())
        rms=float(np.sqrt((audio*audio).mean()))
        jump=int(values[0]-values[-1])
        p99=float(np.percentile(abs(np.diff(values)),99))
        check(abs(peak-q["peak"])<.000011 and abs(rms-q["rms"])<.000017,name+" 电平")
        check(jump==q["join_delta"] and abs(p99-q["p99_delta"])<.001,name+" 音频索引")
        check(0.<rms<peak<.75 and abs(audio.mean())<.0001,name+" 削波或直流")
        check(abs(jump)<=1.33*p99+5,name+" 接环")
        check(q["rate"]==24000 and abs(len(values)/q["rate"]-q["seconds"])<.00001,name+" 采样率或时长")
        counts[q["route"]]+=1
        items[name]={"sha256":sha(raw),"peak":round(peak,6),"rms":round(rms,6),"loop":q["loop"],
                     "join_delta":jump,"p99_delta":round(p99,3),"route":q["route"],"samples":len(values)}
    check(len(text)==pointer and len(items)==len(set(v["sha256"] for v in items.values()))==21,"音频去重与容器尾部")
    check(set(counts)=={"air","touch","tune"},"三路混音")
    print("声源分路",dict(counts),"循环",sum(i["loop"] for i in items.values()))
    return items

def meshes():
    archive={}
    model_sha={}
    active=set()
    for what in ("kit","land"):
        index=table(what)
        data=bank(what)
        check(data[:8]==b"SQ36M01\n",what+" 版本头")
        pointer=8
        for key,(start,size,n,indices,box) in index.items():
            check(start==pointer,what+" 索引不连续 "+key)
            pointer+=size
            buf=zlib.decompress(data[start:pointer])
            check(len(buf)==n*48+indices*4,what+" 解包长度 "+key)
            colors=np.frombuffer(buf,"<f4",count=n*4,offset=n*32).reshape(-1,4)
            if not key.startswith(("river_","flow_","pool_")):
                active.update(np.unique(np.rint(colors[:,0]*255)).astype(int).tolist())
            if what=="kit" and not key.endswith("~"):
                # 仅位置与拓扑，相同网格换材质也只计一个。
                model_sha[key]=sha(buf[:12*n]+buf[48*n:])
        check(len(data)==pointer,what+" 尾部")
        archive[what]={"bytes":len(data),"entries":len(index),"sha256":sha(data)}
    check(len(set(model_sha.values()))==len(model_sha)==len(table("catalog")),"母件几何去重")
    check(active==set(range(32)),"未在石木材质实物层指派的物性 "+str(set(range(32))-active))
    print("实体顶点材质索引",sorted(active))
    return archive,model_sha

if __name__=="__main__":
    data,models=meshes()
    pbr=fields()
    sound=sounds()
    print("几何去重",len(set(models.values())),"物性去重",len(pbr),"音频去重",len(sound))
    print("通道异常",len(errors),errors[:12])
    json_write(ROOT/"proof/36_channels.json",{"meshes":data,"model_geometry_sha256":models,"fields":pbr,"waves":sound,"issues":errors},2)
    if errors:raise SystemExit(1)
