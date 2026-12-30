"""核对实际简化后的 GLB。只读已验文件，内存中按骨骼和面片还原局部握持关系。"""
from pathlib import Path
import json, hashlib, sys, mmap, shutil, math, collections, datetime
sys.dont_write_bytecode=True
ROOT=Path(__file__).resolve().parent
sys.path[:0]=[str(ROOT),str(ROOT.parent/'模型核验')]
import 核对角色 as gl
import 握持核对 as grip

def vec(p):
    x,y,z=p
    c=grip.costume
    local=grip.atelier.V((100*x,100*z,100*y))-c.GRIP
    return (local.dot(B),local.dot(F),local.dot(c.SHAFT))
B=grip.atelier.orth(grip.costume.SHAFT,grip.atelier.X)
F=grip.costume.SHAFT.cross(B)

def constant_relative(g,nodes,index):
    clips={}
    for clip in g.doc['animations']:
        tracks=[]
        for ch in clip['channels']:
            if ch['target']['node']!=index:continue
            s=clip['samplers'][ch['sampler']]
            path=ch['target']['path']
            base=nodes[index].get(path,{'rotation':(0.,0.,0.,1.),'translation':(0.,0.,0.),'scale':(1.,1.,1.)}[path])
            assert s.get('interpolation','LINEAR') in ('LINEAR','STEP')
            values=list(g.fetch(s['output']))
            assert len(values)>0
            delta=max(min(math.dist(x,base),math.dist(tuple(-c for c in x),base)) if path=='rotation' else math.dist(x,base) for x in values)
            tracks.append({'component':path,'count':len(values),'rest_error':delta})
        clips[clip['name']]=tracks
    return clips

def shaft_drift(faces):
    # 仅对手部覆盖的 110 mm 长杆身取截面。简化后的长三角形可延伸到杆尾。
    deviations=[]
    for layer in range(-55,56):
        z=layer*.1
        contour=[]
        for tri,low,high in faces:
            if low[2]>z or high[2]<z:continue
            for i in range(3):
                a,b=tri[i-1],tri[i]
                if (a[2]<z)==(b[2]<z):continue
                t=(z-a[2])/(b[2]-a[2]);contour.append(tuple(v+(w-v)*t for v,w in zip(a,b)))
        assert len(contour)>=18
        for u,v in grip.planes:
            actual=max(q[0]*u+q[1]*v for q in contour)
            deviations.append(10*(actual-grip.radius(z)))
    return {'samples':len(deviations),'min_mm':min(deviations),'max_mm':max(deviations),'absolute_max_mm':max(map(abs,deviations))}

def add(a,b,t):return (a[0]+b[0]*t,a[1]+b[1]*t,a[2]+b[2]*t)
def clamp(x):return min(1.,max(0.,x))
def segment(a,b,c,d):
    # 线段间最近点。平行与端部按区间重新投影。
    sub,dot=grip.sub,grip.dot
    u,v,w=sub(b,a),sub(d,c),sub(a,c)
    uu,vv,uv,uw,vw=dot(u,u),dot(v,v),dot(u,v),dot(u,w),dot(v,w)
    assert uu>1e-19 and vv>1e-19
    det=uu*vv-uv*uv
    s=clamp((uv*vw-vv*uw)/det) if det>1e-14*uu*vv else 0.
    t=clamp((uv*s+vw)/vv);s=clamp((uv*t-uw)/uu)
    return math.dist(add(a,u,s),add(c,v,t))

def point_face(p,tri):
    sub,dot,cross=grip.sub,grip.dot,grip.cross
    a,b,c=tri;n=cross(sub(b,a),sub(c,a));n2=dot(n,n)
    if n2<1e-21:return float('inf')
    for k in range(3):
        if dot(cross(sub(tri[k],tri[k-1]),sub(p,tri[k-1])),n)<-1.e-12:return float('inf')
    return abs(dot(n,sub(p,a)))/math.sqrt(n2)

def clearance(a,b):
    if grip.overlap(a,b)>0:return 0.
    best=10.
    for tri,lo,hi in a:
        for face,l,h in b:
            if hi[0]+best<l[0] or hi[1]+best<l[1] or hi[2]+best<l[2] or h[0]+best<lo[0] or h[1]+best<lo[1] or h[2]+best<lo[2]:continue
            for i in range(3):
                best=min(best,point_face(tri[i],face),point_face(face[i],tri))
                for j in range(3):best=min(best,segment(tri[i-1],tri[i],face[j-1],face[j]))
    return round(best*10,5)

def check(g):
    nodes=g.doc['nodes']
    bones=g.doc['skins'][0]['joints']
    names=[nodes[i]['name'] for i in bones]
    hand,spear=names.index('hand.L'),names.index('spear')
    assert bones[spear] in nodes[bones[hand]]['children']
    clip=constant_relative(g,nodes,bones[spear])
    tris={'hand':[],'shaft':[],'trim':[]}
    points={'hand':set(),'shaft':set(),'trim':set()}
    mixed=0
    for p in g.doc['meshes'][0]['primitives']:
        attrs=p['attributes']
        keep={}
        for i,(v,js,ws) in enumerate(zip(*(g.fetch(attrs[key]) for key in ('POSITION','JOINTS_0','WEIGHTS_0')),strict=True)):
            if not (hand in js or spear in js):continue
            sw=sum(w for j,w in zip(js,ws) if j==spear)
            hw=sum(w for j,w in zip(js,ws) if j==hand)
            if max(sw,hw)<1e-6:continue
            local=vec(v)
            if max(sw,hw)<.9999 and abs(local[2])<5.5 and math.hypot(*local[:2])<3.8:mixed+=1
            keep[i]=(local,'hand' if hw>sw else 'prop')
        if not keep:continue
        stream=(i for i, in g.fetch(p['indices']))
        for face in zip(stream,stream,stream,strict=True):
            if not all(i in keep for i in face):continue
            tags={keep[i][1] for i in face}
            assert len(tags)==1
            tri=[keep[i][0] for i in face]
            if min(q[2] for q in tri)>6.5 or max(q[2] for q in tri)<-7.:continue
            typ='hand' if 'hand' in tags else ('shaft' if max(q[2] for q in tri)-min(q[2] for q in tri)>16. else 'trim')
            points[typ].update(tri)
            tris[typ].extend(grip.triangles([(0,1,2)],tri))
    assert points['hand'] and points['shaft'] and points['trim']
    assert min(p[2] for p in points['shaft'])<-12.9 and max(p[2] for p in points['shaft'])>9.9
    drift=shaft_drift(tris['shaft']);radius_error=drift['absolute_max_mm']
    hh=tris['hand']
    hits={part:grip.overlap(hh,tris[part]) for part in ('shaft','trim')}
    exact={part:clearance(hh,tris[part]) for part in ('shaft','trim')}
    contact=[t[0] for t in hh if min(math.hypot(*q[:2]) for q in t[0])<2.7]
    assert contact
    lo=-1.4
    hi=.6
    for _ in range(18):
        mid=(lo+hi)/2
        if any(grip.collision(t,mid) for t in contact):hi=mid
        else:lo=mid
    first=next(t[0] for t in hh if grip.collision(t[0],hi+.001))
    bad=sum(grip.collision(t[0],-.0001) for t in hh)
    inside=sum(grip.gap(p)<-.0001 for p in points['hand'])
    guard=max([v['rest_error'] for x in clip.values() for v in x],default=0.)
    result={'unique_vertices':{k:len(v) for k,v in points.items()},'triangles':{k:len(v) for k,v in tris.items()},'intersections':hits,'section_drift':drift,'mesh_distance_mm':exact,'hand_inside':inside,'hand_triangles_inside':bad,'closest_approx_mm':round(lo*10,5),'contact_local_cm':first,'multi_weight_near_grip':mixed,'prop_tracks':clip,'max_relative_change':guard}
    result['passed']=bool(inside==bad==sum(hits.values())==0 and mixed==0 and min(exact.values())>.02 and radius_error<.05 and .05<lo*10<1.1 and guard<.00001)
    return result

def main():
    if not __debug__:raise RuntimeError('请保留断言')
    src=ROOT/'hawthorn-1227'/'studio'/'cast'/'tanghulu_winter.glb'
    assert src.resolve().is_relative_to(ROOT)
    proof=json.loads((ROOT/'tanghulu_winter-核验.json').read_text('utf-8'))['sha256']
    with src.open('rb') as f,mmap.mmap(f.fileno(),0,access=mmap.ACCESS_READ) as data:
        assert hashlib.sha256(data).hexdigest()==proof
        report=check(gl.Binary(data))
    report.update(sha256=proof,when=datetime.datetime.now().astimezone().isoformat(timespec='seconds'),scope='读取简化后的 GLB 局部三角面。按实有杆身与装饰检查边穿面，对实际局部三角面计算点面、边边最小距离，并以手部范围内的111层截面、18个方向核对杆身尺寸与间隙。核查握持骨的父子关系和相对动画，不代替屏幕逐帧观察。')
    print({k:v for k,v in report.items() if k not in ('contact_local_cm','prop_tracks','scope','sha256')})
    d=shutil.disk_usage(ROOT)
    assert ROOT.drive.upper()=='E:' and d.free-max(d.total*.15,50*2**30)>64*2**20
    out=ROOT/('握持导出-'+proof[:12]+'.json')
    assert out.resolve().parent==ROOT and not out.is_symlink()
    out.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    if not report['passed']:raise SystemExit(1)
if __name__=='__main__':main()
