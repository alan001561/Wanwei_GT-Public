"""从运行时容器量桌脚、灯挂、舟底与蒸屉装配。全部使用米，脚本不渲染。"""
from quay36_geometry import *
from functools import lru_cache
import importlib
import numpy as np

g=importlib.import_module("36_inspect")
placed=[row for group in g.props for row in group[3]]
floor_map=g.Floor()
report={}
faults=[]

def hook(row,tag):
    local=g.models[row[0]]["hooks"][KEY+tag]
    return g.transform(row,np.array([local]))[0]

@lru_cache(120)
def triangles(key):
    p,_,_,_,ind=g.unpack("land",g.art[key])
    t=p[ind]
    return t,t.min(axis=1),t.max(axis=1)

def nearby(q,kinds,margin):
    """用实际三角形包围盒剔除远端，保留落点附近的浮点细节。"""
    q=np.asarray(q)
    for name,desc in g.art.items():
        if not name.startswith(kinds):continue
        low,high=desc[4]
        if np.any(q+margin<low) or np.any(q-margin>high):continue
        t,lo,hi=triangles(name)
        keep=((q+margin>=lo)&(q-margin<=hi)).all(axis=1)
        if np.any(keep):yield name,t[keep].astype(float)

def water(x,y,z):
    out=[]
    for key,t in nearby((x,y,z),"river_",np.array([.0001,2.,.0001])):
        for a,b,c in t:
            u=b-a;v=c-a
            den=u[0]*v[2]-v[0]*u[2]
            if abs(den)<1e-9:continue
            s=((x-a[0])*v[2]-(z-a[2])*v[0])/den
            d=((z-a[2])*u[0]-(x-a[0])*u[2])/den
            if min(1-s-d,s,d)<-.00002:continue
            h=a[1]+s*u[1]+d*v[1]
            out.append((abs(y-h),float(h),key))
    if not out:return None
    return min(out)[1:]

def nearest(q,groups,max_gap=.6):
    # 点到最近三角形的距离，同时覆盖正投影在三角内部与边外的情形。
    distance=float("inf")
    owner=""
    for name,tri in nearby(q,groups,np.full(3,max_gap)):
        a=tri[:,0]-q;b=tri[:,1]-q;c=tri[:,2]-q
        n=np.cross(b-a,c-a)
        n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1.e-14)
        def dotrow(a,b):return (a*b).sum(1)
        interior=np.ones(len(n),bool)
        tmin=np.full(len(n),np.inf)
        for u,v in [(a,b),(b,c),(c,a)]:
            interior&=(dotrow(np.cross(v-u,-u),n)>=-1e-11)
            delta=v-u
            s=(-dotrow(u,delta)/np.maximum(dotrow(delta,delta),1e-14)).clip(0,1)
            tmin=np.minimum(tmin,np.linalg.norm(u+delta*s[:,None],axis=1))
        tmin[interior]=np.abs(dotrow(n,a)[interior])
        d=float(tmin.min())
        if d<distance:owner=name;distance=d
    if not owner:return None,""
    return distance,owner

def put(key,row,reason=""):
    if reason:
        row["异常"]=reason
        faults.append([key,reason,row])
    report.setdefault(key,[]).append(row)

def boats():
    for row in placed:
        if row[0]!="skiff":continue
        q=hook(row,"吃水")
        site={"龙骨":row[1:4]}
        delta=[]
        for side in [0.,-.48,.48]:
            for reach in [0.,-2.56,2.56]:
                p=g.transform(row,np.array([[side,.414,reach]]))[0]
                surface=water(*p)
                if not surface:continue
                delta.append(round(float(p[1]-surface[0])*1000.,3))
        site["水线采样偏差毫米"]=delta
        site["高低模底"]= [round(float(g.transform(row,g.points(k))[:,1].min()),5) for k in ["skiff","skiff~"]]
        reason=""
        if len(delta)!=9:reason="船腹缺水面"
        elif abs(delta[0])>.15 or max(map(abs,delta))>38.:reason="船底吃水偏离"
        elif min(q[1]-y for y in site["高低模底"])<.37:reason="龙骨露出水面"
        put("舟底",site,reason)
        eye=hook(row,"缆眼")
        cable=min(g.info["special"]["cables"],key=lambda c:np.linalg.norm(eye-c[0]))
        d,layer=nearest(eye,("body_",))
        end,_=nearest(np.array(cable[1]),("body_",))
        match=float(np.linalg.norm(eye-cable[0]))
        put("系缆",{"缆眼":eye.tolist(),"至起点米":match,"距离米":d,"桩端距离米":end,"来源":layer},
            "" if d is not None and end is not None and max(d,end)<.026 and match<.00004 else "缆眼失接")

def lamps():
    for row in placed:
        if row[0]!="lantern":continue
        p=hook(row,"提梁")
        d,layer=nearest(p,("body_","far_","arch_"))
        put("灯笼",{"提梁":p.tolist(),"接触毫米":round(d*1000.,3) if d!=None else None,"支承":layer},
            "" if d!=None and d<.041 else "灯笼脱离托梁")
    p=np.asarray(g.info["special"]["home_meal"])+np.array([-.347,1.46+1.174*.806,-.70])
    d,layer=nearest(p,("body_",))
    put("归灯",{"提梁":p.tolist(),"距离米":d,"支承":layer},"" if d!=None and d<.026 else "归灯失接")

def furniture():
    for row in placed:
        name=row[0]
        if name not in ("table","kitchen","teahouse","store"):continue
        if name!="table" and not any(np.linalg.norm(np.asarray(x["q"])-row[1:4])<.002 for x in g.info["rooms"]):continue
        for lod in ["","~"]:
            p=g.points(name+lod)
            feet=p[p[:,1]<.0001]
            offsets=[]
            for u in [-1,1]:
                for v in [-1,1]:
                    toe=feet[(feet[:,0]*u>.27)&(feet[:,2]*v>.12)]
                    if name!="table":toe=toe[(toe[:,0]*u>3.2)&(toe[:,2]*v>3.18)]
                    if not len(toe):continue
                    # 足垫或柱基底面实测顶点求中心，避免把砖缝当成地面缺失。
                    contact=g.transform(row,np.mean(toe.astype(float),axis=0)[None])[0]
                    level=floor_map.y(*contact)
                    if level!=None:offsets.append(round(float(contact[1]-level)*1000.,3))
            put("桌脚" if name=="table" else "四角柱脚",
                {"原件":name+lod,"中心":row[1:4],"偏差毫米":offsets},
                "" if len(offsets)==4 and max(map(abs,offsets))<.15 else "四足着地异常")
    task=g.info["special"]
    for role in ("basket","meal","home_meal"):
        delta=min(np.linalg.norm(hook(row,"桌面")-task[role]) for row in placed if row[0]=="table")
        put("交互实物",{"标识":role,"挂点偏差毫米":round(float(delta)*1000.,5)},"" if delta<.0001 else "案上悬空")
    kiln=next(q for q in placed if q[0]=="kiln")
    basket=next(q for q in placed if q[0]=="steamer")
    for tag,a,b in [("灶口",hook(kiln,"蒸口"),hook(basket,"灶口")),
                    ("笼盖",hook(basket,"笼盖"),task["lid"]),
                    ("铰轴",hook(basket,"转轴"),np.asarray(task["lid"])+g.models["lid"]["hooks"][KEY+"转轴"])]:
        d=float(np.linalg.norm(a-b))
        put("交互实物",{"标识":tag,"挂点偏差毫米":round(d*1000.,5)},"" if d<.0001 else "笼屉连接松脱")

if __name__=="__main__":
    boats()
    lamps()
    furniture()
    print("网格接触量测",{key:len(rows) for key,rows in report.items()})
    for fault in faults[:14]:print(*fault)
    print("装配异常",len(faults))
    if not faults:
        json_write(ROOT/"proof/36_fit.json",{"说明":"静态几何，水位不含着色器动态涟漪。单位另注。","量测":report,"异常":faults},2)
    raise SystemExit(bool(faults))
