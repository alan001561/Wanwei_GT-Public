"""Lossless GLB editing for Wanwei 2.2.0. Read the source, emit a separate overlay."""
import json,struct
from pathlib import Path
import numpy as np
DT={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
class Model:
    def __init__(self,src):
        self.name=src.stem
        with src.open('rb') as f:
            magic,version,size,l,tag=struct.unpack('<4sIII4s',f.read(20))
            assert (magic,version,tag)==(b'glTF',2,b'JSON')
            self.doc=j=json.loads(f.read(l)); n,kind=struct.unpack('<I4s',f.read(8)); assert kind==b'BIN\0'
            self.bin=bytearray(f.read(n))
        self.access=j['accessors']; self.views=j['bufferViews']; self.parts=j['meshes'][0]['primitives']; self.mats=j['materials']; self.nodes=j['nodes']
        self.skin=j['skins'][0]; self.joints=self.skin['joints']; self.bones=[self.nodes[k]['name'] for k in self.joints]
        self.new={}
        self.faces_before=sum(self.access[p['indices']]['count']//3 for p in self.parts)
    def get(self,index):
        a=self.access[index]; v=self.views[a['bufferView']]; nt=NC[a['type']]; n=a['count']; dt=DT[a['componentType']]
        if index in self.new: return self.new[index]
        assert 'byteStride' not in v
        pos=v.get('byteOffset',0)+a.get('byteOffset',0)
        arr=np.frombuffer(self.bin,dtype=dt,offset=pos,count=nt*n).reshape(n,nt)
        if a.get('normalized'): return arr.astype('f')/np.iinfo(arr.dtype).max
        return arr
    def put(self,index,arr):
        a=self.access[index]; arr=np.ascontiguousarray(arr).reshape(-1,NC[a['type']]); self.new[index]=arr
        assert np.isfinite(arr).all()
        if 'min' in a or 'max' in a: a['min']=arr.min(0).tolist(); a['max']=arr.max(0).tolist()
        a['count']=len(arr)
    def add(self,arr,ty,dt=5126,bounds=False,target=None):
        v={'buffer':0}
        if target:v['target']=target
        a={'bufferView':len(self.views),'type':ty,'count':len(arr),'componentType':dt}
        if bounds:a.update(min=[],max=[])
        self.views.append(v); self.access.append(a); idx=len(self.access)-1; self.put(idx,arr); return idx
    def attr(self,surf):
        part=self.parts[surf]
        return {n:self.get(i) for n,i in part['attributes'].items()}, self.get(part['indices']).reshape(-1,3)
    def save(self,dst):
        changes={}
        for i,arr in self.new.items():
            a=self.access[i]; vi=a['bufferView']; v=self.views[vi]; dt=DT[a['componentType']]
            assert vi not in changes and not a.get('byteOffset',0) and 'byteStride' not in v
            if a.get('normalized'): arr=np.rint(np.clip(arr,0,1)*np.iinfo(dt).max)
            if a['componentType']!=5126: assert arr.max()<=np.iinfo(dt).max and arr.min()>=0
            changes[vi]=arr.astype(dt,copy=False).tobytes()
        data=bytearray()
        for vi,v in enumerate(self.views):
            off=v.get('byteOffset',0)
            chunk=changes.get(vi)
            if chunk is None:chunk=memoryview(self.bin)[off:off+v['byteLength']]
            data.extend(b'\0'*(-len(data)%4));v.update(byteOffset=len(data),byteLength=len(chunk));data.extend(chunk)
        data.extend(b'\0'*(-len(data)%4));self.doc['buffers'][0]['byteLength']=len(data)
        j=json.dumps(self.doc,separators=(',',':'),ensure_ascii=False,allow_nan=False).encode();j+=b' '*(-len(j)%4)
        dst.parent.mkdir(exist_ok=True,parents=True)
        with dst.open('wb') as f:
            f.write(struct.pack('<4sIII4s',b'glTF',2,28+len(data)+len(j),len(j),b'JSON'));f.write(j);f.write(struct.pack('<I4s',len(data),b'BIN\0'));f.write(data)

def islands(faces,n):
    # Vectorised connected components. Duplicated triangle indices do not affect order.
    ids=np.arange(n,dtype=np.int32)
    edges=np.concatenate((faces[:,:2],faces[:,1:]))
    for _ in range(24):
        a,b=ids[edges[:,0]],ids[edges[:,1]]; mask=a!=b
        if not np.any(mask):break
        np.minimum.at(ids,np.maximum(a[mask],b[mask]),np.minimum(a[mask],b[mask]))
        ids=ids[ids[ids]]
    assert np.all(ids[faces[:,0]]==ids[faces[:,1]]) and np.all(ids[faces[:,1]]==ids[faces[:,2]])
    order=ids.argsort(kind='stable'); return np.split(order,np.flatnonzero(np.diff(ids[order]))+1)

def norm(a):return a/np.maximum(1.e-9,np.linalg.norm(a,axis=-1,keepdims=True))

def srgb(col):return np.clip(np.where(col<=.0031308,12.92*col,1.055*np.maximum(col,0)**(1/2.4)-.055),0,1)
def linear(col):return np.where(col<.04045,col/12.92,((col+.055)/1.055)**2.4)
def color(code):return np.array(list(bytes.fromhex(code)),dtype='f')/255

if __name__=='__main__':
    import sys
    for nick in sys.argv[1:]:
        m=Model(Path('play/voyage/characters')/(nick+'.glb'))
        print('MODEL',m.name,m.bones, m.get(m.skin['inverseBindMatrices'])[5].reshape(4,4))
        for i,p in enumerate(m.parts):
            name=m.mats[p['material']]['name']
            if not any(t in name for t in ['Porcelain','Peach','Spark','Catchlight','Eye_Paint','Hair','InkSilk','Bamboo_Leaf','Damask']):continue
            a,f=m.attr(i);v=a['POSITION']*100; cols=srgb(a['COLOR_0'][:,:3]); joints=a['JOINTS_0']; pieces=islands(f,len(v)); print('PART',i,name,len(pieces))
            for k,idx in enumerate(pieces):
                pts=v[idx];center=pts.mean(0);x,y,z=center
                if y<123 or x<-.1: continue
                if 'Hair' in name or 'InkSilk' in name:
                    if len(idx)<144:continue
                elif 'Damask' in name or 'Bamboo_Leaf' in name:
                    if len(idx)<110:continue
                elif z<4 and 'Peach' not in name and 'Warm' not in name:continue
                print(k,len(idx),*[str(np.round(w,2)) for w in [center,pts.max(0)-pts.min(0)]],bytes(np.rint(cols[idx].mean(0)*255).astype('u1')).hex(),[m.bones[h] for h in np.unique(joints[idx,0])])
        for anim in m.doc['animations']:
            print(anim['name'],float(max(m.get(s['input']).max() for s in anim['samplers'])))

