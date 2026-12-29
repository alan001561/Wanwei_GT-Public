"""逐道找夹取接触面，保留筷身长度和直径。按烹法增编备料与刀下切件。"""
from kitchen import *

def load_mesh(name,key):
    meta=json.loads((ART/(name+'.json')).read_text('utf-8'))[key]
    with (ART/(name+'.bin')).open('rb') as fd:
        fd.seek(meta['at'])
        raw=zlib.decompress(fd.read(meta['size']))
    parts=[];off=0
    for _,n,ni,_ in meta['s']:
        v,_,_,f,off=load_part(raw,off,n,ni)
        parts.append(v[f])
    return np.concatenate(parts).astype(float),meta

def line_cut(triangles,point,u):
    # 从夹取层两边平行于筷尖连线发射，三角面投影上的重心坐标同时给出入点与出点。
    axis=np.cross(u,[0,1,0])
    a=triangles[:,0]-point
    b=triangles[:,1]-point-a
    c=triangles[:,2]-point-a
    az,bz,cz=(p@axis for p in (a,b,c))
    det=b[:,1]*cz-c[:,1]*bz
    ok=abs(det)>1e-12
    det[~ok]=1.
    s=(-a[:,1]*cz+az*c[:,1])/det
    t=(a[:,1]*bz-az*b[:,1])/det
    use=ok & (s>=-1.e-8) & (t>=-1.e-8) & (s+t<=1.00000001)
    if use.sum()<2:return
    hits=(a[use]+b[use]*s[use,None]+c[use]*t[use,None])@u
    return np.array([hits.min(),hits.max()])

def closest(tris,q):
    # 投影若在三角形外，则取三条有界边中的最近点。
    a,b,c=tris.transpose(1,0,2)
    normal=np.cross(b-a,c-a)
    l2=np.sum(normal**2,axis=1)
    normal=normal/np.sqrt(np.maximum(l2,1.e-30))[:,None]
    inner=(l2>1.e-22)
    best=100.
    for x,y in [(a,b),(b,c),(c,a)]:
        d=y-x
        inner &= (np.sum(np.cross(d,q-x)*normal,axis=1)>=-1.e-15)
        k=(np.sum((q-x)*d,axis=1)/np.maximum(1.e-30,np.sum(d*d,axis=1))).clip(0,1)
        best=min(best,np.min(np.linalg.norm(q-x-k[:,None]*d,axis=1)))
    if inner.any():
        best=min(best,np.min(abs(np.sum(normal[inner]*(q-a[inner]),axis=1))))
    return float(best)

def fit(i,high,low,hint):
    options=[]
    # 试六个朝向和靠近原夹点的若干层。保持原味菜的形状，从现有表面找两侧落点。
    hmax=min(float(t[:,:,1].max()) for t in (high,low))
    hmin=max(float(t[:,:,1].min()) for t in (high,low))
    for theta in [0,-.41,.41,-.86,.86,pi*.5]:
        u=np.array(rot((1,0,0),theta))
        side=np.cross(u,[0.,1.,0.])
        for off in [0,.004,-.004,.009,-.009]:
            heights=[hint[1],hmax-.0025,hmax-.0058,hmax-.0085,hmax-.012,(hmin+hmax)*.5]
            for h in heights:
                if h<=hmin:continue
                p=hint+side*off;p[1]=h
                a=line_cut(high,p,u)
                if a is None:continue
                b=line_cut(low,p,u)
                if b is None:continue
                delta=np.max(abs(a-b))
                width=(a[1]-a[0]+b[1]-b[0])*.5
                mid=p+u*(a.mean()+b.mean())*.5
                if not .004<width<.069:continue
                score=delta*5.+np.linalg.norm(mid-hint)*.158+abs(width-.024)*.052+abs(theta)*.00027
                options.append((score,mid,theta,width*.5+.00205,u))
    assert options,i
    # 最终筛选看两档真实三角面到筷尖圆周的最近距离，避免稀疏顶点造成的假脱离。
    best=None
    for score,mid,theta,r,u in sorted(options,key=lambda q:q[0])[:10]:
        errors=[]
        for tri in [high,low]:
            for sign in (-1,1):
                pt=mid+sign*(r-.00214)*u
                errors.append(closest(tri,pt))
        loss=max(errors)+score*.17
        if best is None or loss<best[0]:
            best=(loss,mid,theta,r)
    return best[1:]

def sticks(width,low):
    m=Mesh()
    for sign in [-1,1]:
        p=(width*sign,0,0)
        q=((width*.39+.010)*sign,.163,0)
        r=((.015+width*.31)*sign,.267,0)
        m.tube([p,q,r],[.0022,.0041,.0048],'wood','ba8150',6 if low else 10)
        m.tube([mix(q,r,.65),r],.0051,'ink','893122',7)
        for u in (.71,.81,.93):m.hoop(mix(q,r,u),.0051,.00068,'gold','deb566',10,4)
        m.socket('45_left' if sign<0 else '45_right',p)
    m.socket('45_grip',(0,.186,0))
    return m

def prep(i,cut):
    m=Mesh()
    if i==1:
        if cut:
            for k in range(5):
                dumpling(m,((k%3)*.08-.074,.001,(k//3)*.049),k*.21,True)
        else:
            for n in range(4):
                p=(n*.051-.052,.002+n*.002,.017)
                m.lathe(p,[(0,-.001),(.038,-.001),(.039,.001),(0,.001)],'grain','ffe5b0',16)
                m.ovoid(shift(p,y=.006),(.014,.009,.012),'meat','d98356',8,5)
    elif i==2:
        if cut:
            for n in range(5):
                shrimp(m,((n%3-1)*.044,.007,(n//3)*.045),n,True)
            for n in range(16):ringlet(m,polar(.062,n*2.4,.007),n,True)
        else:
            for n in range(3):
                t=(-.047+n*.068,.012,.001)
                m.tube([shift(t,x=.026*k,y=.008*sin(k)) for k in range(3)],
                        [.016,.012,.007],'skin','f8844e',7)
                fan(m,shift(t,x=.055),(.011,.026),1.54,'d54826',False,0.,'meat')
    elif i==3:
        for j in range(9 if cut else 1):
            p=((j%3-1)*.041,.015,j//3*.038) if cut else (.01,.016,.037)
            m.block(p,(.032,.029,.032) if cut else (.12,.032,.096),'grain','ffd992',.004,.108*j)
            if cut:m.tube([shift(p,x=-.009,y=.015),shift(p,x=.008,y=.016)],.002,'syrup','cd5733',5)
    elif i==4:
        for j in [-1,0,1]:
            p=(0,.018,.049*j)
            m.tube([shift(p,x=-.106),shift(p,x=.145)],.0022,'wood','df9d55',5)
            for k in range(-2,3):
                t=shift(p,x=k*.04,y=-.002,z=(.008*j if not cut else 0))
                m.ovoid(t,(.017,.014,.017),'skin' if k%2 else 'meat',
                         ['db6748','7c982f','d2421d','efb234','fa7d3e'][k+2],8,5)
    elif i==5:
        if cut:
            for k in range(4):
                lotus(m,((k-1.5)*.044,.007+k*.003,.014),k*.21,True)
        else:
            m.tube([(-.074,.033,0),(-.041,.033,0),(.065,.033,0),(.091,.033,0)],
                   [.014,.031,.029,.02],'skin','d49854',13)
            t=Mesh();lotus(t,ORIGIN,0,True);m.put(t,(.089,.033,0),roll=1.57)
    elif i==6:
        for j in range(5 if cut else 1):
            p=((j-1)*.033,.007+.004*j,.021)
            m.lathe(p,[(0,-.006),(.027,-.006),(.029,.003),(.023,.006),(0,.006)],'grain','f8cc91',25,5 if cut else 0,.22)
            if cut:m.ovoid(shift(p,y=.007),(.004,.002,.004),'syrup','ea6025',7,5)
    elif i==7:
        if cut:
            for j in range(4):orange(m,((j-1.5)*.044,.005+.006*j,.009),j*.77,True)
        else:
            m.ovoid((0,.036,0),(.042,.036,.041),'skin','ff9031',18,11)
            fan(m,(0,.072,0),(.009,.032),.84,'738a35',False,.32)
    return m

def run():
    bank=Bank('45_finish')
    tips=[];proof=[]
    for i in range(24):
        keys=['45_d%02d_bite_%d'%(i,t) for t in (0,1)]
        high,meta=load_mesh('45_feast',keys[0]);low,_=load_mesh('45_feast',keys[1])
        hint=np.array(meta['sockets']['45_tips'])
        if not i:
            mid,theta,r=hint,0.,.0049
            key='45_sticks'
        else:
            mid,theta,r=fit(i,high,low,hint)
            key='45_pick_%02d'%i
            for t in [0,1]:
                bank.add(key+'_'+str(t),sticks(r,t))
        tips.append(dict(center=mid.tolist(),yaw=theta,half=r,key=key))
    for j in range(1,8):
        for cut in range(2):bank.add('45_prep_%d_%d'%(j,cut),prep(j,cut))
    bank.close()
    for i,stamp in enumerate(tips):
        for t in (0,1):
            bite,_=load_mesh('45_feast','45_d%02d_bite_%d'%(i,t))
            tips0,_=load_mesh('45_finish' if i else '45_implements',stamp['key']+'_'+str(t))
            vertices=np.unique(tips0.reshape(-1,3),axis=0)
            vertices=vertices[vertices[:,1]<.0012]
            for side in (-1,1):
                pts=vertices[vertices[:,0]*side>0]
                def convert(p):
                    x,y,z=p
                    if not i:x,y=x*cos(-.53)-y*sin(-.53),x*sin(-.53)+y*cos(-.53)
                    a=.12 if not i else .32
                    return stamp['center']+np.array(rot((x,y*cos(a)-z*sin(a),y*sin(a)+z*cos(a)),stamp['yaw']))
                d=min(closest(bite,convert(q)) for q in pts)
                assert d<.0025,(i,t,side,d)
                proof.append([i,t,side,round(d*1000,5)])
    out_json(ART/'45_pickups.json',{'tips':tips})
    out_json(PROOF/'45_contacts.json',{'方法':'两筷尖末端顶点到对应夹取层最近三角面，落箸时刻，毫米',
             '列':['菜号','档','筷侧','毫米'],'样本':proof,'最大毫米':max(r[-1] for r in proof)})
    print('两档两尖对实际网格最近三角面',len(proof),'项，最大毫米',max(r[-1] for r in proof))

if __name__=='__main__':run()
