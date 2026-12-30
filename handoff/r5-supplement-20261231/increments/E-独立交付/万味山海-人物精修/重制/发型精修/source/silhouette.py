"""Closed, tapered hair locks. The hairline, part & break-up are drawn in normalized portrait space.
UV0 follows the cross-section and the arc, UV1 stores a per-lock value and a continuous lighting coordinate.
The design leaves outfit, skinning skeleton and all animation tracks alone.
"""
from atelier_local import *
from math import sin,cos,pi

# Root / body / dyed ends / reflected light. Keep the original confection identities.
DYES={
'zongzi':'192039 354861 267f80 92dce5', 'guihua':'856177 eacbab f8d999 fff5d7',
'tanghulu_winter':'271a32 623043 b93839 ffa398', 'tanghulu_spring':'311c31 713345 c5413c ffada2',
'youtiao':'683238 cc7834 ffc762 ffe5a4', 'hongshu':'421c29 963a21 e36a29 ffc679',
'guokui':'231627 5f3028 97492b d89577', 'lvdou':'30424c 799777 bfd577 e1ffbd',
'taohua':'84425e ec9caf ffc9be fff0cd','ciba':'441b2b 90432e e88b48 ffd0a3',
'tangyuan':'47405e b4afc5 e9d8e0 fff3f7','hetao':'351534 802437 cf402f ff996d',
'xueli':'3b597c 89b8cb d0efe5 d9feff','tuanzi':'394537 8ba457 d7de8f f9ffc1',
'tangou':'6d3956 cf8493 ffc59f fff0e7'}
CAP=dict(zip(CAST,[0,36,21,21,31,32,198,33,34,33,34,31,31,35,31]))

def spline(coords,count):
    # Chord-weighted tangents prevent folded tips when the last hook is shorter than the crown.
    p=np.asarray(coords,float);d=np.maximum(.0001,np.linalg.norm(np.diff(p,axis=0),axis=-1))**.70
    k=np.r_[0.,np.cumsum(d)];s=np.linspace(0.,k[-1],count);i=np.clip(np.searchsorted(k,s,side='right')-1,0,len(d)-1)
    u=((s-k[i])/d[i])[:,None];m=np.gradient(p,k,axis=0)*.98
    return lerp(p[i],p[i+1],sm(u)) + d[i,None]*u*(1.-u)*((1.-u)*m[i]-u*m[i+1])

def frame(p,normal,spin=0.):
    # Transport a broad face along the centre line. Don't turn a sweeping side lock into a cylindrical tube.
    along=norm(np.gradient(p,axis=0));front=np.broadcast_to(normal,p.shape).copy().astype(float)
    across=norm(np.cross(front,along));stable=np.linalg.norm(np.cross(front,along),axis=-1)>.11
    if not stable.all() or np.any((across[1:]*across[:-1]).sum(-1)<0):
        last=across[0] if stable[0] else norm(np.cross([.23,.71,.4],along[0]))
        for i,a in enumerate(along):
            v=norm(last-a*np.dot(a,last));u=across[i];sign=1 if np.dot(u,v)>0 else -1
            across[i]=last=norm(v*.55+u*sign*.45) if stable[i] else v
    angle=np.broadcast_to(spin,(len(p),)).reshape(-1,1) if np.ndim(spin) else seq(len(p))[:,None]*spin
    across=across*np.cos(angle)+np.cross(along,across)*np.sin(angle)
    return across,norm(np.cross(along,across))

def ring(a,b):return list(range(a,b+1))

class Groom:
    def __init__(self,m):
        self.m=m; self.n=m.name;self.idx=ROSTER.index(self.n);self.cap=CAP[self.n]
        self.root,self.body,self.tip,self.light=[color(h) for h in DYES[self.n].split()]
        a,f,cc=components(m,1);self.skin=next(((a['POSITION'][q]-m.zero)*100).reshape(74,111,3) for q,j in cc if len(q)==8214)
        self.w,self.top,_=np.max(self.skin.reshape(-1,3),0);self.d=-self.skin[:,:,2].min()/12.4
        self.scale=np.array([self.w/9.7,self.top/14.6,self.d]);self.head=m.bones.index('head')
        self.a,self.f,self.cc=components(m,2);self.old=(self.a['POSITION']-m.zero)*100
        self.out=Surface(m,2,2);self.count=0;self.stats={};self.ids={}
        self.phase=0.37*(self.idx if not self.n.startswith('tanghulu') else 13)
    def swatch(self,key):self.stats[key]=self.stats.get(key,0)+1
    def keep(self,indices,base=.55,light=.21):
        # The under-cap, beard etc. use a quiet base shader. No projected guide coordinates on the visible sweeps.
        mask=np.zeros(len(self.old),bool)
        for i in indices:
            q=self.cc[i][0];mask[q]=True;self.swatch('preserved')
        if not mask.any():return
        b={k:v[mask] for k,v in self.a.items()};p=self.old[mask];c=srgb(b['COLOR_0'][:,:3]);lum=c@np.array([.27,.5,.23]);v=(p[:,1]+6.)/(self.top+6.)
        if base>=0:
            tone=rgbmix(self.root,self.body,sat(base+light*np.sin(pi*sat(v))))
            c=lerp(tone,c,.11)*(.92+.19*(lum-lum.mean()))[:,None]
            b['COLOR_0'][:,:3]=linear(sat(c))
        b['TEXCOORD_1']=np.stack([0*v+.37,v],-1)
        self.out.append(b,(np.cumsum(mask)-1)[self.f[mask[self.f[:,0]]]])
    def blade(self,ctrl,width,*,tag='fringe',level=1.,tint=.34,thick=.25,roll=0.,normal=(0,0,1),bands=1,
              resolution=28,edges=12,shape='petal',profile=None,bind=None,phase=None,local=False,points=None,cap=True):
        # Nominal half-width in cm. Extra point pairs on the lit face give a convex, gently off-centre ridge.
        if points is None:p=spline(ctrl,resolution)
        else:p=np.asarray(points,float);resolution=len(p)
        if local:p=p*self.scale
        i=self.count;self.count+=1;self.swatch(tag)
        seed=(.7548776662467*i+self.phase+.1569)%1. if phase is None else phase%1.
        theta=seed*2*pi;V,F=frame(p,normal,roll)
        t=seq(resolution)
        if profile is None:
            profile={'petal':[(0,.25),(.20,.76),(.45,1.),(.65,.88),(.78,.61),(.92,.22),(1.,.008)],
             'hook':[(0,.46),(.22,.96),(.45,1.),(.64,.80),(.81,.43),(.93,.136),(1.,.006)],
             'tail':[(0,.37),(.24,.88),(.51,1.),(.70,.83),(.84,.52),(.95,.132),(1.,.006)],
             'loop':[(0,.46),(.23,.97),(.52,1.),(.80,.88),(1.,.24)],
             'curl':[(0,.24),(.19,.74),(.46,1.),(.67,.87),(.85,.61),(.971,.085),(1.,.005)],
             'silk':[(0,.13),(.18,.83),(.39,1.),(.62,.91),(.84,.61),(.95,.28),(1.,.018)]}[shape]
        span=ramp(profile,t);w=width*span
        az,h=np.meshgrid(seq(edges+1)*pi*2.,t);x=np.cos(az);y=np.sin(az)
        # The front half is thicker. Taper the back down to a dark inner blade and vary the parting along the strand.
        bias=.18*np.sin(theta+.65+3.1*h)
        lat=x+bias*y*y
        ridge=1.+.092*np.sin(2.0*az+theta+.4*h)+.049*np.sin(4.*az-theta-.68*h)
        depth=thick*y*(1.+.235*y)*ridge
        P=p[:,None]+V[:,None]*(lat*w[:,None])[...,None]+F[:,None]*(depth*w[:,None])[...,None]
        # The radial derivative crosses the tip-ward tangent on a closed stroke.
        tang=np.gradient(P,axis=1);tang[:,0]=tang[:,-1]=(P[:,1]-P[:,-2])*.5
        geometric=norm(np.cross(tang,np.gradient(P,axis=0)))
        broad=norm(V[:,None]*x[...,None]*(.16+.38*thick)+F[:,None]*y[...,None]);N=norm(geometric*.49+broad*.51)
        a=sat(.62+.4*sm(h/.39)-.13*sm((h-.75)/.25))
        C=rgbmix(self.root,self.body,a);C=rgbmix(C,self.tip,tint*sm((h-.51-.08*np.cos(theta))/.47))
        # Sculpted bevel, occlusion and low-frequency pigment survive in the distant material.
        shade=.987-.132*sm((abs(x)-.71)/.28)-.125*sm((-y)/.65)+.052*np.sin(az*2.+theta+h*.94)
        C*=level*shade[...,None];C+=self.light*.023*sat(y)[...,None]
        uv=np.stack([.5-.5*x,h],-1)
        if bands==1:light=(9.38-P[:,:,1]/self.scale[1])*.075
        elif bands==2:light=(h-.365)*1.18
        elif bands==3:light=(h-.49)*.84
        elif bands==4:light=(h-.386)*1.25
        else:light=h
        attrs=np.stack([np.full_like(h,bands+seed*.92+.042),light],-1)
        data,q=self.out.patch(P*.01+self.m.zero,C,N,uv,attrs,caps=cap)
        if bind is not None:
            names,weights=bind
            mat=np.zeros((len(p),len(names)))
            for j,wgt in enumerate(weights):mat[:,j]=np.interp(t,seq(len(wgt)),wgt)
            mat=sat(mat);mat=mat/np.maximum(1.,mat.sum(1))[:,None]
            assert len(names)<=3
            data['WEIGHTS_0'][:,0]=np.repeat(1.-mat.sum(1),edges+1)
            for j,name in enumerate(names):
                data['JOINTS_0'][:,1+j]=self.m.bones.index(name);data['WEIGHTS_0'][:,1+j]=np.repeat(mat[:,j],edges+1)
        return p,V,F,w,seed
    def accent(self,guide,side=1.,size=.16,ex=.47,drop=.32,depth=.18,bright=1.035,bands=1,tag='split',bind=None,tint=.37,loose=.0):
        p,v,f,w,seed=guide;t=seq(len(p));r=sm((t-.36)/.54);a=seed*pi*2
        offset=w*(side*(.39+.36*r)+.09*np.sin(t*4.1+a))+ex*side*r**1.65
        z=w*(depth+.071*np.sin(pi*t))+.065*np.sin(pi*t)+loose*np.sin(t*pi)**1.42
        q=p+v*offset[:,None]+f*z[:,None];q[:,1]-=drop*r**1.84
        self.blade(None,size,points=q,normal=f,level=bright,tint=tint,thick=.37,edges=8 if size>.21 else 6,tag=tag,shape='silk',bands=bands,bind=bind)
