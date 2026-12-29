"""从成品三角形交叉检查装配。这里没有光栅化、灯光求值或 GPU 结论。"""
import importlib.util,sys,re,json
from pathlib import Path
from functools import lru_cache
from collections import Counter
import numpy as np
spec=importlib.util.spec_from_file_location('field_check',Path(__file__).with_name('37_geometry_check.py'))
util=importlib.util.module_from_spec(spec)
sys.modules[spec.name]=util
spec.loader.exec_module(util)
ROOT=util.ROOT
data=util.data
catalog=util.catalog('catalog')
district=data('district')
items=data('layout')['objects']
walk=data('walk')
errors=[]
counts=Counter()
worst={}

def check(kind,value,max_allowed,where):
    counts[kind]+=1
    v=float(value)
    if kind not in worst or v>worst[kind]['value']:
        worst[kind]={'value':round(v,7),'at':where,'limit':max_allowed}
    if v>max_allowed or not np.isfinite(v):
        errors.append([kind,where,round(v,7)])

@lru_cache(None)
def triangles(key,lod=0):
    p,_,_,_,ix=util.form(key,lod)
    return p[ix].astype(float)

class Cross:
    def __init__(self,faces):
        self.tri=faces
        self.lo=faces.min(1)-.00003
        self.hi=faces.max(1)+.00003
        self.xyz_min=self.lo.min(0)
        self.xyz_max=self.hi.max(0)
    def probe(self,p,axis=1,margin=.46):
        """沿一根坐标轴做双向直线相交。返回相交处与起点的有向距离。"""
        u=(axis+1)%3
        v=(axis+2)%3
        hit=(self.lo[:,u]<=p[u])&(self.hi[:,u]>=p[u])&(self.lo[:,v]<=p[v])&(self.hi[:,v]>=p[v])
        hit&=(self.lo[:,axis]<=p[axis]+margin)&(self.hi[:,axis]>=p[axis]-margin)
        f=self.tri[hit]
        a=f[:,0]
        e=f[:,1]-a
        t=f[:,2]-a
        det=e[:,u]*t[:,v]-e[:,v]*t[:,u]
        ok=abs(det)>1e-10
        det,a,e,t=det[ok],a[ok],e[ok],t[ok]
        d=np.asarray(p)-a
        s=(d[:,u]*t[:,v]-d[:,v]*t[:,u])/det
        r=(e[:,u]*d[:,v]-e[:,v]*d[:,u])/det
        ok=(s>=-.0002)&(r>=-.0002)&(s+r<=1.0002)
        y=a[:,axis]+e[:,axis]*s+t[:,axis]*r-p[axis]
        return y[ok&(abs(y)<margin)]
    def distance(self,p,axis=1,margin=.46):
        return min(abs(self.probe(p,axis,margin)),default=999.)

def ref(key,anchor):
    return np.array(catalog[key]['lods'][0]['anchors'][anchor][0])

def aperture(key,lod):
    # 开口（含内圈压条）每格 8 毫米级，逐三角做二维重心测试。
    u=(np.arange(216)+.5)*1.72/216-.86
    v=(np.arange(202)+.5)*1.62/202+.11
    mask=np.zeros((len(v),len(u)),dtype=bool)
    for tri in triangles(key,lod):
        t=tri[:,:2]
        x0,y0=t.min(0)
        x1,y1=t.max(0)
        i,j=np.searchsorted(u,[x0,x1])
        m,n=np.searchsorted(v,[y0,y1])
        if i==j or m==n:continue
        a=t[0]
        b=t[1]-a
        c=t[2]-a
        det=b[0]*c[1]-b[1]*c[0]
        if abs(det)<1e-10:continue
        x=u[None,i:j]-a[0]
        y=v[m:n,None]-a[1]
        s=(x*c[1]-y*c[0])/det
        r=(b[0]*y-b[1]*x)/det
        mask[m:n,i:j]|=(s>=0)&(r>=0)&(s+r<=1)
    return round(1-float(mask.mean()),6)

def color_ratio(a,b):
    def lum(rgb):
        q=np.array([int(rgb[i:i+2],16)/255 for i in (0,2,4)])
        return float(np.dot(np.where(q<.04045,q/12.92,((q+.055)/1.055)**2.4),[.2126,.7152,.0722]))
    hi,lo=sorted([lum(a),lum(b)],reverse=True)
    return round((hi+.05)/(lo+.05),3)

def check_colors():
    result={}
    for key,pairs in [
        ('hud',[('IVORY','DARK'),('GOLD','DARK'),('GOLD','GREEN'),('RED','PAPER'),('GREEN','PAPER'),('IVORY','GREEN'),('INK_COLOR','PAPER')]),
        ('atlas',[('INK','IVORY'),('CINNABAR','IVORY'),('BLUE','IVORY')])]:
        source=(ROOT/'project'/'demo'/('37_'+key+'.gd')).read_text('utf8')
        colors=dict(re.findall(r'const (\w+)\s*:=\s*Color\("([0-9a-f]{6})"\)',source))
        for a,b in pairs:
            ratio=color_ratio(colors[a],colors[b])
            result[key+'.'+a+'/'+b]=ratio
            if ratio<4.5:errors.append(['文字色比',a+'/'+b,ratio])
    return result

def run():
    ground=Cross(np.array([t[:3] for t in walk['triangles']]))
    env={}
    feet={}
    lamp_posts=[]
    for k,o,a,s,_ in items:
        if k.startswith(('hall','landing')) or k in ('entry','gallery'):
            env[k]=(np.array(o),Cross(util.rotate(triangles(k)*s,a)))
        if k.startswith('plinth'):
            feet[tuple(o)]=(k,np.array(s))
        if k=='stand':lamp_posts.append(util.rotate(ref(k,'lamp')*s,a)+o)
    lamp_posts=np.array(lamp_posts)
    def block(p):
        x,y,z=p
        return 'hall'+str(min(range(12),key=lambda i:
            max(0,abs(x-district['houses'][i][1])-district['houses'][i][3]*.5)**2+
            max(0,abs(z-district['houses'][i][2])-district['houses'][i][4]*.5)**2))
    def support(p):
        # 高桥和牌楼均伸入楼檐。由包围范围筛选，再按三角形实际交点归属。
        pad=np.array([.0001,.46,.0001])
        test=[(mesh.distance(p-at),k) for k,(at,mesh) in env.items()
              if np.all(p-at>=mesh.xyz_min-pad) and np.all(p-at<=mesh.xyz_max+pad)]
        return min(test,default=(999.,'无承托'))
    for k,o,a,s,_ in items:
        p=np.array(o)
        if k.startswith('post'):
            same=[v for v in feet if abs(v[0]-p[0])<.0001 and abs(v[2]-p[2])<.0001 and -.6<v[1]-p[1]<0]
            if len(same)!=1:
                errors.append(['柱下缺础',k,o])
                continue
            center=same[0]
            base,scale=feet[center]
            top=center+scale*[0,triangles(base)[:,:,1].max(),0]
            lower=p+np.array(s)*[0,triangles(k)[:,:,1].min(),0]
            check('柱与石础',np.linalg.norm(top-lower),.00031,o)
            check('石础与地坪',ground.distance(center),.001,o)
        if k.startswith('pan'):
            for end,limit in [('tile_seat',.019),('lap',.022)]:
                pt=p+util.rotate(ref(k,end)*s,a)
                err,name=support(pt)
                check('瓦座' if end=='tile_seat' else '瓦搭',err,limit,[name,o])
        if k=='lamp':
            hook=p+ref(k,'hook')*s
            near=np.linalg.norm(lamp_posts-hook,axis=1).min()
            if near<.001:
                check('路灯挂点',near,.00022,o)
            else:
                err,name=support(hook)
                check('吊灯与铜钩',err,.062,[name,o])
        if k.startswith('screen'):
            at,mesh=env[block(p)]
            sill=p-at
            head=sill+[0,triangles(k)[:,:,1].max(),0]
            check('透窗槛下',mesh.distance(sill),.016,o)
            check('透窗上沿',mesh.distance(head),.036,o)
            axis=2 if abs(np.cos(a))>.5 else 0
            for y in (.24,.92,1.331):
                # 三根探针排除楼体把窗孔遮满的情况，窗格自身另行抽样。
                pt=sill+[0,y,0]
                check('透窗后无整墙',float(len(mesh.probe(pt,axis,.21))),0,o)
    for o in district['family']:
        p=np.array(o)
        err,name=support(p+ref('lamp','hook'))
        check('家灯与铜钩',err,.012,[name,o])
    for d in district['doors']:
        p=np.array(d['p'])
        at,mesh=env[block(p)]
        key='pivot'+str(d['style'])
        for side in (-1,1):
            x=p+util.rotate(np.array([1.57*side,0,0]),d['angle'])
            check('转轴下端',ground.distance(x),.001,d['id'])
            for lod in range(3):
                y=x+[0,triangles(key,lod)[:,:,1].max(),0]
                check('转轴上端',mesh.distance(y-at),.023,[d['id'],lod])
    holes={catalog[k]['title']:[aperture(k,l) for l in range(3)] for k in catalog if k.startswith('screen')}
    if min(min(row) for row in holes.values())<.32 or max(max(row) for row in holes.values())>.94:
        errors.append('透格率异常')
    colors=check_colors()
    report={'test':'导出几何之挂点与相邻实体表面最近距离，米。窗后无遮挡按交点数。未真绘。',
        'checks':dict(counts),'highest':worst,'screen_samples_per_lod':216*202,
        'projected_clear_ratio_by_lod':holes,'contrast_opaque_pairs':colors,'errors':errors}
    util.write_json(ROOT/'proof'/'37_assembly.json',report)
    print('37 构件核对',sum(counts.values()),'次，实际门枢',counts['转轴下端'],'，檐瓦',counts['瓦座'],'片，家灯',counts['家灯与铜钩'])
    print('37 雕窗透空（高档）', {k:v[0] for k,v in holes.items()})
    print('37 不透明字色配对',len(colors),'组，最低比值',min(colors.values()),'。不含画面、字形与透明底板。')
    print('37 装配问题',len(errors),errors[:6])
    return int(bool(errors))

if __name__=='__main__':sys.exit(run())
