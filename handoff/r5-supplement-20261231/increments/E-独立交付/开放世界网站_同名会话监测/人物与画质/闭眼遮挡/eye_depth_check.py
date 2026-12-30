"""按游戏用 GLB 的真实三角面复核眼部深度，单位毫米。只读原件及成员候选。"""
from pathlib import Path
import sys,json,math,hashlib,collections,mmap,datetime
HERE=Path(__file__).resolve().parent
B=Path('E:/AI总控中心/项目/独立交付/开放世界网站_同名会话监测/人物与画质')
sys.path.insert(0,str(B/'模型核验'))
import 核对角色 as gl

def digest(path):
    with path.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def records(model,p):
    a=p['attributes'];names=[model.doc['nodes'][j]['name'] for j in model.doc['skins'][0]['joints']]
    for pos,joints,w in zip(*(model.fetch(a[k]) for k in ('POSITION','JOINTS_0','WEIGHTS_0')),strict=True):
        assert abs(sum(w)-1.)<.0001 and min(w)>=0
        yield tuple(q*1000. for q in pos),dict((names[i],val) for i,val in zip(joints,w) if val>1e-7)

def triangles(model,p):
    it=iter(model.fetch(p['indices']))
    yield from ((a[0],b[0],c[0]) for a,b,c in zip(it,it,it,strict=True))

class Face:
    def __init__(self):
        self.grid=collections.defaultdict(list);self.count=0
    def add(self,points):
        (x,y,z),(x1,y1,z1),(x2,y2,z2)=points
        dx1,dy1,dz1=x1-x,y1-y,z1-z;dx2,dy2,dz2=x2-x,y2-y,z2-z
        det=dx1*dy2-dx2*dy1
        if abs(det)<1e-8:return
        self.count+=1
        for i in range(math.floor(min(x,x1,x2)/3),math.floor(max(x,x1,x2)/3)+1):
            for j in range(math.floor(min(y,y1,y2)/3),math.floor(max(y,y1,y2)/3)+1):
                self.grid[i,j].append((x,y,z,dx1,dy1,dz1,dx2,dy2,dz2,1./det))
    def depth(self,px,py):
        best=-math.inf
        for x,y,z,dx1,dy1,dz1,dx2,dy2,dz2,inverse in self.grid.get((math.floor(px/3),math.floor(py/3)),()):
            u=((px-x)*dy2-(py-y)*dx2)*inverse
            if u< -1e-6 or u>1.000001:continue
            v=((py-y)*dx1-(px-x)*dy1)*inverse
            if v< -1e-6 or u+v>1.000001:continue
            best=max(best,z+u*dz1+v*dz2)
        if not math.isfinite(best):raise ValueError(('眼部投影越出面部',px,py))
        return best

def geometry(model):
    d=model.doc;face=Face();eyes=[];centers=[]
    for pr in d['meshes'][0]['primitives']:
        mat=d['materials'][pr['material']]['name']
        if mat not in ('02_Peach','06_PorcelainInk','08_IrisLight'):continue
        pts=list(records(model,pr))
        if mat=='02_Peach':
            for tri in triangles(model,pr):
                records3=[pts[i] for i in tri]
                if not all(set(w)=={'head'} and xyz[2]>30 for xyz,w in records3):continue
                if max(pt[0][1] for pt in records3)<1430 or min(pt[0][1] for pt in records3)>1490:continue
                face.add([v[0] for v in records3])
        else:
            indexed={}
            for i,((x,y,z),w) in enumerate(pts):
                if 'lidMask' not in w:continue
                assert set(w)-{'head','lidMask','iris.L','iris.R'}==set() and len(w)==2
                iris=w.get('iris.L',0)+w.get('iris.R',0)
                label='white' if iris==0 else ('glint' if mat=='08_IrisLight' else 'colored')
                entry=(label,x,y,z,w['lidMask'],iris)
                eyes.append(entry);indexed[i]=entry
            for tri in triangles(model,pr):
                if not all(i in indexed for i in tri):continue
                pts3=[indexed[i] for i in tri]
                assert len(set(p[0] for p in pts3))==1
                centers.append((pts3[0][0],*(sum(p[j] for p in pts3)/3 for j in range(1,6))))
    assert len(eyes)>1800 and len(centers)>3000 and face.count>300
    return face,eyes,centers

def clips(g):
    d=g.doc;ans={}
    for ani in d['animations']:
        routes={}
        for ch in ani['channels']:
            target=ch['target'];node=d['nodes'][target['node']];name=node['name']
            if target['path']!='translation' or name not in gl.FACE:continue
            s=ani['samplers'][ch['sampler']]
            times=[v[0] for v in g.fetch(s['input'])]
            raw=[tuple(1000.*(x-y) for x,y in zip(q,node['translation'])) for q in g.fetch(s['output'])]
            assert len(times)==len(raw)
            routes[name]=(times,raw)
        times,mask=routes['lidMask'];i=min(range(len(times)),key=lambda j:mask[j][2])
        assert 52.99< -mask[i][2]<53.01 and max(abs(mask[i][k]) for k in (0,1))<.001
        values={}
        for n in ('iris.L','iris.R','lipUp','lipDown'):
            t,arr=routes[n]
            assert all(a<b for a,b in zip(t,t[1:]))
            def at(moment):
                if moment<=t[0]:return arr[0]
                if moment>=t[-1]:return arr[-1]
                hi=next(idx for idx,when in enumerate(t) if when>=moment)
                f=(moment-t[hi-1])/(t[hi]-t[hi-1])
                return [a*(1.-f)+b*f for a,b in zip(arr[hi-1],arr[hi])]
            values[n]=dict(closed=at(times[i]),peak=[max(abs(a[k]) for a in arr) for k in range(3)])
        ans[ani['name']]=dict(time=times[i],mask=mask[i],values=values)
    assert set(ans)=={'greet','idle-loop'}
    return ans

def assess(face,points,drop,deltas):
    data=[]
    for dx,dy in deltas:
        sums=collections.defaultdict(list)
        for name,x,y,z,w,follow in points:
            distance=z-w*drop-face.depth(x+dx*follow,y+dy*follow)
            sums[name].append(distance)
        data.append(dict(x=dx,y=dy,parts={k:dict(count=len(v),front=sum(a>.01 for a in v),min_mm=min(v),max_mm=max(v)) for k,v in sums.items()}))
    return data

def actor(item):
    p=B/item['model'];assert p.is_file() and p.resolve().is_relative_to(B) and digest(p)==item['sha256']
    with p.open('rb') as f,mmap.mmap(f.fileno(),0,access=mmap.ACCESS_READ) as source:
        g=gl.Binary(source);face,points,centers=geometry(g);animations=clips(g)
    assert max(abs(d) for a in animations.values() for n in ('iris.L','iris.R') for d in a['values'][n]['closed'])<.003
    drop=min(-anim['mask'][2] for anim in animations.values())
    deltas=[(dx,dy) for dx in (0.,-1.9,1.9) for dy in (0.,-1.2,1.2)]
    result=dict(sha256=item['sha256'],triangles=face.count,animation=animations)
    for label,pts in [('vertices',points),('centroids',centers)]:
        result[label]={'open':assess(face,pts,0.,[(0.,0.)])[0],'closed':assess(face,pts,drop,deltas),'half':assess(face,pts,drop*.5,[(0.,0.)])[0]}
    return result

def selftest():
    a=Face()
    for height in (7.,-3.):
        a.add([(-2.,0.,height),(2.,0.,height+2.),(-2.,4.,height+4.)])
    assert abs(a.depth(-1,1)-8.5)<1e-8 and abs(a.depth(-2,4)-11)<1e-8
    try:a.depth(2.,4.)
    except ValueError:pass
    else:raise AssertionError('越界应被拒绝')
    checks=assess(a,[('colored',-1.,1.,8.7,.1,.9)],1.,[(0.,0.),(1.,0.)])
    assert [r['parts']['colored']['front'] for r in checks]==[1,0]

def main():
    selftest()
    entries=json.loads((B/'人物验收数据.json').read_text('utf8'))['rows'][-2:]
    assert [x['key'] for x in entries]==['tanghulu_winter','tanghulu_spring']
    result={row['key']:actor(row) for row in entries}
    for name,r in result.items():
        for kind in ('vertices','centroids'):
            z=r[kind]['closed']
            print(name,kind,r['triangles'],[(k,z[0]['parts'][k]['count'],z[0]['parts'][k]['front'],max(q['parts'][k]['front'] for q in z),round(max(q['parts'][k]['max_mm'] for q in z),4)) for k in z[0]['parts']])
    return result

if __name__=='__main__':main()
