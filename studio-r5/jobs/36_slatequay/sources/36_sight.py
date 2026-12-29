"""按选定视线校验实际渲染用三角面。只作几何无遮挡探测，不做光栅化、成像或烘焙。"""
import sys,importlib
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
audit=importlib.import_module("36_inspect")
from quay36_geometry import *
import numpy as np
import itertools

shots=json.loads((ROOT/"project/tests/36_sights.json").read_text(encoding="utf-8"))

def collision(eye,dest,ignore=(),low=False):
    a=np.asarray(eye,dtype=np.float64);b=np.asarray(dest,dtype=np.float64)
    d=b-a;dist=np.linalg.norm(d);d=d/dist
    near=dist;obj=None
    lo,hi=np.minimum(a,b),np.maximum(a,b)
    def target(label,pts,index):
        nonlocal near,obj
        q=pts[index]
        if not len(q):return
        e=q[:,1]-q[:,0];f=q[:,2]-q[:,0];p=np.cross(d,f)
        det=np.einsum("ij,ij->i",p,e)
        valid=np.abs(det)>1.e-9
        det[~valid]=1
        rel=a-q[:,0]
        crossp=np.cross(rel,e)
        u=np.einsum("ij,ij->i",p,rel)/det
        v=(crossp@d)/det
        t=np.einsum("ij,ij->i",f,crossp)/det
        valid &= (t>.068)&(t<near-.0005)&(u>=-.000003)&(v>=-.000003)&(u+v<1.000003)
        if np.any(valid):
            near=np.min(t[valid]);obj=label
    for key,row in audit.art.items():
        if low and key.startswith("fine_"):continue
        if key.startswith(("flow_","pool_","river_")):continue
        box=row[4]
        if np.any(box[0]>hi) or np.any(box[1]<lo):continue
        p,n,uv,c,ind=audit.unpack("land",row)
        target(key,p,ind)
    for group in audit.props:
        if low and group[2]==0:continue
        for row in group[3]:
            name=row[0]+("~" if low else "")
            if name in ignore:continue
            x,y,z=row[1:4]
            if not (lo[0]-28<x<hi[0]+28 and lo[2]-28<z<hi[2]+28):continue
            minv,maxv=audit.kit[name][4]
            corners=audit.transform(row,np.array(list(itertools.product(*zip(minv,maxv)))))
            if np.any(corners.min(0)>hi) or np.any(corners.max(0)<lo):continue
            p,n,uv,c,ind=audit.unpack("kit",audit.kit[name])
            target(name+"@"+str(row[1:4]),audit.transform(row,p),ind)
    return {"first_static":obj,"metres":round(float(near),4),"remaining":round(float(dist-near),4),"where":np.round((a+d*near),4).tolist()}

def run():
    focus=[]
    for s in shots:
        if s["id"][:2] not in ["01","07","08","09","10","11","12","13","14","15","17","18","19","20"] and int(s["id"][:2])<26:continue
        focus.append((s["id"],s["eye"],s["at"]))
    focus+= [
        ("开局实走→笋尖",[.247,2.252,3.09],[-1.86,-1.82,-24.5]),
        ("开局实走→水车前轴盖",[.247,2.252,3.09],[-17.91,5.873,-46.763]),
        ("1.5 米→笋尖",[0,1.5,0],[-1.86,-1.82,-24.5]),
        ("1.5 米→水车前轴盖",[0,1.5,0],[-17.91,5.873,-46.763]),
        ("上桥→灶房门口",[79,6.5,-24],[103,4.8,-29.1]),
        ("桥下→对岸",[80,-1.7,-38],[80,-2.,-15]),
        ("饭堂→热碗",[106,4.7,-15.5],[106,4.142,-14.2])]
    report=[]
    for name,p,q in focus:
        low=any(shot["id"]==name and shot.get("low") for shot in shots)
        item={"name":name,"eye":p,"at":q,"low":low,**collision(p,q,low=low)}
        print(name,item["first_static"],item["remaining"],item["where"])
        report.append(item)
    json_write(ROOT/"proof/36_sightlines.json",report,2)
    blockers=[row for row in report if row["first_static"] and not (row["name"].startswith("11_") and row["first_static"].startswith("store@"))]
    if blockers:raise RuntimeError("目标视线被遮挡 "+str(blockers))
    return report
if __name__=="__main__":run()
