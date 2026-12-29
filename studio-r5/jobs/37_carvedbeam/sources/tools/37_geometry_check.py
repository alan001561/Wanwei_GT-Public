"""无渲染几何回读。以最终网格及清单为准，重算变换后的顶点边界和表面交叉。"""
import sys,struct,zlib,hashlib,json
from pathlib import Path
from collections import Counter
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'craft'))
from paths37 import *

def data(k):return json.loads((DATA/('37_'+k+'.json')).read_text('utf8'))
def catalog(k):return json.loads((SRC/'masters'/('37_'+k+'.json')).read_text('utf8'))
def form(key,lod=0):
    b=(MESH/('37_'+key+'_'+str(lod)+'.m37')).read_bytes()
    size,n,c=struct.unpack('<III',b[:12])
    a=zlib.decompress(b[12:])
    assert len(a)==size==n*40+c*4,key
    f=np.frombuffer(a,'<f4',count=n*10)
    ix=np.frombuffer(a,'<u4',offset=n*40).reshape(-1,3)
    assert np.isfinite(f).all() and ix.max()<n and c%3==0,key
    return (f[:3*n].reshape(-1,3),f[3*n:6*n].reshape(-1,3),f[6*n:8*n].reshape(-1,2),f[8*n:].reshape(-1,2),ix)

def rotate(x,angle):
    c,s=np.cos(angle),np.sin(angle)
    return x@np.array([[c,0,-s],[0,1,0],[s,0,c]])

def stats():
    base=catalog('catalog')
    groups=catalog('district_meshes')
    all_groups={**base,**groups}
    hashlist={}
    sizes=np.zeros((3,2),dtype='int64')
    flawed=[]
    inverted=Counter()
    degen=Counter()
    uv_bad=Counter()
    reversed_count=0
    triangle_count=0
    skip=0
    for key,desc in all_groups.items():
        models=desc['lods'] if key in base else desc
        for lod,r in enumerate(models):
            true_lod=int(Path(r['file']).stem.rsplit('_',1)[1])
            v,n,uv,m,ix=form(key,true_lod)
            assert len(v)==r['vertices'] and len(ix)==r['triangles']
            bounds=np.vstack([v.min(0),v.max(0)])
            assert abs(np.array(r['bounds'])-bounds).max()<.00002,(key,r['bounds'],bounds)
            assert np.allclose(np.linalg.norm(n,axis=1),1,atol=.00005)
            assert np.all((m[:,0]>=0)&(m[:,0]<16)) and m[:,1].min()>0
            tri=v[ix].astype(float)
            ns=np.cross(tri[:,2]-tri[:,0],tri[:,1]-tri[:,0])
            area2=np.linalg.norm(ns,axis=1)
            deg=int((area2<.000000001).sum())
            if deg:degen[key]+=deg
            dots=np.sum(ns*n[ix[:,0]],axis=1)
            neg=int((dots<-.00000001).sum())
            if neg:inverted[key]+=neg
            reversed_count+=neg
            triangle_count+=len(ix)
            a,b,c=[uv[ix[:,j]] for j in range(3)]
            udet=(b[:,0]-a[:,0])*(c[:,1]-a[:,1])-(c[:,0]-a[:,0])*(b[:,1]-a[:,1])
            bad=int(np.sum(np.abs(udet)<1e-10))
            if bad:uv_bad[key]+=bad
            if key in base:
                sizes[lod]+=[len(v),len(ix)]
                if lod==0:
                    digest=hashlib.sha256((MESH/r['file']).read_bytes()).hexdigest()
                    assert digest not in hashlist,(hashlist.get(digest),key)
                    hashlist[digest]=key
                if lod:
                    if len(ix)>=models[lod-1]['triangles']:flawed.append([key,lod,'简化未降'])
                    assert r['anchors']==models[0]['anchors']
    return dict(masters=len(base),high_unique=len(hashlist),district=len(groups),
        triangles=triangle_count,lod_counts=sizes.tolist(),flawed=flawed,
        inverted=dict(inverted),zero_area=dict(degen),zero_uv=dict(uv_bad))

def placement():
    layouts=data('layout')
    core=data('district')
    walk=data('walk')
    placements=layouts['objects']
    loaded={}
    border=[]
    grounded=[]
    actual=[]
    crossroad=[]
    contacts=[]
    allv=0
    current=np.array([[1e6]*3,[-1e6]*3])
    waterline=[]
    points=[]
    for key,path in core['paths'].items():
        for a,b in zip(path,path[1:]):
            a,b=np.array(a),np.array(b)
            d=b-a
            n=np.array([-d[2],0,d[0]],dtype=float)
            n/=np.linalg.norm(n)
            for off in [0,-1.1,1.1]:
                for t in range(4):points.append(a+d*t/4+n*off)
    points=np.array(points)
    walk_tri=np.array([t[:3] for t in walk['triangles']])
    walklo,walkhi=walk_tri.min(1),walk_tri.max(1)
    def cast(pts,tri):
        if not len(tri) or not len(pts):return []
        a=tri[:,0]
        e=tri[:,1]-a
        f=tri[:,2]-a
        det=e[:,0]*f[:,2]-e[:,2]*f[:,0]
        use=np.abs(det)>1e-9
        a,e,f,det=a[use],e[use],f[use],det[use]
        hits=[]
        for p in pts:
            dp=p-a
            s=(dp[:,0]*f[:,2]-dp[:,2]*f[:,0])/det
            t=(e[:,0]*dp[:,2]-e[:,2]*dp[:,0])/det
            ok=(s>=-.0001)&(t>=-.0001)&(s+t<=1.0001)
            hits.append((a[:,1]+e[:,1]*s+f[:,1]*t)[ok])
        return hits
    for key,o,angle,scale,kind in placements:
        if key not in loaded:loaded[key]=form(key,layouts['parts'].get(key,[0])[0])
        pos,n,uv,m,ix=loaded[key]
        v=rotate(pos*scale,angle)+o
        lo,hi=v.min(0),v.max(0)
        current[0]=np.minimum(current[0],lo)
        current[1]=np.maximum(current[1],hi)
        allv+=len(v)
        if np.any(lo<[-2048.00028,-452,-2048.00028]) or np.any(hi>[2048.00028,131.99999,2048.00028]):
            border.append([key,o,lo.tolist(),hi.tolist()])
        if key.startswith('rock') or key.startswith('fern') or key=='stand':
            idx=np.all((points>=lo-[0,2.4,0]) & (points<=hi+[0,.11,0]),axis=1)
            if idx.any():
                q=points[idx]
                faces=v[ix]
                for foot,ys in zip(q,cast(q,faces)):
                    if np.any((ys-foot[1]>.12)&(ys-foot[1]<2.11)) or np.sum(ys>foot[1]+.51)%2:
                        crossroad.append([key,o,foot.round(3).tolist()])
                        break
        if key in ['bench','selection','pile','seat','feast','shelf0','shelf1','shelf2','stand','sign'] or key.startswith(('relic','desk_')):
            # 按摆件中心投射至最终三角形。记录最近支撑高度，另验各腿的下端。
            p=np.array(o)
            inxz=(walklo[:,0]<=p[0]+.0001)&(walkhi[:,0]>=p[0]-.0001)&(walklo[:,2]<=p[2]+.0001)&(walkhi[:,2]>=p[2]-.0001)
            hits=cast([p],walk_tri[inxz])
            if hits and len(hits[0]):
                err=float(np.min(np.abs(hits[0]-lo[1])))
            else:err=999
            if err>.032:grounded.append([key,o,err])
            contacts.append(err)
        if key in ['selection','bench','feast','pile','seat'] or key.startswith(('relic','desk_')):
            legs=v[v[:,1]<lo[1]+.0005]
            if len(legs)==0:raise RuntimeError(key)
            for p in legs:
                inxz=(walklo[:,0]<=p[0]+.0001)&(walkhi[:,0]>=p[0]-.0001)&(walklo[:,2]<=p[2]+.0001)&(walkhi[:,2]>=p[2]-.0001)
                hits=cast([p],walk_tri[inxz])
                if not hits or not len(hits[0]) or np.min(np.abs(hits[0]-p[1]))>.032:
                    actual.append([key,o,p.tolist()])
                    break
    return dict(placement_count=len(placements),transformed_vertices=allv,local_min_max=current.tolist(),
        outside=border,support_count=len(contacts),unsupported=grounded,foot_failure=actual,
        travel_clearance_samples=len(points),protrusions=crossroad)

if __name__=='__main__':
    q=stats()
    p=placement()
    write_json(ROOT/'proof'/'37_geometry.json',dict(forms=q,placement=p))
    for d in (q,p):
        for k,v in d.items():
            if isinstance(v,list) and len(v)>5:print(k,len(v),v[:3])
            elif isinstance(v,dict):print(k,len(v),list(v.items())[:6])
            else:print(k,v)
    sys.exit(int(any([p['outside'],p['foot_failure'],p['unsupported'],p['protrusions'],
        q['flawed'],q['inverted'],q['zero_area'],q['zero_uv']])))
