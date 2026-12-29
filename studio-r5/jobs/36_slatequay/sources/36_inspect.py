"""复核基础资源。逐顶点变换后检查米制范围、面法线、UV、物件支承、路段去重与高风险邻接。"""
from quay36_geometry import *
import numpy as np
from collections import Counter,defaultdict
from functools import lru_cache

def read(key):return json.loads((DATA/("36_"+key+".json")).read_text(encoding="utf-8"))
info=read("layout")
kit=read("kit")
art=read("land")
props=read("arrange")
geo=read("collision")
models=read("catalog")
errors=[]
issues=[]
summary={}
def check(ok,msg):
    if not ok:errors.append(msg)

def unpack(path,desc):
    with (DATA/("36_"+path+".w36")).open("rb") as f:
        f.seek(desc[0])
        buf=zlib.decompress(f.read(desc[1]))
    n=desc[2]
    p=np.frombuffer(buf,np.dtype("<f4"),count=n*3).reshape(-1,3)
    normal=np.frombuffer(buf,"<f4",count=n*3,offset=12*n).reshape(-1,3)
    uv=np.frombuffer(buf,"<f4",count=n*2,offset=24*n).reshape(-1,2)
    c=np.frombuffer(buf,"<f4",count=n*4,offset=32*n).reshape(-1,4)
    index=np.frombuffer(buf,"<u4",offset=n*48).reshape(-1,3)[:,[0,2,1]]
    return p,normal,uv,c,index

@lru_cache(None)
def points(name):return unpack("kit",kit[name])[0]

def master_checks():
    result=defaultdict(int)
    edges=defaultdict(int)
    ids=set()
    for prefix,table in [("kit",kit),("land",art)]:
        for key,desc in table.items():
            p,n,uv,c,f=unpack(prefix,desc)
            check(f.max()<len(p) and f.shape[0]*3==desc[3],key+" 索引")
            check(all(np.all(np.isfinite(v)) for v in (p,n,uv,c)),key+" 非有限值")
            check(np.max(np.abs(np.linalg.norm(n,axis=1)-1))<2e-4,key+" 法线长度")
            if prefix=="kit":
                ids.update(np.unique(np.rint(c[:,0]*255)).astype(int).tolist())
            for kind,arr in [("顶点",p),("三角",f)]:
                result[prefix+"_"+kind]+=len(arr)
            t=p[f]
            cr=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0])
            nmag=np.linalg.norm(cr,axis=1)
            reverse=((cr*n[f[:,0]]).sum(axis=1)<-1e-10)
            degenerate=(nmag<1e-11)
            un=uv[f]
            u=un[:,1]-un[:,0];v=un[:,2]-un[:,0]
            flat_uv=(np.abs(u[:,0]*v[:,1]-u[:,1]*v[:,0])<1e-13)
            if reverse.sum() or degenerate.sum() or flat_uv.sum():
                issues.append([key,int(reverse.sum()),int(degenerate.sum()),int(flat_uv.sum())])
            for label,data in [("反向",reverse),("退化",degenerate),("零面积UV",flat_uv)]:
                result[prefix+"_"+label]+=int(data.sum())
            if key.startswith(("pool_","flow_")):
                check(np.ptp(p[:,1])>.0003,"水体缺少 Y 起伏 "+key)
            if prefix=="kit" and not key.endswith("~"):
                name=models[key]
                check(name["normalized"]==[0,0,0,0,0,0,1,1,1],"单体变换 "+key)
                check(name["triangles"][1]<name["triangles"][0],"简化未生效 "+key)
                # 有可量测斜面且不是只有横竖面的平板。
                if name["family"] in ["石阶","路沿","汀步","桥构","排水沟"] and np.any((np.abs(n[:,1])>.035)&(np.abs(n[:,1])<.991)):
                    edges[name["family"]]+=1
    for name in ["kit","land"]:
        check(result[name+"_反向"]==0 and result[name+"_退化"]==0 and result[name+"_零面积UV"]==0,name+" 面和展开")
    check(len(ids.intersection(set(range(6))))==6,"六类石材没有全部指派")
    check(sum(edges.values())>=36,"斜棱构件不足")
    summary["几何"]=dict(result)
    summary["有斜面构件"]=dict(edges)
    summary["面诊断_模型_反向_退化_UV"]=issues

def transform(row,p):
    k,x,y,z,r,sx,sy,sz,g,gx=row[:10]
    # 列向量依次是局部 X、U、Z（含廊檐剪切）。
    basis=np.array(((cos(r)*sx,gx*sx,-sin(r)*sx),(0,sy,0),(sin(r)*sz,g*sz,cos(r)*sz)))
    if len(row)>10:
        a=row[10]
        assert g==gx==0 and sx==sy==sz
        basis=np.array(((1,0,0),(0,cos(a),sin(a)),(0,-sin(a),cos(a))))@basis
    return p@basis+np.array((x,y,z))

def solid_samples(missing):
    # 从实物网格逐三角求支承面，不拿模型自身或手写标高替代。
    out=[]
    cache={}
    for name,reason,xyz in missing:
        x,y,z=xyz
        diff=1e6;source=""
        for key,desc in art.items():
            if not key.startswith(("body_","arch_")):continue
            low,high=desc[4]
            if x<low[0] or z<low[2] or x>high[0] or z>high[2]:continue
            if not key in cache:
                p,n,uv,c,idx=unpack("land",desc)
                cache[key]=p[idx[n[idx[:,0],1]>.96]]
            q=cache[key]
            if not len(q):continue
            xx=q[:,:,0];zz=q[:,:,2]
            close=(xx.max(1)>=x)&(xx.min(1)<=x)&(zz.max(1)>=z)&(zz.min(1)<=z)
            for a,b,c in q[close].astype(np.float64):
                e=b-a;f=c-a
                den=e[0]*f[2]-f[0]*e[2]
                if abs(den)<1e-9:continue
                u=((x-a[0])*f[2]-(z-a[2])*f[0])/den
                v=((z-a[2])*e[0]-(x-a[0])*e[2])/den
                if min(1-u-v,u,v)<-.0001:continue
                h=a[1]+u*e[1]+v*f[1]
                if abs(h-y)<diff:diff=abs(h-y);source=key
        out.append(dict(model=name,at=xyz,contact=source,offset_mm=round(float(diff)*1000,3)))
        check(diff<.001,"实体支承偏高 "+name+" "+str(xyz))
    return out

class Floor:
    def __init__(self):
        self.bins=defaultdict(list)
        for entry in geo["surfaces"]:
            _,_,a,b,c,d=entry
            for q in [(a,b,c),(a,c,d)]:
                for i in range(floor(min(p[0] for p in q)/7),floor(max(p[0] for p in q)/7)+1):
                    for j in range(floor(min(p[2] for p in q)/7),floor(max(p[2] for p in q)/7)+1):
                        self.bins[i,j].append(q)
    def y(self,x,y,z):
        hs=[]
        for a,b,c in self.bins[floor(x/7),floor(z/7)]:
            e=sub(b,a);f=sub(c,a)
            px=x-a[0];pz=z-a[2]
            den=e[0]*f[2]-f[0]*e[2]
            if abs(den)<1e-8:continue
            p=(px*f[2]-f[0]*pz)/den;q=(e[0]*pz-px*e[2])/den
            if p<-.0001 or q<-.0001 or p+q>1.0001:continue
            hs.append(a[1]+e[1]*p+f[1]*q)
        return min(hs,key=lambda t:abs(t-y)) if hs else None

def fit():
    active=set()
    bounds=[np.array([-2048.,-452.,-2048.]),np.array([2048.,132.,2048.])]
    cnt=Counter()
    low=np.array([1e6]*3);high=-low
    pose_diag=[]
    invalid=[]
    floor_map=Floor()
    feet=[]
    for e in props:
        for row in e[3]:
            name=row[0]
            active.add(name)
            for mode in [name,name+"~"]:
                pos=transform(row,points(mode))
                pmin=pos.min(axis=0);pmax=pos.max(axis=0)
                low=np.minimum(low,pmin);high=np.maximum(high,pmax)
                if not (np.all(pmin>=bounds[0]) and np.all(pmax<bounds[1])):invalid.append([mode,row[1:4]])
                cnt["变换后顶点"]+=len(pos)
            if name.startswith("stair_") or name in ("table","kiln","guide_light","gallery","bollard","store","teahouse","kitchen"):
                x,y,z=row[1:4]
                if name.startswith("stair_"):y+=.16
                height=floor_map.y(x,y,z)
                if height==None:
                    pose_diag.append([name,"路肩或非步行基座",row[1:4]])
                    continue
                off=round((y-height)*1000,2)
                if abs(off)>3.1:
                    pose_diag.append([name,off,row[1:4]])
                else:feet.append(abs(off))
    for row in art.values():
        check(np.all(np.array(row[4][0])>=bounds[0]) and np.all(np.array(row[4][1])<=bounds[1]),"街面出界 "+str(row[4]))
    check(not invalid,"分档模型出界 "+str(invalid[:8]))
    check(not [p for p in pose_diag if p[0].startswith("stair_") or p[0] in ["kiln","table"]],"踏步或灶桌支承")
    cnt["非动态唯一原件"]=len(active)
    cnt["实测中心贴地数"]=len(feet)
    cnt["最大中心偏差毫米"]=max(feet)
    summary["支承中心与旋转边界"]={**cnt,"最小":low.tolist(),"最大":high.tolist(),"出界":invalid,
         "非街面基座三角复核":solid_samples(pose_diag),"说明":"灯柱、拴船石、屋外附筑与檐廊按实际基座复核。"}

def dimensions():
    facts={}
    for key,row in models.items():
        if key not in ["table","creel","steamer","lid","bowl","kiln","skiff","teahouse","wheel"]:continue
        facts[key]=[row["size_m"],row["hooks"]]
    summary["关键尺寸与挂点"]=facts
    h=models["table"]["bounds_m"][1][1]
    check(abs(info["special"]["basket"][1]-info["spots"]["take"][1]-h)<.001,"笋筐与桌")
    check(abs(info["special"]["meal"][1]-info["spots"]["share"][1]-h)<.001,"分食碗与桌")
    check(abs(info["special"]["lid"][1]-info["spots"]["steam"][1]-1.301)<.0001,"蒸屉和灶")
    check(len(info["puddles"])>=4 and all(len(i["overflow"])>=3 for i in info["puddles"]),"四处积水漫流")
    check(len(set((row[1],row[2]) for row in info["links"]))==len(info["links"]),"重复点对")

def uniqueness():
    # 五条实际去重通行线的路心各相隔一米采样；与已计入段相距两米以内的点单独列出。
    cells=defaultdict(list)
    dup=0;lines=0;trimmed=0
    shared=Counter()
    after=0
    for name,a,b,kind,points36 in info["links"]:
        if kind!="岩街":continue
        lines+=1
        total=sum(hypot(v[0]-u[0],v[2]-u[2]) for u,v in zip(points36,points36[1:]))
        where=0.
        for u,v in zip(points36,points36[1:]):
            cnt=max(1,ceil(length(sub(v,u))))
            stride=hypot(v[0]-u[0],v[2]-u[2])
            for k in range(cnt):
                p=mix(u,v,k/cnt)
                at=where+stride*k/cnt
                ends=min(at,total-at)<5.
                if not ends:trimmed+=1
                i,j=floor(p[0]/3),floor(p[2]/3)
                for xx in (-1,0,1):
                    for zz in (-1,0,1):
                        for other,site,edge in cells[i+xx,j+zz]:
                            if name!=other and hypot(site[0]-p[0],site[2]-p[2])<2:
                                dup+=1
                                shared[name+" · "+other]+=1
                                if not ends and not edge:after+=1
                cells[i,j].append((name,p,ends))
            where+=stride
    check(lines==5,"长路段数")
    check(after==0,"扣除岔口后仍有平面重合")
    summary["路线二次排重"]={"不同长路":lines,"异段水平两米内样本对":dup,"相近路段":dict(shared),
        "处理":"实走保守数每段扣首尾共十米，导航线按不超过一米的间隔复查。","扣后样本":trimmed,"扣后相近对":after}

def boundary():
    # 对封岩网格做沿法线方向的截取。宽部沿边 8 米、竖向约 12 米一条，拱口邻域加密。
    all_t=[]
    for key,desc in art.items():
        if key.startswith("edge_"):
            p,n,uv,c,idx=unpack("land",desc)
            all_t.append(p[idx].astype(np.float64))
    t=np.concatenate(all_t)
    counts={}
    for name,axis,sign,center in [("西",0,-1,None),("北",2,-1,None),("东",0,1,(736,-72)),("南",2,1,(480,-60))]:
        tris=t[(t[:,:,axis]*sign>2035.).all(axis=1)][:,:,[2-axis,1]]
        lateral=np.arange(-2047.998,2048.,8.)
        levels=np.linspace(-451.998,131.998,50)
        if center:
            lateral=np.r_[lateral,center[0]+np.arange(-48.,48.,.373),center[0]+np.array([-6.001,-5.999,5.999,6.001])]
            levels=np.r_[levels,center[1]+np.arange(-1.06,11.201,.148)]
        side,y=np.meshgrid(np.unique(lateral),np.unique(levels))
        occupied=np.zeros(side.shape,dtype=bool)
        for a,b,c in tris:
            u=b-a;v=c-a
            det=u[0]*v[1]-u[1]*v[0]
            if abs(det)<1e-10:continue
            i,j=np.searchsorted(side[0],[min(a[0],b[0],c[0])-.00005,max(a[0],b[0],c[0])+.00005])
            k,l=np.searchsorted(y[:,0],[min(a[1],b[1],c[1])-.00005,max(a[1],b[1],c[1])+.00005])
            xq=side[k:l,i:j]-a[0];yq=y[k:l,i:j]-a[1]
            s=(xq*v[1]-yq*v[0])/det
            d=(u[0]*yq-u[1]*xq)/det
            occupied[k:l,i:j]|=(s>=-1e-8)&(d>=-1e-8)&(s+d<=1.00000001)
        aperture=np.zeros_like(occupied)
        if center:
            u=np.abs(side-center[0])
            h=y-center[1]
            aperture=(u<6)&(h>0)&(h<np.where(u<=4,10-.25*u,13-u))
        faults=(occupied==aperture)
        counts[name]={"剖面采样":int(side.size),"应留空":int(aperture.sum()),"漏封":int((faults&~aperture).sum()),"错封":int((faults&aperture).sum())}
        if faults.any():
            check(False,name+"侧封岩差异 "+str(np.array([side[faults],y[faults]]).T[:4].tolist()))
    summary["外缘截面投影"]=counts
    print("封岩投影抽检",counts)

if __name__=="__main__":
    master_checks()
    fit()
    dimensions()
    uniqueness()
    boundary()
    summary["异常"]=errors
    json_write(ROOT/"proof/36_geometry_check.json",summary,2)
    print("网格",summary["几何"],"斜棱",summary["有斜面构件"],"面诊断",issues[:10])
    print("非街面实体支承复核",len(summary["支承中心与旋转边界"]["非街面基座三角复核"]),"异常",errors[:10])
    raise SystemExit(bool(errors))
