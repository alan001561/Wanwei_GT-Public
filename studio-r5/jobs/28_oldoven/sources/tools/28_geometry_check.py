"""只读二进制和清单，独立于写出端检查坐标与绕序。"""
import numpy as np
import json, struct, hashlib
from pathlib import Path

root=Path(__file__).resolve().parents[2]
entries=json.loads((root/'sources/studio/28_forms.json').read_text(encoding='utf8'))
forms=root/'project/districts/glass_deep/28_oldoven/forms'
assert set(forms.glob('*.m28'))=={forms/f'28_{row["key"]}.m28' for row in entries}
assert len([q for q in entries if q['group']=='建筑件'])==28
assert len(set(q['sha256'] for q in entries))==len(entries)
total=0
for row in entries:
    data=(forms/('28_'+row['key']+'.m28')).read_bytes()
    assert hashlib.sha256(data).hexdigest()==row['sha256']
    tag,n,i=struct.unpack('<4sII',data[:12])
    assert tag==b'OV28' and i%3==0 and i//3==row['triangles'] and len(data)==12+56*n+4*i
    def buf(start,size):
        ans=np.frombuffer(data,dtype='<f',count=n*size,offset=12+4*start*n).reshape(-1,size)
        assert np.isfinite(ans).all()
        return ans
    v=buf(0,3)
    ns=buf(3,3)
    uv,kind,colour=buf(6,2),buf(8,2),buf(10,4)
    assert np.allclose(np.linalg.norm(ns,axis=1),1,atol=.0001)
    assert uv.ptp(axis=0).min()>0
    assert kind[:,0].min()>=0 and kind[:,0].max()<=15
    assert colour.min()>=0 and colour.max()<=1
    idx=np.frombuffer(data,'<i',i,12+56*n).reshape(-1,3)
    assert idx.max()<n and idx.min()>=0
    vert=v[idx]
    coordinates=np.sort(vert.copy().view('V12').reshape(-1,3),axis=1)
    assert len(np.unique(coordinates,axis=0))==len(idx),row['key']+' 存在重复面'
    normal=np.cross(vert[:,2]-vert[:,0],vert[:,1]-vert[:,0])
    dots=(normal*ns[idx].mean(axis=1)).sum(axis=1)
    degenerate=(np.linalg.norm(normal,axis=1)<1e-10).sum()
    assert not degenerate and (dots>=0).all(),(row['key'],degenerate,(dots<0).sum())
    assert np.allclose([v.min(axis=0),v.max(axis=0)],row['bounds'],atol=.00001)
    turned=[]
    for angle in (0,.5934,np.pi/2):
        c,s=np.cos(angle),np.sin(angle)
        tr=v@np.array([[c,0,-s],[0,1,0],[s,0,c]])
        turned.append(np.round(tr.ptp(axis=0),3).tolist())
    print('28_'+row['key'],row['title'],n,i//3,'转角 0/34/90 度尺寸',turned)
    total+=i//3
print(f'母件检查 {len(entries)} 件，{total} 个三角形，索引、SHA-256、绕序、单位法线和局部边界符合。')
