"""Rig actual skinned eye surfaces, brows & smiles. All geometry in metres, +Z toward the player."""
from glb import *

A=('youtiao','hongshu','guokui','zongzi')
B=('lvdou','taohua','ciba','guihua')
C=('tangyuan','hetao','xueli','tuanzi','tangou')
D=('tanghulu_spring','tanghulu_winter')
ROSTER=A+B+C+D
# Each original portrait has its own eye aperture, iris tint, and expression amplitude.
PALETTE={
'youtiao':('ffc65c','9e4517',.87),'hongshu':('ffb443','b0321c',1.05),
'guokui':('efa054','6e3428',.73),'zongzi':('a5e8a6','276c66',1.04),
'lvdou':('ddeb74','416537',.82),'taohua':('fd929e','952758',.99),
'ciba':('ffbb4b','813917',.89),'guihua':('ffcd58','a95428',1.02),
'tangyuan':('cba994','42304b',.85),'hetao':('ff9362','862236',.84),
'xueli':('93e8e8','296684',.89),'tuanzi':('ffd561','9b5024',1.0),
'tangou':('ffe787','c05933',.94),'tanghulu_spring':('ff9d59','9d2535',1.),'tanghulu_winter':('ff9d59','9d2535',1.)}

def bell(x,width):return np.exp(-np.square(x/width))
def sat(x):return np.clip(x,0.,1.)

def new_rig(m):
    # Four eyelid translations span signed motion in the vertical/depth plane.
    # Each vertex uses the head plus at most two of these four joints.
    shifts={'LidDown':(0,-.070,0),'LidUp':(0,.070,0),'LidIn':(0,0,-.045),'LidOut':(0,0,.045),
            'GrinL':(.006,.011,0),'GrinR':(-.006,.011,0),'WarmBrow':(0,.005,.0006)}
    head=m.bones.index('head'); anchor=m.nodes[m.joints[head]]
    old=m.get(m.skin['inverseBindMatrices']); assert np.allclose(old[head].reshape(4,4)[:3,:3],np.eye(3),atol=1.e-5)
    ids={}
    for tag,delta in shifts.items():
        ids[tag]=len(m.joints); anchor.setdefault('children',[]).append(len(m.nodes)); m.joints.append(len(m.nodes));m.bones.append(tag)
        m.nodes.append({'name':tag,'translation':[0.,0.,0.]})
    m.put(m.skin['inverseBindMatrices'],np.vstack([old]+[old[head].reshape(1,16)]*len(shifts)))
    for clip in m.doc['animations']:
        duration=max(float(m.get(s['input']).max()) for s in clip['samplers']); idle=clip['name'].startswith('idle')
        phase=.91+(ROSTER.index(m.name if m.name not in D else D[0])*7%17)*.108
        if idle:
            shut=[(0,0),(phase-.123,0),(phase-.073,.23),(phase-.039,.78),(phase,1),(phase+.051,1),(phase+.101,.63),(phase+.16,.17),(phase+.22,0),(duration,0)]
            warm=[(0,0),(.66,.038),(1.27,.11),(1.85,.05),(2.6,0),(duration,0)]
            brow=[(0,0),(phase-.25,.07),(phase,-.12),(phase+.2,.21),(phase+.49,.06),(duration,0)]
        else:
            shut=[(0,0),(.18,0),(.225,.31),(.266,.91),(.292,1),(.342,1),(.386,.68),(.44,.16),(.49,0),(.76,.04),(.96,.085),(1.3,.025),(1.52,0),(duration,0)]
            warm=[(0,0),(.17,.07),(.32,.32),(.5,.74),(.76,1.),(1.31,.96),(1.65,.76),(duration*.89,.12),(duration,0)]
            brow=[(0,0),(.2,.12),(.38,.83),(.62,1),(.88,.57),(1.54,.45),(duration*.88,.09),(duration,0)]
        for tag,delta in shifts.items():
            curve=shut if tag.startswith('Lid') else (brow if tag=='WarmBrow' else warm)
            times,values=np.asarray(curve,dtype='f').T
            assert np.all(np.diff(times)>0)
            sampler={'input':m.add(times,'SCALAR',bounds=True),'output':m.add(values[:,None]*np.array(delta,'f'),'VEC3'),'interpolation':'LINEAR'}
            clip['channels'].append({'sampler':len(clip['samplers']),'target':{'node':m.joints[ids[tag]],'path':'translation'}});clip['samplers'].append(sampler)
    return ids

def replace_weights(a,q,head,bones,ws):
    total=np.sum(ws,axis=0); assert np.max(total)<1.00001 and np.min(total)>-1.e-6
    a['JOINTS_0'][q]=0;a['WEIGHTS_0'][q]=0.
    a['JOINTS_0'][q,0]=head;a['WEIGHTS_0'][q,0]=1.-total
    for i,(bi,weight) in enumerate(zip(bones,ws),1):
        a['JOINTS_0'][q,i]=bi;a['WEIGHTS_0'][q,i]=weight

def lids(a,q,ids,head,target_y,target_z):
    src=a['POSITION'][q];dy=target_y-src[:,1];dz=target_z-src[:,2]
    replace_weights(a,q,head,[np.where(dy<0,ids['LidDown'],ids['LidUp']),np.where(dz<0,ids['LidIn'],ids['LidOut'])],[np.abs(dy)/.070,np.abs(dz)/.045])

def expression(a,q,ids,head,amplitude,width):
    x=a['POSITION'][q,0]
    w=(.048+.242*sat(np.abs(x)/width)**2.16)*amplitude
    replace_weights(a,q,head,[np.where(x<0,ids['GrinR'],ids['GrinL'])],[w])


# Rebuilt head surfaces. Lengths below are in centimetres in a frame centred at the eyes.
# Each tuple controls the cheek, jaw, nose projection, eye opening, canthus tilt, width of the iris,
# brow rise, brow arch, mouth half-width, mouth opening, upper lip curl and asymmetry.
LOOK={
'youtiao': (.22,.10,1.00,2.97,.065,1.70,3.55,.72,2.61,1.02,.49,.09),
'hongshu': (.30,-.19,.81,3.08,.150,1.77,3.41,.54,2.20,.40,.29,-.16),
'guokui': (-.13,.81,1.41,2.30,.260,1.44,2.68,.20,2.25,.02,-.11,.09),
'zongzi': (.02,-.08,1.10,2.48,.248,1.58,3.13,.37,1.81,.07,.19,.065),
'lvdou': (.42,.02,.77,3.31,.025,1.86,3.77,.58,1.41,.07,.20,-.04),
'taohua': (.17,-.10,.86,3.08,.135,1.79,3.57,.60,1.77,.21,.32,.10),
'ciba': (.44,.17,.73,3.39,-.09,1.88,3.94,.47,1.82,.51,.33,-.04),
'guihua': (.04,-.14,.87,3.05,.14,1.80,3.91,.60,1.52,.09,.25,.04),
'tangyuan': (.28,.07,.83,3.30,-.015,1.89,3.43,.63,1.55,.09,.26,-.03),
'hetao': (.14,.09,1.16,2.62,.21,1.61,3.19,.34,1.88,.11,.155,.15),
'xueli': (.06,-.17,.88,2.89,.082,1.74,3.47,.54,1.50,.035,.12,-.04),
'tuanzi': (.47,.17,.73,3.55,-.05,1.99,3.94,.45,1.73,.62,.43,-.07),
'tangou': (.18,.02,.96,3.02,.14,1.73,3.41,.41,1.8,.33,.33,.08),
'tanghulu_spring': (.32,.02,.80,3.36,.055,1.87,3.58,.49,1.68,.83,.36,.04)}
LOOK['tanghulu_winter']=LOOK['tanghulu_spring']
# Upper, lower arc exponents, lower aperture share, outer sweep and upper lash density.
LIDS=[(.66,.75,.42,-.06,.27),(.56,.72,.47,.09,.31),(.78,.93,.38,.15,.30),(.58,.79,.412,.13,.29),
       (.63,.64,.465,-.088,.27),(.54,.8,.417,.1,.35),(.62,.67,.49,-.03,.27),(.54,.93,.419,.11,.34),
       (.54,.66,.483,-.10,.29),(.75,.87,.38,.19,.33),(.66,.92,.398,.085,.35),(.55,.60,.485,-.09,.27),
       (.59,.81,.448,.098,.33),(.535,.70,.463,.045,.31),(.535,.70,.463,.045,.31)]
SKINS=['ffd6b6','ffdbbf','cc926f','ffddc7','ffe3d6','ffe2d9','ffdbbf','ffe5d8','ffe7dc','f7c8ae','ffebdf','ffe1cc','ffdfd4','ffe1d4','ffe1d4']
BROWS=['945529','91442e','502f32','463345','4a5354','86405d','773843','a5734d','725969','512d37','416064','82442b','75422f','6a3432','6a3432']
def sm(t):t=sat(t);return t*t*(3.-2.*t)
def lerp(a,b,t):return a+(b-a)*t
def rgbmix(a,b,t):return lerp(a,b,np.asarray(t)[...,None])
def seq(n):return np.linspace(0.,1.,n)
def ramp(points,t):
    # Monotonic Hermite interpolation prevents spurious spikes on the chin and profile.
    tx,v=np.asarray(points,dtype='d').T
    a=np.diff(v)/np.diff(tx);s=np.zeros_like(v);s[0]=a[0];s[-1]=a[-1]
    s[1:-1]=np.where(a[1:]*a[:-1]>0.,2*a[1:]*a[:-1]/np.where(abs(a[1:]+a[:-1])>1e-8,a[1:]+a[:-1],1.),0.)
    i=np.clip(tx.searchsorted(t,side='right')-1,0,len(tx)-2);dx=tx[i+1]-tx[i];w=sat((t-tx[i])/dx)
    return lerp(v[i],v[i+1],sm(w))+dx*w*(1.-w)*((1.-w)*s[i]-w*s[i+1])

def grid_faces(rows,cols,reverse=False,caps=False):
    ii=np.arange(rows*cols).reshape(rows,cols); p=ii[:-1,:-1].reshape(-1)
    f=np.vstack([np.column_stack([p,p+1,p+cols]),np.column_stack([p+1,p+1+cols,p+cols])])
    if caps:
        h=ii[0,1:-2];j=ii[-1,1:-2];f=np.vstack([f,np.column_stack([0*h,h+1,h]),np.column_stack([0*j+ii[-1,0],j,j+1])])
    return f[:,::-1] if reverse else f

class Surface:
    def __init__(self,m,si,channels=1):
        self.m=m;self.si=si;self.data=[];self.faces=[];self.count=0
        self.channels=channels;self.head=m.bones.index('head')
        self.names=['POSITION','NORMAL','COLOR_0','WEIGHTS_0','JOINTS_0']+['TEXCOORD_'+str(k) for k in range(channels)]
    def append(self,a,f):
        n=len(a['POSITION'])
        if n==0:return
        if 'WEIGHTS_0' not in a:
            a['WEIGHTS_0']=np.zeros((n,4),'f');a['WEIGHTS_0'][:,0]=1.
            a['JOINTS_0']=np.zeros((n,4),'u1');a['JOINTS_0'][:,0]=self.head
        for key in self.names:
            if key not in a:a[key]=np.zeros((n,2),'f')
        self.data.append(a);self.faces.append(np.asarray(f,dtype='i')+self.count);self.count+=n
        return np.arange(n)
    def retain(self,a,f,mask):
        assert np.all(mask[f]==mask[f[:,0],None]);q=mask[f[:,0]]
        data={k:v[mask] for k,v in a.items()};self.append(data,(np.cumsum(mask)-1)[f[q]])
    def commit(self):
        m=self.m;part=m.parts[self.si];attrs=part['attributes']
        for key in self.names:
            data=np.vstack([a[key][:,:3] if key=='COLOR_0' else a[key] for a in self.data])
            if key in attrs:
                i=attrs[key];nc=NC[m.access[i]['type']]
                if nc>data.shape[1]:data=np.c_[data,np.ones(len(data))]
                m.put(i,data)
            else:attrs[key]=m.add(data,'VEC'+str(data.shape[1]),5121 if key=='JOINTS_0' else 5126,key=='POSITION',34962)
        faces=np.vstack(self.faces);assert faces.max()<self.count and faces.min()>=0
        if 'indices' in part:
            i=part['indices'];m.access[i]['componentType']=5123 if self.count<65536 else 5125;m.put(i,faces)
        else:part['indices']=m.add(faces.reshape(-1,1),'SCALAR',5123 if self.count<65536 else 5125,target=34963)
    def patch(self,P,C,N=None,uv=None,extra=None,rev=False,caps=False):
        r,k=P.shape[:2]
        if N is None:
            N=norm(np.cross(np.gradient(P,axis=1),np.gradient(P,axis=0)))
            if rev:N*=-1
        if uv is None:uv=np.stack(np.meshgrid(seq(k),seq(r)),axis=-1)
        a={'POSITION':P.reshape(-1,3).astype('f'),'NORMAL':norm(np.broadcast_to(N,P.shape)).reshape(-1,3).astype('f'),
           'TEXCOORD_0':uv.reshape(-1,2).astype('f'),'COLOR_0':linear(sat(np.broadcast_to(C,P.shape))).reshape(-1,3).astype('f')}
        if extra is not None:a['TEXCOORD_1']=extra.reshape(-1,2).astype('f')
        q=self.append(a,grid_faces(r,k,rev,caps));return a,q

class Portrait:
    def __init__(self,m):
        self.m=m; self.name=m.name; self.idx=ROSTER.index(m.name);self.head=m.bones.index('head');self.ids=new_rig(m)
        self.skin=color(SKINS[self.idx]);self.brow=color(BROWS[self.idx]);self.ink=color('2e1c34' if m.name in ('zongzi','xueli','tangyuan') else '391d2b')
        self.cheek,self.jaw,self.nose,self.aperture,self.tilt,self.iris,self.brow_y,self.arch,self.mw,self.open,self.curl,self.skew=LOOK[m.name]
        self.light,self.mid,self.amp=PALETTE[m.name]; self.ink_id=next(i for i,p in enumerate(m.parts) if m.mats[p['material']]['name'].endswith(('PorcelainInk','Eye_Paint')))
        a,f=m.attr(self.ink_id);v=a['POSITION']*100.;c=islands(f,len(v))
        eye=next(v[q] for q in c if len(q) in (319,372,462,207) and v[q,1].mean()>120 and v[q,2].mean()>5 and v[q,0].mean()>2.5)
        self.y0=float(eye[:,1].mean());self.eye=float(eye[:,0].mean())*.986;self.span=float(np.ptp(eye[:,0]))*(.487 if m.name in A else .476)
        a,f=m.attr(1);v=a['POSITION']*100.;head=v[islands(f,len(v))[0]]
        self.w=float(abs(head[:,0]).max());self.d=float(-head[:,2].min()/12.8)
        self.h=float((self.y0-head[:,1].min())/10.)*(1. if m.name=='guokui' else .957)
        self.top=float(head[:,1].max()-self.y0)
        if m.name in D:self.w,self.d,self.h,self.top=10.45,.993,.941,14.72
        self.mouth=-5.98*self.h + (.20 if m.name in ('youtiao','ciba','tuanzi') or m.name in D else 0.)
        self.face=Surface(m,1);self.paint=Surface(m,self.ink_id);self.sparks=Surface(m,self.ink_id+1)
    def profile(self,y):
        t=np.where(y<0,y/self.h,y*14.5/self.top);w=self.w
        width=ramp([(-10,.22),(-9.76,1.42+.31*self.jaw),(-9.13,2.88+.70*self.jaw),(-8.,4.57+self.jaw),(-6.45,6.15+.84*self.jaw+.25*self.cheek),(-4.7,7.53+.32*self.jaw+self.cheek),(-3.12,8.38+self.cheek),(-1.65,8.97+.54*self.cheek),(0,9.29 if self.name not in A else 9.48),(2.30,9.56),(4.37,9.59),(6.23,9.36),(8.54,8.75),(10.39,7.70),(12.4,5.92),(13.67,4.0),(14.35,1.89),(14.5,.22)],t)*w/9.60
        front=ramp([(-10,7.15),(-9.70,8.18),(-9.,8.97),(-8.10,9.12),(-7.18,9.29),(-6.08,9.54),(-4.45,9.82),(-2.48,10.06),(-.7,10.24),(2.2,10.51),(4.13,10.46),(6.31,10.03),(8.76,9.11),(10.57,7.8),(12.42,5.5),(13.72,3.06),(14.35,1.01),(14.50,-.74)],t)*self.d
        back=ramp([(-10,6.48),(-9.52,1.62),(-8.21,-3.76),(-6.12,-7.36),(-4.1,-10.11),(-1.1,-12.04),(2.,-12.8),(5.1,-12.4),(8.15,-11.65),(10.62,-10.31),(12.37,-8.44),(13.96,-5.01),(14.37,-2.7),(14.50,-1.24)],t)*self.d
        return width,front,back
    def relief(self,x,y):
        a=abs(x);z=y/self.h
        return self.d*(self.nose*(.65*bell(x,1.15)*bell(z+2.13,2.36)+.71*bell(x,.96)*bell(z+3.28,.83)+.19*bell(a-.82,.55)*bell(z+3.65,.57))
          +.18*bell(x,.80)*bell(z+3.77,.47)+.38*bell(x,2.11)*bell(z+5.96,.96)+.17*bell(x,1.67)*bell(z+6.17,.36)
          +.25*bell(x,2.28)*bell(z+8.42,.79)-.068*bell(x,1.48)*bell(z+7.06,.38)
          +(.31+.23*self.cheek)*bell(a-5.27,2.29)*bell(z+2.66,1.92)-.23*bell(a-self.eye,2.68)*bell(y-.1,1.7)
          +(.11+.10*self.jaw)*bell(a-self.eye,3.16)*bell(y-2.65,1.41))
    def depth(self,x,y):
        w,f,b=self.profile(y);c=np.sqrt(sat(1.-(x/w)**2))
        return (f+b)*.5+(f-b)*.5*c+self.relief(x,y)*sm(c*2.45)
    def pos(self,x,y,z):return np.stack(np.broadcast_arrays(x,y+self.y0,z),axis=-1)*.01
    def normal(self,x,y):return norm(np.stack(np.broadcast_arrays(x/(1.36*self.w),y/21.,1.),axis=-1))
    def keep_extras(self):
        m=self.m
        for si,surf in [(1,self.face),(self.ink_id,self.paint),(self.ink_id+1,self.sparks)]:
            a,f=m.attr(si);v=a['POSITION'];c=islands(f,len(v));mask=np.ones(len(v),bool)
            for k,q in enumerate(c):
                pts=v[q]*100.;x,h,z=pts.mean(0);y=h-self.y0
                if si==1:
                    if k==0 or (z>5.7 and abs(x)<8.05 and -8.3<y<3.9):mask[q]=False
                    elif abs(x)<1. and -22<y<-9.5 and np.ptp(pts[:,1])>6.5 and np.ptp(pts[:,0])<26:
                        t=pts[:,1]-self.y0;shrink=(.152 if self.name in A and self.name!='guokui' else .073)*bell(t+10.4,4.2)
                        v[q,0]*=1.-shrink;v[q,2]*=1.-shrink*.37
                        amount=sm((t+17.8)/6.8);shade=sm((t+14.1)/5.55)*(1.-.18*sm(pts[:,2]/6.))
                        cc=rgbmix(self.skin,color('b96b6b' if self.name!='guokui' else '773c33'),.48*shade)
                        a['COLOR_0'][q,:3]=linear(rgbmix(srgb(a['COLOR_0'][q,:3]),cc,amount))
                elif z>4.1 and abs(x)<9.28 and -8.42<y<5.85:
                    if self.name=='guihua' and len(q)==47 and 6.9<x<7.4:
                        v[q,2]=.01*(self.depth(pts[:,0],pts[:,1]-self.y0)+.038)
                    else:mask[q]=False
            surf.retain(a,f,mask)
        if self.sparks.count>0:
            self.sparks.commit(); idx=len(m.parts);m.parts.append({'attributes':{}})
        else:idx=self.ink_id+1
        m.parts[idx]['material']=len(m.mats)
        m.mats.append({'name':'Iris_'+self.light+'_'+self.mid,'doubleSided':True,'pbrMetallicRoughness':{'metallicFactor':0,'roughnessFactor':.85}})
        self.eye_surface=Surface(m,idx,2)
    def sculpt(self):
        r=74;k=111
        height=np.r_[ramp([(0,-10*self.h),(.12,-9*self.h),(.42,-6*self.h),(.78,-2.39*self.h),(1,0.)],seq(40))[:-1],ramp([(0,0.),(.29,3.62),(.68,10.68),(.94,self.top-.44),(1,self.top)],seq(r-39))]
        theta,y=np.meshgrid((seq(k)-.5)*2*np.pi,height);theta-=.50*np.sin(theta);cos=np.cos(theta)
        w,front,back=self.profile(y);x=w*np.sin(theta);z=(front+back)*.5+(front-back)*.5*cos+self.relief(x,y)*sm(cos*2.45)
        P=self.pos(x,y,z);raw=norm(np.cross(np.gradient(P,axis=1),np.gradient(P,axis=0)));raw[:,0]=raw[:,-1]=norm(raw[:,0]+raw[:,-1]);ab=abs(x)
        smooth=norm(np.stack([x/(1.08*self.w), (y-1.7)/15.5,(z+1.26)/10.11],axis=-1))
        N=norm(rgbmix(raw,smooth,sm((z-.92)/5.07)*(.55+.14*bell(ab,2.98)*bell(y+3.2,3.0))))
        front=sm((z+2.65)/9.3);side=1.-front
        under=sm((-y/self.h-8.36)/2.06)*sm((9.35-z)/3.17)
        shade=sat(.43*side+.32*sm((y-2.4)/4.1)+.37*under+.16*bell(ab-self.eye,2.75)*bell(y-1.44,1.33)*front)
        blush=(.23 if self.name in ('zongzi','guokui','hetao') else .31)*bell(ab-5.60,2.33)*bell(y+2.22,1.53)*front
        C=rgbmix(self.skin,color('bd6e72' if self.name!='guokui' else '843638'),shade)
        C=rgbmix(C,color('ff8e87' if self.name!='guokui' else 'b35038'),blush+.18*bell(x,1.03)*bell(y+3.22*self.h,.71)*front)
        C=rgbmix(C,color('d46768' if self.name!='guokui' else '874432'),.21*bell(x,1.77)*bell(y-self.mouth+.06,.46)*front)
        C=rgbmix(C,color('ffe5d3'),.14*bell(x,1.08)*bell(y+1.6,1.59)*front)
        nose_under=bell(x+.11,.68)*bell(y+3.76*self.h+.087*x,.32)*front
        C=rgbmix(C,color('bf6667' if self.name!='guokui' else '7d362e'),.27*nose_under)
        C=rgbmix(C,color('fff2db'),.22*bell(x-.16,.38)*bell(y+3.03*self.h,.25)*front)
        if self.name=='guokui':C=rgbmix(C,color('523039'),.57*sm((-y-7.67+.34*ab)/1.65)*front)
        a,q=self.face.patch(P,C,N,caps=True)
        w=self.amp*front*(.099*bell(ab-3.9,2.18)*bell(y-self.mouth-1.42,2.15)+(.04+.28*sat(ab/self.mw)**1.56)*bell(y-self.mouth,1.14)*bell(ab-self.mw,2.34))
        sel=w.ravel()>.0001;replace_weights(a,q[sel],self.head,[np.where(x.ravel()[sel]<0,self.ids['GrinR'],self.ids['GrinL'])],[w.ravel()[sel]])
    def eyes(self,s):
        # Lashes and cornea share a sampled hinge. At closure the lash remains above the converging sclera.
        top_pow,base_pow,ratio,slant,density=LIDS[self.idx]
        def aperture(u):
            t=u*2.-1.;x=s*(self.eye+self.span*t);lift=self.tilt*t-.008
            height=self.aperture*sat(1.-t*t)**(.633+.042*t)
            low=lift-self.aperture*sat(1.-t*t)**base_pow*(ratio-.030*t);high=lift+self.aperture*sat(1.-t*t)**top_pow*(1.-ratio+slant*t)
            shut=lift-.156*height-.153*sat(1.-t*t)
            return x,low,high,shut
        def bulge(t,y):return .101+.387*sat(1.-(t*2.-1.)**2)*sat(1.-(.78*y/self.aperture)**2)
        def closure(a,q,Y,Z):lids(a,q,self.ids,self.head,(Y.ravel()+self.y0)*.01,Z.ravel()*.01)
        u,v=np.meshgrid(seq(43),seq(16));u=u*.9994+.0003;x,lo,hi,sh=aperture(u);y=lerp(lo,hi,v);z=self.depth(x,y)+bulge(u,y)
        cx=s*(self.eye-.148);cy=.082;rx=self.iris;ry=rx*(1.10 if self.name not in ('guokui','hetao','zongzi') else 1.03)
        xx=(x-cx)/rx;yy=(y-cy)/ry;
        UV=np.stack([.5+.14*xx,.5+.23*yy],-1);AUX=np.stack([.5+.23*(sh-cy)/ry,v],-1)
        radius=np.hypot(xx,yy);inner=rgbmix(color(self.light),color(self.mid),sm((yy+.84)/.99));inner=rgbmix(inner,self.ink,sm((yy-.02)/.68));inner=rgbmix(inner,self.ink,sm((radius-.80)/.135)+.87*sm((.514-radius)/.11))
        C=rgbmix(rgbmix(color('fff7f6'),color('c297ac'),.48*sm((v-.52)/.46)),inner,sm((1.02-radius)/.09));C=rgbmix(C,color('fffdf3'),sm((.26-np.hypot(xx+.38,yy-.32))/.21))
        a,q=self.eye_surface.patch(self.pos(x,y,z),C,self.normal(x,y),UV,AUX,rev=s<0)
        closure(a,q,sh,self.depth(x,sh)+.054)
        for upper in (False,True):
            u,t=np.meshgrid(seq(43),seq(5));u=u*.9994+.0003;x,lo,hi,sh=aperture(u);base=hi if upper else lo
            b=np.sin(u*np.pi)**.65;sign=1 if upper else -1
            y=base+sign*(.135+.51*b)*t;z=self.depth(x,y)+lerp(bulge(u,base)-.036,-.061,t)
            # Outer rim of the eyelid merges below skin, inner rim blends to a warm shadow.
            C=rgbmix(self.skin,color('bf6974' if upper else 'e49787'),(1.-t)*(.48 if upper else .39)+.037)
            a,q=self.face.patch(self.pos(x,y,z),C,self.normal(x,y),rev=(s*sign<0));
            closed_y=lerp(sh,y,t);closure(a,q,closed_y,self.depth(x,closed_y)+lerp(.094,-.061,t))
            u,t=np.meshgrid(seq(49),seq(4));u=u*.9994+.0003;x,lo,hi,sh=aperture(u);base=hi if upper else lo;b=np.sin(u*np.pi)**.62
            if upper:
                thickness=.017+density*b+.148*sm((u-.32)/.57)
                C=rgbmix(self.ink,color('5e3140'),.48*sm((t-.47)/.55)+.24*sm((.19-u)/.18))
            else:
                thickness=.011+.052*b+.091*sm((u-.58)/.36)
                C=rgbmix(color('ba7064'),self.ink,.76*sm((u-.26)/.69))
            off=sign*thickness*(t-(.45 if upper else .42))
            y=base+off;z=self.depth(x,y)+bulge(u,base)+.047+.037*np.sin(t*np.pi)
            a,q=self.paint.patch(self.pos(x,y,z),C,self.normal(x,y),rev=(s*sign<0))
            cy=sh+off*(.816 if upper else .53);closure(a,q,cy,self.depth(x,cy)+(.212 if upper else .138)+.019*np.sin(t*np.pi))
        # Swept outer flicks are flattened wedges, with the first row following the lid tangent.
        feminine=self.name not in ('zongzi','guokui','hetao','youtiao')
        for i,(u0,reach,lift,root) in enumerate([(.821,.77,.57,.311),(.934,.76,.425,.217),(.75,.38,.47,.151)]):
            if i>0 and not feminine:continue
            u,t=np.meshgrid(seq(13),seq(3));j=lerp(u0,.999,u);x,lo,hi,sh=aperture(j)
            if not feminine:reach*=.81;lift*=.65
            x+=s*reach*u**1.58;delta=lift*u**1.84+root*(1.-u)**1.36*(t-.25)
            y=lerp(hi,aperture(u0)[2]-.275,u)+delta;z=self.depth(x,y)+lerp(bulge(j,hi)+.107,.152,u)
            a,q=self.paint.patch(self.pos(x,y,z),self.ink,self.normal(x,y),rev=s<0)
            cy=sh+delta*.62;closure(a,q,cy,self.depth(x,cy)+.247)
        u,t=np.meshgrid(seq(33),seq(3));uu=u*.782+.094;x,lo,hi,sh=aperture(uu)
        y=hi+.453+.117*np.sin(u*np.pi)+(t-.5)*.084*np.sin(u*np.pi)**.66;z=self.depth(x,y)+.069
        a,q=self.paint.patch(self.pos(x,y,z),rgbmix(color('bc7166'),self.skin,.46*(1.-np.sin(u*np.pi))),self.normal(x,y),rev=s<0)
        cy=lerp(y,sh,.48);closure(a,q,cy,self.depth(x,cy)+.069)
        # Brows blend a shallow arch with each character's original canthus direction.
        u,t=np.meshgrid(seq(35),seq(4));x=s*(self.eye+self.span*lerp(-.86,1.17,u))
        brow_height=(.475 if self.name in ('youtiao','guokui') else .391 if self.name in ('zongzi','hetao') else .242)
        width=brow_height*(.29+.71*sm(u/.12))*(1.-u**1.43)**.61+.009
        y=self.brow_y+self.arch*np.sin(u*np.pi)+self.tilt*(u-.42)*2.76+.062*s+(t-.5)*width-.158*sm((u-.74)/.26)
        z=self.depth(x,y)+.112+.049*np.sin(t*np.pi)
        a,q=self.paint.patch(self.pos(x,y,z),rgbmix(self.brow,self.skin,.14*(1.-np.sin(u*np.pi))),self.normal(x,y),rev=s<0)
        f=(.26+.51*bell(u-.31,.48))*(1. if s<0 else .75);replace_weights(a,q,self.head,[self.ids['WarmBrow']],[f.ravel()])
    def lips(self):
        def sheet(u,t):
            w=2.*u-1.;b=sat(1.-w*w)**.77;x=self.mw*w
            line=self.mouth+self.curl*w**2+self.skew*w-.015*bell(w,.284)+.014*bell(abs(w)-.46,.27)
            gap=(.058+.012*bell(w,.33)+self.open)*b+.009
            return x,line+.36*gap,line-.64*gap,b
        def draw(target,x,y,z,C,reverse=False):
            a,q=target.patch(self.pos(x,y,z),C,self.normal(x,y),rev=reverse);expression(a,q,self.ids,self.head,self.amp,self.mw*.01)
        # Velvet upper lip and the reflected colour along the lower plane are separate articulated strips.
        u,t=np.meshgrid(seq(39),seq(5));x,top,bottom,b=sheet(u,t)
        for sign,base in [(1,top),(-1,bottom)]:
            width=(.219 if sign>0 else .241)*b*(1.-.26*bell(u-.5,.099))+.016
            y=base+sign*width*t;z=self.depth(x,y)+lerp(.105,-.046,t)+.042*b*np.sin(t*np.pi)
            C=rgbmix(color('bb6260' if sign>0 else 'f59f91'),self.skin,.25+.74*sm(t))
            if self.name=='guokui':C*=np.array([.75,.73,.72])
            draw(self.face,x,y,z,C,sign<0)
        u,t=np.meshgrid(seq(39),seq(6));x,top,bottom,b=sheet(u,t);y=lerp(bottom,top,t)
        C=rgbmix(color('70313e'),color('a04845'),.32*sm(1-t)+.21*bell(u-.53,.23))
        if self.open>.34:C=rgbmix(C,color('f58587'),sm((.51-t)/.32)*bell(u-.47,.31))
        draw(self.paint,x,y,self.depth(x,y)+.166,C)
        if self.open>.36:
            u,t=np.meshgrid(seq(30),seq(3));u=.115+.77*u;x,top,bottom,b=sheet(u,t);y=lerp(bottom,top,.661+.18*t+.023*bell(u-.47,.31));draw(self.paint,x,y,self.depth(x,y)+.197,color('fff4e8'))
        u,t=np.meshgrid(seq(15),seq(3));u=.288+.246*u;x,top,bottom,b=sheet(u,t);y=bottom-.114*b+(t-.5)*.044*np.sin((u-.288)/.246*np.pi);draw(self.face,x,y,self.depth(x,y)+.168,color('ffdfcb'))
    def make(self):
        self.keep_extras();self.sculpt();self.eyes(-1);self.eyes(1);self.lips();
        for surf in [self.face,self.paint,self.eye_surface]:surf.commit()
        return self.y0*.01

def edit_face(m):
    face=Portrait(m);m.sculpt=face;return face.make()

