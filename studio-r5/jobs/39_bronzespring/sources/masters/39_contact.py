# -*- coding: utf-8 -*-
"""只读测量运行网格在实际水面处的截线与原尺寸挂点。相对器底高度以米表示。"""
from q39_geometry import ART,read_mesh,JOB
import numpy as np
import json,math

def get(key,low=False):
    return read_mesh(ART/('39_'+key+('_low' if low else '')+'.39mesh'))

def lines_at(tri,y):
    # 所有穿越给定水平面的边，以及沿壁内插得到的真实线段；忽略纯水平面。
    ok=(tri[:,:,1].min(axis=1)<=y)&(tri[:,:,1].max(axis=1)>y)
    around=tri[ok]
    a=around
    b=np.roll(around,-1,axis=1)
    hit=(a[:,:,1]>y)!=(b[:,:,1]>y)
    first=a[hit]
    second=b[hit]
    t=(y-first[:,1])/(second[:,1]-first[:,1])
    pts=first+(second-first)*t[:,None]
    return pts[:,[0,2]].reshape(-1,2,2)

def inner(section):
    start=section[:,0]
    diff=section[:,1]-start
    t=np.clip(-np.sum(start*diff,axis=1)/np.maximum(np.sum(diff*diff,axis=1),1e-20),0.,1.)
    closest=start+diff*t[:,None]
    return np.linalg.norm(closest,axis=1).min()

def check_vessels():
    n=0
    worst=10.
    errors=[]
    for i in range(12):
        results=[]
        for low in (False,True):
            key='bowl%02d'%i
            meta,parts=get(key,low)
            height=meta['hooks']['Liquid'][1]
            radius=meta['hooks']['InnerRim'][0]
            geometry=np.concatenate([p[t] for p,_,_,_,t in parts.values()]).astype('f8')
            valid=[]
            for fill in np.linspace(.0021,1.,65):
                y=height*(.438+.562*fill)
                water=radius*(.528+.472*fill)
                for shift in (-.00038,0.,.00038):
                    section=lines_at(geometry,y+shift)
                    clearance=inner(section)-water
                    valid.append(clearance)
                    n+=1
            minimum=float(min(valid))
            if minimum<=.0004:errors.append([key,low,minimum])
            worst=min(worst,minimum)
            results.append(minimum*1000.)
            assert min(meta['min'][1],0.)==0. and max(meta['min'][1],0.)==0.
            assert meta['hooks']['SetDown']==[0,0,0]
        print('盏 %02d · 高档最窄 %.3f 毫米，低档最窄 %.3f 毫米'%(i+1,results[0],results[1]))
    print('截线 %d 次，保守最小径向余量 %.3f 毫米，低于 0.4 毫米 %d 件'%(n,worst*1000.,len(errors)))
    return errors

def top_at(parts,x,z,limit=999):
    max_y=-1e20
    for p,_,_,_,t in parts.values():
        tri=p[t].astype('f8')
        a=tri[:,0]
        u=tri[:,1]-a
        v=tri[:,2]-a
        det=u[:,0]*v[:,2]-v[:,0]*u[:,2]
        ok=abs(det)>1.e-10
        a,u,v,det=a[ok],u[ok],v[ok],det[ok]
        alpha=((x-a[:,0])*v[:,2]-(z-a[:,2])*v[:,0])/det
        beta=(-(x-a[:,0])*u[:,2]+(z-a[:,2])*u[:,0])/det
        y=a[:,1]+u[:,1]*alpha+v[:,1]*beta
        hit=(alpha>=-1.e-6)&(beta>=-1.e-6)&(alpha+beta<=1.000001)&(y<=limit)
        if hit.any():max_y=max(y[hit].max(),max_y)
    return max_y

def check_mounts():
    errs=[]
    for low in (False,True):
        largest=0.
        for key,names in [('pier',['Lamp']),('stool',['Tray']),('table',['Serve','Lamp']),('shelf',['Bowl%02d'%i for i in range(12)])]:
            m,parts=get(key,low)
            for name in names:
                x,y,z=m['hooks'][name]
                found=top_at(parts,x,z,y+.003)
                diff=abs(found-y)
                if diff>.0005:errs.append((key,name,low,diff))
                largest=max(diff,largest)
        stove,parts=get('stove',low)
        pot=stove['hooks']['Pot'][1]
        supports=[]
        for j in range(3):
            angle=math.tau*(j+.5)/3
            for r in [.035,.056,.069,.091]:
                supports.append(top_at(parts,r*math.sin(angle),r*math.cos(angle)))
        contact=max((pot-v for v in supports),key=abs)
        if abs(contact)>.00065:errs.append(('stove','Pot',low,contact))
        print('%s · 16 处架面、灯座与案面最大差 %.4f 毫米，中心灶托差 %.3f 毫米'%('低档' if low else '高档',largest*1000.,contact*1000.))
        # 以实测底面的内切半径选取接触点。只比最高点会漏掉悬空的小盏。
        contacts=[]
        for i in range(12):
            m,v=get('bowl%02d'%i,low)
            p,_,_,_,t=v['rubbed']
            foot=p[t[(p[t,1]==0.).all(axis=1)]]
            assert len(foot)>0
            lo=np.linalg.norm(foot[:,:,[0,2]],axis=2).max()*.89
            assert lo>.024
            for angle in np.arange(12)*math.tau/12:
                x,z=lo*math.sin(angle),lo*math.cos(angle)
                contacts.append(abs(pot-top_at(parts,x,z)))
        if max(contacts)>.0001:errs.append(('stove','Foot',low,max(contacts)))
        print('十二圈足 %d 个承重点，最大差 %.5f 毫米'%(len(contacts),max(contacts)*1000.))
    return errs

if __name__=='__main__':
    problems=check_vessels()+check_mounts()
    print('待修',problems) if problems else print('39_CONTACT_PASS')
    raise SystemExit(1 if problems else 0)
