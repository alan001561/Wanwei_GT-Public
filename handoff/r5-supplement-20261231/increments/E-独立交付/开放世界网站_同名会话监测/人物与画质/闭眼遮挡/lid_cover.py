"""对实物 GLB 的闭眼关键帧，比较基础面部和加入眼睑几何后的正交遮挡。"""
from watch46 import BASE,TMP,read,guard,resource,now
from eye_depth_check import digest,gl,records,triangles,Face,geometry,clips
import math,collections,json,mmap,sys

LIDS={'lidRise','lidFall','lidDepth'}
LOOKS=[(0.,0.),(-1.9,1.2),(1.9,1.2),(-1.9,-1.2),(1.9,-1.2)]

def actual(g,clip):
    d=g.doc;nodes=d['nodes'];head,=[n for n in nodes if n.get('name')=='head']
    anim,=[a for a in d['animations'] if a['name']==clip]
    frame=1.75 if clip=='idle-loop' else .75
    pos={}
    for cr in anim['channels']:
        idx=cr['target']['node'];node=nodes[idx];key=node['name']
        if key not in LIDS|{'lidMask','iris.L','iris.R'}:continue
        assert idx in head['children'] and not node.get('rotation') and not head.get('rotation')
        sample=anim['samplers'][cr['sampler']]
        route=[(t[0],v) for t,v in zip(g.fetch(sample['input']),g.fetch(sample['output']),strict=True)]
        mode=sample.get('interpolation','LINEAR')
        assert route and mode in ('LINEAR','STEP')
        values=[v for t,v in route if abs(t-frame)<.00001]
        if not values:
            if frame<route[0][0]:values=[route[0][1]]
            elif frame>route[-1][0]:values=[route[-1][1]]
            else:
                (a,lo),(b,hi)=next((l,r) for l,r in zip(route,route[1:]) if l[0]<frame<r[0])
                values=[lo if mode=='STEP' else tuple(q+(p-q)*(frame-a)/(b-a) for q,p in zip(lo,hi,strict=True))]
        if cr['target']['path']=='translation':
            v,=values;pos[key]=tuple(1000*(p-q) for p,q in zip(v,node['translation'],strict=True))
        elif cr['target']['path']=='rotation':
            assert all(sum(abs(u) for u in q[:3])<.00001 for q in values)
        elif cr['target']['path']=='scale':
            assert all(max(abs(u-1.) for u in q)<.00001 for q in values)
    assert set(pos)==LIDS|{'lidMask','iris.L','iris.R'} and abs(pos['lidMask'][2]+53)<.001
    assert max(abs(t) for n in ['iris.L','iris.R'] for t in pos[n])<.001
    return pos

def geometry_at(g,pose):
    result=collections.defaultdict(list)
    for pr in g.doc['meshes'][0]['primitives']:
        mat=g.doc['materials'][pr['material']]['name']
        if mat not in ('02_Peach','06_PorcelainInk'):continue
        pts={}
        for i,(xyz,weights) in enumerate(records(g,pr)):
            if xyz[2]<20 or not 1390<xyz[1]<1525:continue
            labels=set(weights)
            if not labels<=(LIDS|{'head'}):continue
            p=tuple(x+sum(pose[k][j]*a for k,a in weights.items() if k!='head') for j,x in enumerate(xyz))
            pts[i]=(p,bool(labels&LIDS))
        for abc in triangles(g,pr):
            if not all(i in pts for i in abc):continue
            tri=[pts[i] for i in abc]
            label='eyelid' if any(z[1] for z in tri) else ('face' if mat=='02_Peach' else 'ink')
            result[label].append([z[0] for z in tri])
    assert len(result['eyelid'])>600 and len(result['face'])>500
    return result

def project(raw,points,theta,pose):
    cs=math.cos(math.radians(theta));sn=math.sin(math.radians(theta))
    def turn(x,y,z):return x*cs-z*sn,y,x*sn+z*cs
    surface=Face()
    for tri in raw['face']:surface.add([turn(*q) for q in tri])
    data=[]
    for dx,dy in LOOKS:
        prev=[];c=collections.Counter();unknown=collections.Counter()
        for group,pts in points.items():
            for name,x,y,z,w,follow in pts:
                u,v,d=turn(x+dx*follow+w*pose['lidMask'][0],y+dy*follow+w*pose['lidMask'][1],z+w*pose['lidMask'][2])
                try:gap=d-surface.depth(u,v)
                except ValueError:unknown[group]+=1;continue
                if gap>.01:
                    prev.append((u,v,d,group,name,gap))
                    c[group]+=1
        data.append(dict(dx=dx,dy=dy,gaps=prev,base=dict(c),uncovered=dict(unknown)))
    for label in ('ink','eyelid'):
        for tri in raw[label]:surface.add([turn(*q) for q in tri])
    for d in data:
        vis=collections.Counter();by=collections.Counter();m=0.;location=None
        for u,v,z,k,label,gap in d.pop('gaps'):
            remaining=z-surface.depth(u,v)
            assert remaining<=gap+1e-6
            if remaining>.01:
                vis[k]+=1;by[label]+=1
                if remaining>m:m=remaining;location=[u,v]
        d.update(front=dict(vis),parts=dict(by),peak=m,projected_sample=location)
    return data

def check(row,clip,angles):
    p=BASE/row['model'];assert digest(p)==row['sha256'] and p.resolve().is_relative_to(BASE)
    with p.open('rb') as f,mmap.mmap(f.fileno(),0,access=mmap.ACCESS_READ) as src:
        g=gl.Binary(src);_,pts,centers=geometry(g);pose=actual(g,clip);raw=geometry_at(g,pose)
    js={}
    for theta in angles:
        rr=project(raw,{'vert':pts,'center':centers},theta,pose);js[str(theta)]=rr
        assert not rr[0]['front'],(theta,rr[0])
        if theta==0:
            assert rr[1]['base']==dict(vert=86,center=159)
        print(row['key'],clip,theta,len(raw['eyelid']),[(sum(z['base'].values()),sum(z['front'].values()),round(z['peak'],4),sum(z['uncovered'].values())) for z in rr],flush=True)
    return dict(key=row['key'],hash=row['sha256'],triangles={k:len(v) for k,v in raw.items()},pose=pose,angles=js,clip=clip,vertices=len(pts),centroids=len(centers))

def run(option):
    guard();v=read(BASE/'人物验收数据.json')['rows'][-2:];assert [x['key'] for x in v]==['tanghulu_winter','tanghulu_spring']
    for row in v:
        for clip in ('greet','idle-loop'):
            dest=TMP/('眼睑遮挡-'+row['key']+'-'+clip+'.json')
            if option=='--save' and dest.exists():
                r=read(dest);assert r['hash']==row['sha256'] and r['script']==digest(TMP/'lid_cover.py')
                print('已核',dest.name);continue
            if resource.memory()[1]<1024*2**20 or resource.memory()[2]<1300*2**20:
                print('内存余量不足，暂缓局部复核');return
            ans=check(row,clip,[0] if option=='--try' else [0,-30,30])
            if option=='--try':return
            assert dest.resolve().parent==TMP and not dest.is_symlink()
            ans.update(script=digest(TMP/'lid_cover.py'),projector=digest(TMP/'eye_depth_check.py'),time=now())
            with dest.open('x',encoding='utf8') as f:json.dump(ans,f,ensure_ascii=False,indent=1)
if __name__=='__main__':
    assert sys.argv[1:] in (['--try'],['--save'])
    run(sys.argv[1])
