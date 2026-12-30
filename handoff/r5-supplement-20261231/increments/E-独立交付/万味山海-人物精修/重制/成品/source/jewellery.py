"""Parametric filigree, skinned to the actual chest, and combed fleece for the winter costume."""
from tailor import *
from math import sin,cos,pi,tau
X,Y,Z=np.eye(3)
class Trim:
    def __init__(self,m,a,f):
        self.m=m;self.a=a;self.f=f;self.parts=[];self.faces=[];self.k=len(a['POSITION']);self.items=Counter()
    def add(self,pts,ns,uv,faces,dye,bone,tag=8,scale=None):
        pts=pts.reshape(-1,3);ns=ns.reshape(-1,3);count=len(pts);uv=uv.reshape(-1,2);f=np.array(faces,dtype='i').reshape(-1,3)
        facesign=np.sum(np.cross(pts[f[:,1]]-pts[f[:,0]],pts[f[:,2]]-pts[f[:,0]])*ns[f[:,0]],axis=1);f[facesign<0]=f[facesign<0][:,::-1]
        if isinstance(dye,str):c=pigment(dye)
        else:c=np.asarray(dye)
        col=np.ones((count,self.a['COLOR_0'].shape[1]),'f');col[:,:3]=linear(sat(c*(1 if scale is None else scale.reshape(-1,1))))
        if col.shape[1]==4:col[:,3]=tag/8.
        ids=np.zeros((count,4),'i');w=np.zeros((count,4),'f')
        if isinstance(bone,str):ids[:,0]=self.m.bones.index(bone);w[:,0]=1.
        elif isinstance(bone,tuple):ids[:]=bone[0];w[:]=bone[1]
        else:ids[:,0]=int(bone);w[:,0]=1.
        out={'POSITION':pts,'NORMAL':ns,'TEXCOORD_0':uv,'TEXCOORD_1':uv,'COLOR_0':col,'JOINTS_0':ids,'WEIGHTS_0':w}
        self.parts.append(out);self.faces.append(f+self.k);self.k+=count
    def gem(self,ctr,rgb,radii,bone,theta=0.,normal=Z,axis=None,k=9,n=6,tip=0.,tag=8,plush=False):
        self.items['inlays']+=1
        axis=np.asarray(axis if axis is not None else cos(theta)*X+sin(theta)*Y);z=norm(normal);y=norm(np.cross(z,axis));x=norm(np.cross(y,z))
        basis=np.stack([x,y,z]);uv=np.array([(i/k,j/n) for j in range(1,n) for i in range(k)]+[(.5,0),(.5,1)])
        az=uv[:,0]*tau;lat=(uv[:,1]-.5)*pi
        unit=np.stack([np.sin(lat),np.cos(az)*np.cos(lat),np.sin(az)*np.cos(lat)],axis=1);rad=np.array(radii)
        offset=unit.copy();offset[:,1:] *= 1.-tip*unit[:,0,None];offset[:,2]+=.16*tip*(1.-unit[:,0]**2)
        pts=ctr+(offset*rad)@basis;ns=norm((unit/rad)@basis)
        if plush:ns=norm(.44*ns+.72*z)
        level=.876+.124*(unit[:,2]*.72+.28*unit[:,1])+.038*unit[:,0] if not plush else .972+.037*unit[:,0]
        grid=np.arange((n-1)*k).reshape(-1,k);h=np.roll(grid,-1,axis=1)
        triangles=np.vstack([np.stack([grid[:-1],h[:-1],grid[1:]],2).reshape(-1,3),np.stack([h[1:],grid[1:],h[:-1]],2).reshape(-1,3),np.stack([grid[0],h[0],grid[0]*0+len(unit)-2],1),np.stack([grid[-1],h[-1],grid[0]*0+len(unit)-1],1)])
        self.add(pts,ns,uv,triangles,rgb,bone,tag,level)
    def thread(self,pts,r,dye,bone,tag=8,k=6):
        self.items['filaments']+=1
        pts=np.asarray(pts);n=len(pts);v=norm(np.gradient(pts,axis=0));t=norm(np.cross(v,np.tile(Z,(n,1))));b=norm(np.cross(t,v))
        az=tau*np.arange(k)[None,:,None]/k;normal=np.cos(az)*t[:,None,:]+np.sin(az)*b[:,None,:]
        if not np.isscalar(r):r=np.asarray(r).reshape(-1,1,1)
        pos=pts[:,None,:]+r*normal;uv=np.stack(np.meshgrid(np.linspace(0.,1.,k),np.linspace(0.,1.,n)),axis=2)
        i=np.arange(n*k).reshape(n,k)[:-1];j=np.roll(i,-1,axis=1);f=np.vstack([np.stack([i,j,i+k],2).reshape(-1,3),np.stack([j+k,i+k,j],2).reshape(-1,3)])
        if isinstance(bone,tuple):bone=(np.repeat(bone[0],k,axis=0),np.repeat(bone[1],k,axis=0))
        self.add(pos,normal,uv,f,dye,bone,tag)
    def finish(self):
        if not self.parts:return self.a,self.f
        return join(self.a,{k:np.concatenate([piece[k] for piece in self.parts]) for k in self.a}),np.vstack([self.f]+self.faces)

def fleece(m,a,f):
    # Tufts are ellipsoidal sweeps sunk into the main collar. Use its own surface normals for soft shading.
    T=Trim(m,a,f);pts=a['POSITION'];tags=np.rint(a['COLOR_0'][:,3]*8);count=0
    for bone in ['chest','forearm.R','forearm.L']:
        mask=(tags==4)&(a['JOINTS_0'][:,0]==m.bones.index(bone))
        q=np.flatnonzero(mask);idx=q.copy();np.random.default_rng(837+len(q)).shuffle(idx)
        chosen=[];coat=bone=='chest';diam=.0122 if coat else .0102
        for j in idx:
            x=pts[j];no=norm(a['NORMAL'][j]);
            if len(chosen)>0 and np.min(np.sum((pts[chosen]-x)**2,axis=1))<diam**2:continue
            if coat and np.dot(no,[x[0],0.,x[2]])<-.036:continue
            chosen.append(j)
            direction=np.array([x[2],-.027,-x[0]])*np.sign(-x[0]) if coat else np.array([x[2]-.085,-.045,-(x[0]-.276*np.sign(x[0]))])
            if np.linalg.norm(np.cross(no,direction))<.001:direction=X
            axis=norm(direction+Y*.02*sin(j*.73));mag=(.0098 if coat else .0076)*(1.+.18*sin(j*.68));dye=avg(pigment('eed8ce'),pigment('fff9ee'),.65+.24*no[1])
            T.gem(x-no*mag*.24,dye,(mag*1.43,mag*.71,mag*.58),(a['JOINTS_0'][j],a['WEIGHTS_0'][j]),normal=no,axis=axis,k=5,n=4,tip=.29,tag=4,plush=True)
            count+=1
            if len(chosen)>=(143 if coat else 66):break
    a,f=T.finish();return a,f,count

class Facing:
    # Orthogonal barycentric projection on the cloth. Filigree inherits skin weights from the front triangle.
    def __init__(self,m):
        a,f=m.attr(0);p=a['POSITION'];tags=np.rint(a['COLOR_0'][:,3]*8);main=np.array([b.split('.')[0] for b in m.bones]);region=main[a['JOINTS_0'][:,0]]
        usable=np.isin(region,['chest','neck','hips','spine','pelvis'])&(p[:,2]>.022)&(p[:,1]>.89)&(p[:,1]<1.59)&(tags!=4)
        f=f[np.any(usable[f],axis=1)];x,y,z=p[f].transpose(1,0,2);d=y-x;e=z-x;det=d[:,0]*e[:,1]-d[:,1]*e[:,0];k=np.abs(det)>1.e-8
        self.f=f[k];self.x=x[k];self.d=d[k];self.e=e[k];self.inv=1./det[k];self.a=a
    def at(self,x,y,offset=.0023):
        dx=x-self.x[:,0];dy=y-self.x[:,1];u=(dx*self.e[:,1]-dy*self.e[:,0])*self.inv;v=(self.d[:,0]*dy-self.d[:,1]*dx)*self.inv
        z=self.x[:,2]+u*self.d[:,2]+v*self.e[:,2];mask=(u>=-.0002)&(v>=-.0002)&(u+v<=1.0002)
        if not np.any(mask):return None
        i=np.argmax(np.where(mask,z,-1));f=self.f[i];b=np.array([1.-u[i]-v[i],u[i],v[i]]);wt=np.maximum(0.,self.a['WEIGHTS_0'][f]*b[:,None]);
        w=np.bincount(self.a['JOINTS_0'][f].ravel(),wt.ravel(),minlength=4);j=np.argsort(-w)[:4]
        return np.array([x,y,z[i]+offset]),(j,w[j]/sum(w[j]))

# Different ornament vocabulary and palettes, all measured in bind-space metres.
THEME={
'youtiao':('wheat',1.298,'ffc760','fff2bd','b84928'), 'hongshu':('maple',1.223,'ffb955','eb6341','ffdea0'),
'guokui':('grain',1.377,'eeb060','ffda86','b5482f'), 'zongzi':('leaf',1.388,'efd084','94cc99','eaffd4'),
'lvdou':('sprig',1.149,'d8c37d','a6d68e','fff3d1'), 'taohua':('sakura',1.127,'efa666','ffb1b6','ffedcb'),
'ciba':('flame',1.173,'f7b367','e3532c','ffe7a1'), 'guihua':('osmanthus',1.214,'d69a4f','ffc650','fff1ac'),
 'tangyuan':('moon',1.173,'dcb77c','ece1ca','62404a'), 'hetao':('grain',1.335,'dca566','bd4d45','ffca76'),
 'xueli':('pear',1.224,'edd39c','e1f8ff','62c4c8'), 'tuanzi':('berry',1.115,'e7c092','db7391','dce99a'),
 'tangou':('lotus',1.167,'f5bb87','f7a9a0','ffedb4'), 'tanghulu_winter':('plum',1.211,'efbe78','f8d389','df4543'),
 'tanghulu_spring':('cherry',1.174,'ffcf83','ffd995','ce2435')}

def accents(m):
    a,f=m.attr(3);T=Trim(m,a,f);face=Facing(m);name=m.name;mode,h,gold,petal,center=THEME[name]
    def curve(points,thick,dye,depth=.003):
        hits=[face.at(x,y,depth) for x,y in points]
        if not all(hits):return
        pts=np.array([v[0] for v in hits]);ids=np.stack([v[1][0] for v in hits]);weights=np.stack([v[1][1] for v in hits])
        # Filament curves follow raised seams and the torso. Avoid bridges across an open neckline.
        if np.max(abs(np.diff(pts[:,2])))>.024:return
        T.thread(pts,thick,dye,(ids,weights))
    def mounted(x,y,radii,dye,angle=.0,depth=.003,tip=.0,k=8):
        hit=face.at(x,y,depth)
        if not hit:return
        p,b=hit;normal=norm(np.array([x*4.6,max(-.25,min(.56,3.6*(y-h+.035))),1.]))
        T.gem(p,dye,radii,b,angle,normal=normal,tip=tip,k=k,n=5)
    def flower(x,y,r,j,rot=0.):
        for k in range(j):
            angle=k*tau/j+rot;dx=r*.54*cos(angle);dy=r*.54*sin(angle)
            mounted(x+dx,y+dy,(.52*r,.34*r,.16*r),petal if k%2==0 else gold,angle,.0034,-.22)
        mounted(x,y,(r*.27,r*.27,r*.26),center,depth=.0058)
    def drops(x,y,scale):
        curve([(x+.0012*sin(t*pi),y-.033*t*scale) for t in np.linspace(0,1,9)],.00125,gold,.004)
        for i in range(3):
            mounted(x,y-(.004+.009*i)*scale,(.0033,.0033,.0036),'fff3d2',depth=.0051)
        mounted(x,y-.038*scale,(.010*scale,.0054,.0042),center,pi/2,.0053,.37)
    for s in [-1,1]:
        if mode in ('wheat','grain','leaf','sprig','maple','flame'):
            wide=.099 if name in A else .082;top=h+(.031 if name=='zongzi' else .055)
            def point(t):return s*(.018+wide*t),top-.067+.067*t*t+.002*s*t
            if name=='zongzi':
                def point(t):return s*(.009+.106*t),h-.008+.038*t*t
            curve([point(t) for t in np.linspace(0,1,22)],.00145,gold)
            for j in range(5 if mode!='leaf' else 4):
                t=.2+.18*j;x,y=point(t);sign=1 if s>0 else -1
                for b in (1,-1):
                    a0=.56*t+.16+b*(.77 if mode!='leaf' else .63);r=(.0083 if mode=='leaf' else .0061)*(1.-.24*t)
                    mounted(x+s*r*cos(a0),y+r*sin(a0),(r*1.36,r*.50,r*.28),petal if b>0 else gold,pi-a0 if s<0 else a0,.004,.38)
            mounted(*point(.069),(.0044,.0044,.0042),center,depth=.005)
        elif mode in ('osmanthus','sakura','pear','plum','lotus'):
            if mode=='plum':
                xbase=.068;ybase=h+.025
                def stem(t):return s*(.043+.076*t),ybase-.015+.043*t+.009*sin(pi*t)
            elif mode=='pear' or mode=='lotus':
                xbase=.045;ybase=h+.022
                def stem(t):return s*(.009+.091*t),h-.002+.043*t+.015*sin(pi*t)
            else:
                xbase=.063;ybase=h+.018
                def stem(t):return s*(.006+.105*t),h-.023+.084*t-.008*sin(2*pi*t)
            curve([stem(t) for t in np.linspace(0,1,22)],np.linspace(.0017,.00084,22),gold)
            for k,t in enumerate((.31,.60,.86)):
                x,y=stem(t);r=(.009,.014,.008)[k]
                if mode=='lotus':r*=1.14
                if k==1 or (k==2 and s==1) or mode=='osmanthus':flower(x,y,r,4 if mode=='osmanthus' else 5,.3*s+.63*k)
                else:mounted(x,y,(.004,.004,.0038),center,depth=.005)
                mounted(x+s*.008,y-.011,(.009,.0038,.0023),gold,-.43*s+(pi if s<0 else 0),.004,.46)
            if mode=='plum':drops(.077*s,h+.007,.94)
        else:
            def link(t):return s*(.011+.084*t),h+.054*t**1.89
            curve([link(t) for t in np.linspace(0,1,25)],.0017,gold)
            for j in range(6):
                x,y=link(.08+.16*j);r=.0044 if j%2==0 else .003
                mounted(x,y,(r,r,r),center if j in (2,4) else petal,depth=.0056)
            if mode in ('berry','cherry'):
                x,y=link(.57);mounted(x,y-.01,(.008,.008,.008),center,depth=.006)
        if name=='guihua':
            flower(.092*s,h+.079,.016,4,.14*s);flower(.072*s,h+.067,.009,4,.92)
    if name not in D:
        if mode in ('sakura','osmanthus','lotus','moon','pear','sprig'):
            flower(0.,h-.006,.0155,5 if mode not in ('osmanthus','lotus') else (4 if mode=='osmanthus' else 7),.1);drops(0.,h-.022,1.)
        elif name=='zongzi':
            mounted(0,h-.011,(.013,.015,.0047),gold,depth=.003)
            mounted(0,h-.011,(.0096,.011,.0063),center,depth=.006)
        else:
            for t in (-1,1):
                curve([(t*(.017-.016*cos(k)),h-.012+.007*sin(k)) for k in np.linspace(0,tau,17)],.00158,gold,.0042)
            mounted(0,h-.012,(.0085,.011,.0067),center,depth=.0057)
    a,f=T.finish();write_part(m,3,a,f);return dict(T.items)
