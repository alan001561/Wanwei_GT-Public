"""以实物三角网再查行走净空。与引擎的胶囊、查询面和墙碰撞分开测量。"""
import importlib
import itertools
from functools import lru_cache
from collections import defaultdict,Counter
from quay36_place import *
import numpy as np
audit=importlib.import_module("36_inspect")

def route_samples():
    ground=audit.Floor()
    rows=[]
    missing=[]
    for name,a,b,kind,trail in audit.info["links"]:
        for first,last in zip(trail,trail[1:]):
            width=.293
            offset=turn(tan(first,last))
            cnt=max(1,ceil(xzd(first,last)/.667))
            for side in (0,width,-width):
                prev=None
                for j in range(cnt+1):
                    p=move(mix(first,last,j/cnt),offset,side)
                    h=ground.y(*p)
                    if h is None or abs(h-p[1])>.276:
                        missing.append([name,roundp(p),h])
                        prev=None
                        continue
                    q=(p[0],h,p[2])
                    if prev is not None:
                        for y in (.324,1.507,1.734):
                            rows.append([name,side,move(prev,U,y),move(q,U,y)])
                    rows.append([name,side,move(q,U,.253),move(q,U,1.734)])
                    prev=q
    return rows,missing

@lru_cache(None)
def base(key):
    p,n,uv,c,idx=audit.unpack("kit",audit.kit[key])
    return p,idx

class Sweep36:
    def __init__(self,rows):
        self.info=rows
        self.pos=np.array([x[2:] for x in rows])
        self.lo=self.pos.min(1)
        self.hi=self.pos.max(1)
        self.areas={}
        self.hit=[]
        self.count=Counter()
        self.samples=0
        self.kit_attempts=0
        self.land_attempts=0
        self.pairs=0
        self.active=0
        bins=defaultdict(list)
        gkeys=np.floor(self.pos[:,:,(0,2)]/6.).astype('int32')
        for j,(a,b) in enumerate(gkeys.tolist()):
            bins[tuple(a)].append(j)
            if a!=b:bins[tuple(b)].append(j)
            if a[0]!=b[0] and a[1]!=b[1]:
                bins[a[0],b[1]].append(j)
                bins[b[0],a[1]].append(j)
        self.keys=list(bins)
        for key,idx in bins.items():
            arr=np.array(idx)
            self.areas[key]=(arr,self.lo[arr].min(0),self.hi[arr].max(0))
    def bins(self,low,high):
        x,z=floor(low[0]/6.),floor(low[2]/6.)
        v,w=floor(high[0]/6.),floor(high[2]/6.)
        if (v-x+1)*(w-z+1)>len(self.keys):
            keys=self.keys
        else:
            keys=itertools.product(range(x,v+1),range(z,w+1))
        for key in keys:
            if key not in self.areas:continue
            ids,lo,hi=self.areas[key]
            if np.any(low>hi) or np.any(high<lo):continue
            yield ids,lo,hi
    def test(self,kind,loc,p,ix,cells):
        if not cells:return
        self.active+=1
        t=p[ix].astype(np.float64)
        lo,hi=t.min(1),t.max(1)
        for ids,left,right in cells:
            selection=np.flatnonzero(np.all(lo<=right,1)&np.all(hi>=left,1))
            if not len(selection):continue
            for chunk in range(0,len(selection),260):
                sub_ix=selection[chunk:chunk+260]
                near=lo[sub_ix]
                far=hi[sub_ix]
                ok=(near[:,0,None]<=self.hi[ids,0]) & (far[:,0,None]>=self.lo[ids,0])
                for k in (1,2):ok&=(near[:,k,None]<=self.hi[ids,k]) & (far[:,k,None]>=self.lo[ids,k])
                row,col=np.nonzero(ok)
                if not len(row):continue
                fi=sub_ix[row]
                rays=ids[col]
                self.pairs+=len(rays)
                pos=self.pos[rays]
                d=pos[:,1]-pos[:,0]
                a=t[fi,0]
                e=t[fi,1]-a
                f=t[fi,2]-a
                rel=pos[:,0]-a
                pp=np.cross(d,f)
                det=np.einsum('ij,ij->i',e,pp)
                good=np.abs(det)>1e-12
                det[~good]=1.
                crossp=np.cross(rel,e)
                u=np.einsum('ij,ij->i',rel,pp)/det
                v=np.einsum('ij,ij->i',d,crossp)/det
                r=np.einsum('ij,ij->i',f,crossp)/det
                good&=(u>=0.)&(v>=0.)&(u+v<=1.)&(r>=0.)&(r<=1.)
                for i in np.flatnonzero(good):
                    road,across,_,_=self.info[rays[i]]
                    k=(road,kind,loc)
                    self.count[k]+=1
                    if self.count[k]<=4:
                        q=pos[i,0]+d[i]*r[i]
                        self.hit.append([road,kind,loc,across,q.round(5).tolist()])
    def run(self,low):
        for key,row in audit.art.items():
            if low and key.startswith("fine_"):continue
            self.land_attempts+=1
            cells=list(self.bins(*map(np.array,row[4])))
            if not cells:continue
            p,n,uv,c,ix=audit.unpack("land",row)
            self.test(key,"区块",p,ix,cells)
        for x,z,tier,items in audit.props:
            if low and tier==0:continue
            for row in items:
                self.kit_attempts+=1
                key=row[0]+("~" if low else "")
                box=audit.kit[key][4]
                q=audit.transform(row,np.array(list(itertools.product(*zip(*box)))))
                cells=list(self.bins(q.min(0),q.max(0)))
                if not cells:continue
                p,ix=base(key)
                self.test(key,str(row[1:4]),audit.transform(row,p),ix,cells)
        return {"检查静态批次":self.land_attempts,"检查场景物件":self.kit_attempts,"进入精确检查":self.active,
                "候选线面配对":self.pairs,"检出物件数":len(self.count),"首批碰触":self.hit[:80]}

if __name__=="__main__":
    rays,missing=route_samples()
    result={"方法":"按 26 段导航线分别在中线及左右 0.293 米处，间隔不超过 0.667 米，以分层地坪为基准，"
        "检查 0.324、1.507、1.734 米高的水平行进线及 0.253 至 1.734 米的垂线。高低静态网格分测。"
        "不含摆动、透明效果或人物动作。双面三角求交，不以碰撞体代替实物。","每档线段":len(rays),"失去地面":len(missing),"缺地首例":missing[:12]}
    print("每档通行线",len(rays),"失去地面",len(missing),missing[:5],flush=True)
    for low in (False,True):
        label="低档" if low else "高档"
        result[label]=Sweep36(rays).run(low)
        print(label,"拦路实物",result[label]["检出物件数"],result[label]["首批碰触"][:8],flush=True)
    json_write(ROOT/"proof/36_clearance.json",result,2)
    if missing or result["高档"]["检出物件数"] or result["低档"]["检出物件数"]:raise SystemExit(1)
