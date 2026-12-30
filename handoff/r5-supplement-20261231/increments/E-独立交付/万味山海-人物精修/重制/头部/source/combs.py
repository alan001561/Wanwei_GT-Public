"""Sweep asymmetric leaf sections along transported frames, with hand-placed splits in the fringe and crown."""
from face import *

def path(ctrl,n):
    p=np.array(ctrl,'d');count=len(p);t=seq(n)*(count-1);i=np.minimum(t.astype(int),count-2);v=(t-i)[:,None]
    tangent=np.gradient(p,axis=0)*.88
    return lerp(p[i],p[i+1],sm(v)) + v*(1.-v)*((1.-v)*tangent[i]-v*tangent[i+1])

def orient(curve,hint,spin):
    motion=norm(np.gradient(curve,axis=0));u=np.zeros_like(motion);last=np.array(hint,dtype='d')
    for i,h in enumerate(motion):
        proj=last-h*np.dot(h,last)
        if np.linalg.norm(proj)<.017:proj=np.cross(h,[.04,.34,.9])
        u[i]=last=norm(proj)
    angle=seq(len(curve))[:,None]*spin
    along=np.cross(motion,u);side=u*np.cos(angle)+along*np.sin(angle)
    return side,norm(np.cross(motion,side))

class Combs:
    def __init__(self,m):
        self.m=m;self.s=m.sculpt;self.surface=Surface(m,2);self.count=0
        self.root=color('343348');self.mid=color('485363');self.tip=color('428f80')
    def ribbon(self,ctrl,width,pigment=1.,tip=.0,flat=.33,spin=.0,hint=(1,0,0),rows=19,cols=10,tail=False,thin=False,vert=None,attrs=None):
        # Front-side axis +Z. Broadest point falls above the midline, rear side is intentionally shallow.
        m=self.m;seed=self.count*7.191;self.count+=1
        curve=path(ctrl,rows) if vert is None else np.asarray(vert,'d')
        rows=len(curve);U,V=orient(curve,hint,spin)
        a,t=np.meshgrid(seq(cols+1)*np.pi*2.,seq(rows));sine=np.sin(a);cos=np.cos(a)
        span=ramp([(0,.34),(.17,.79),(.37,1.),(.61,.83),(.78,.53),(.93,.158),(1.,.012)],t)
        if thin:span=span**.65
        if tail:span=ramp([(0,.37),(.22,.92),(.47,1.),(.66,.75),(.823,.50),(.924,.25),(1.,.012)],t)
        bias=.146*np.sin(t*4.75+seed)*sine*sine
        w=width*span*(.985+.056*np.sin(t*8.+seed));rx=w*(cos+bias)
        rz=w*flat*sine*(.84+.15*np.cos(3.*a+.713*t+seed)+.15*np.sin(a))
        P=curve[:,None,:]+U[:,None,:]*rx[...,None]+V[:,None,:]*rz[...,None]
        cut=norm(np.cross(np.gradient(P,axis=1),np.gradient(P,axis=0)))
        cut[:,0]=cut[:,-1]=norm(cut[:,0]+cut[:,-1]);broad=norm(U[:,None,:]*cos[...,None]*.42+V[:,None,:]*sine[...,None])
        N=norm(cut*.54+broad*.46)
        # Wide, subtracted planes alternate with smaller highlights. Narrow strips retain a solid base colour at distance.
        C=rgbmix(self.root,self.mid,sat(.37+.74*np.sin(np.pi*t)-.19*sm((t-.51)/.33)))
        C=rgbmix(C,self.tip,tip*sm((t-.565)/.39))
        streak=.066*np.cos(a*2.+seed+t*.65)+.062*np.cos(a*4.-t*1.78)
        edge=sm((abs(cos)-.69)/.25)
        C=C*(pigment*(1.+streak-.215*edge))[...,None]+np.array([.012,.028,.048])*np.maximum(.0,sine)[...,None]
        uv=np.stack([a/(2*np.pi)+(seed*.33)%1.,t],axis=-1)
        a,q=self.surface.patch(self.s.pos(*P.transpose(2,0,1)),C,N,uv,caps=True)
        if tail:
            t=t.ravel();root=sm((t-.034)/.235);end=sm((t-.497)/.263)
            replace_weights(a,q,self.s.head,[m.bones.index('ponytail'),m.bones.index('tail_tip')],[root*(1.-end),root*end])
        if attrs is not None:
            for key in ['JOINTS_0','WEIGHTS_0']:
                a[key][:]=np.repeat(attrs[key],cols+1,axis=0)
    def zongzi(self):
        m=self.m;a,f=m.attr(2);v=a['POSITION'];comp=islands(f,len(v));mask=np.zeros(len(v),bool)
        for i in range(14):
            q=comp[i];mask[q]=True;cc=srgb(a['COLOR_0'][q,:3]);a['COLOR_0'][q,:3]=linear(sat(cc*.47+color('2e384e')*.68))
        self.surface.retain(a,f,mask)
        # Crown, temple and ear. A small stagger separates the sides and lets both earrings read in profile.
        for s in (-1,1):
            def add(ctrl,*args,**kw):self.ribbon([(x*s,y,z) for x,y,z in ctrl],*args,**kw)
            for j in range(4):
                ph=j*2.36;extra=.57*np.sin(j*1.7+s)
                add([(s*(-.54)+.4,14.9,.21-j*1.52),(5.6,12.86-j*.047,4.8-j*1.53),(8.84,10.39,4.74-j*1.36),
                    (10.19+.47*extra,7.31+.42*j,3.52-j*1.75),(10.98+.92*np.sin(ph),4.49+.91*j+extra,1.41-j*2.03),(10.34+.38*j+extra,2.53+1.25*j,-.88-j*1.94)],2.09+.17*np.sin(j+1),.91+.07*np.sin(j*2.01),.18,.50,.237*s,(.36*s,.21,1.))
            add([(3.81,12.55,4.12),(7.42,9.63,4.64),(9.77,5.28,4.89),(9.95,1.22,4.96),(9.06,-2.56,5.56),(9.31,-4.46+.40*s,5.05)],1.57,.88,.36,.512,-.24*s)
            add([(5.18,11.78,6.29),(7.43,8.22,7.84),(8.51,3.94,7.16),(8.69,.19,6.91),(8.08,-1.83,7.37),(7.63,-2.61+.43*s,8.45)],1.126,1.06,.56,.396,.23*s)
            add([(8.4,7.02,6.11),(9.45,3.77,5.93),(9.62,-.03,5.69),(8.86,-2.02,6.38),(8.57,-4.02,7.16)],.36,1.17,.39,.54,.17*s,cols=6)
            add([(9.13,5.51,4.49),(10.02,2.39,4.94),(10.18,-.27,4.68),(9.63,-2.58,4.36),(10.32,-4.67+.48*s,4.96)],.124,1.21,.75,.64,.17*s,cols=5,thin=True)
            add([(7.58,7.74,7.17),(8.47,4.03,7.62),(8.19,1.22,7.47),(7.75,.11,7.82),(7.61,-1.64+.37*s,8.6)],.16,1.41,.34,.61,.11*s,cols=5,thin=True)
        # A diagonal part and leaf-shaped forelocks deliberately echo the high knot.
        fringe=[
          ([(-1.8,14.75,-1.6),(-2.48,13.04,5.13),(-4.99,10.23,8.08),(-7.29,6.21,8.2),(-9.84,3.38,6.84),(-11.53,3.38,4.77)],2.39,.97,.87,.44,-.21),
          ([(-1.0,14.63,-.69),(-2.31,12.44,6.83),(-4.52,9.48,9.4),(-6.86,5.76,9.22),(-7.58,2.66,8.27),(-7.33,.54,8.33)],1.79,1.09,.38,.37,-.35),
          ([(-1.33,14.75,1.69),(-.95,12.6,7.88),(-2.86,9.13,10.63),(-4.82,6.06,10.61),(-5.98,3.50,9.88),(-6.91,2.44,10.)],1.80,1.05,.23,.34,-.18),
          ([(-.83,14.85,-1.91),(3.73,13.53,4.1),(6.87,10.56,7.16),(8.77,7.33,6.55),(10.88,5.21,4.58),(12.22,5.59,3.22)],2.05,.98,.68,.482,.29),
          ([(-1.19,14.63,.68),(2.37,13.,6.65),(5.16,9.37,9.18),(6.99,6.35,9.32),(8.15,3.55,8.43),(8.05,1.24,8.15)],2.26,1.10,.49,.390,.16),
          ([(-1.59,14.42,1.63),(.27,12.52,7.62),(2.67,9.26,10.63),(4.79,6.31,10.52),(5.41,3.95,10.13),(6.2,2.25,9.54)],1.672,1.012,.22,.42,.30),
          ([(-1.64,13.95,3.67),(-1.77,11.47,9.03),(-.12,8.94,11.31),(1.34,6.17,11.49),(1.63,3.34,11.05),(.92,.61,11.13)],2.04,1.144,.29,.37,.24),
          ([(-2.08,12.96,6.9),(-1.78,10.32,10.22),(-1.57,7.95,11.42),(-.55,5.52,11.68),(-.41,2.88,11.19),(-.89,1.45,11.2)],.75,1.07,.39,.41,-.19),
          ([(-.33,11.66,9.63),(1.64,9.24,11.26),(3.63,6.65,11.28),(4.25,4.03,10.87),(4.70,3.02,10.61)],.41,1.23,.34,.42,-.17),
          ([(-3.21,11.72,8.85),(-4.41,9.16,10.33),(-6.97,6.56,9.91),(-9.15,4.17,8.06),(-11.14,3.17,6.5)],.52,1.21,.66,.39,.27),
          ([(2.63,12.3,8.46),(5.38,9.55,10.17),(7.56,7.43,9.25),(8.98,5.12,7.58),(10.36,3.92,6.08)],.47,1.18,.56,.52,.25)]
        for i,(ctrl,width,pigment,tip,flat,spin) in enumerate(fringe):
            self.ribbon(ctrl,width,pigment,tip,flat,spin,rows=25,cols=10 if width>1 else 7)
            if i in (0,1,2,4,6,7,8,9,10):
                side=-1 if i in (1,2,6,8,9) else 1
                path2=[(x+side*(.18+.52*np.sin(np.pi*(j+1)/len(ctrl)))*width,y-.46*j/len(ctrl),z+width*.307+.033) for j,(x,y,z) in enumerate(ctrl)]
                p=path2[-1];path2[-1]=(p[0]+.70*side,p[1]-.637-.45*np.sin(i*2.),p[2]+.34)
                self.ribbon(path2,.117+.038*np.cos(i),pigment*1.27,tip+.07,.57,spin*.43,rows=20,cols=5,thin=True)
        # Ponytail sections fan out from the existing tie, flatten on the return and finish at different lengths.
        for j in range(13):
            ph=j*2.*np.pi/13.;c=np.cos(ph);s=np.sin(ph);sw=1.84*np.sin(ph*3.11)
            ctrl=[(1.21+2.36*c,13.26,-7.25+1.86*s),(3.36+3.13*c,19.07+c*1.17,-11.93+3.03*s),
                (8.47+3.65*c,19.94+c*1.99,-16.85+3.73*s),(14.6+c*4.66,13.93+c*2.34,-20.88+s*4.6),
                (20.18+c*5.79,1.34+c*1.91+2.62*s,-22.31+s*5.12),(29.11+c*6.58,-8.78+3.67*s+1.36*c,-24.02+s*6.11),
                (39.18+c*6.43,-16.09+s*5.+1.89*c+sw,-22.91+s*5.57),(43.31+c*5.37,-24.36+4.36*s+3.10*c+2.31*sw,-19.92+3.63*s),
                (39.38+5.77*c+sw,-32.21+5.62*c+3.84*s+2.36*sw,-15.43+3.41*s+sw),(32.18+c*8.46+sw,-34.56+6.74*c+2.41*s+2.62*sw,-13.59+4.64*s)]
            if j in (0,5,9):
                ctrl=ctrl[:6]+[(39.+5.*c,-9.12+sw-2.36*j/2.,-22.+3.44*s),(44.26+6.5*c,-8.39+sw-1.92*j,-20.77+2.85*s),(47.66+6.73*c,-5.31-2.42*j,-18.13+1.64*s)]
            self.ribbon(ctrl,2.96+.38*np.sin(ph*4.),.97+.17*np.sin(ph*5.),.9 if j%4==2 else .33,.451,.52+ph*.094,hint=(.74,0.,-.68),rows=34,cols=10,tail=True)
            if j%2==0 or j in (1,3):
                second=[(x+(1.43+.63*np.sin(ph))*np.sin(k*.9+ph),y+.443*np.cos(k*.4)+1.27*s,z+1.21+1.58*s) for k,(x,y,z) in enumerate(ctrl)]
                second=[tuple(lerp(np.array(p),np.array(q),sm(i*.36))) for i,(p,q) in enumerate(zip(ctrl,second))]
                self.ribbon(second,.581,.98+.35*np.cos(ph*3.),.83,.347,.39,hint=(1.,0.,.21),rows=32,cols=7,tail=True)
                outer=[(x+1.48*np.sin(k*.67+ph)+c*1.66,y+1.43*np.sin(k*.46+ph),z+1.79*s) for k,(x,y,z) in enumerate(second)]
                outer=[tuple(lerp(np.array(p),np.array(q),sm(i*.19)*.84)) for i,(p,q) in enumerate(zip(ctrl,outer))]
                self.ribbon(outer,.163,1.449,.79,.53,-.32,hint=(1.,0.,.21),rows=35,cols=5,tail=True,thin=True)
        self.surface.commit()
        return {'custom_sweeps':self.count,'retained_cap_and_nape':14,'texcoord':'TEXCOORD_0','vertices':self.surface.count}
    def restyle(self,a,grid,ci):
        # Recover each individual guide from the old ring centres. Rebuild sections using a transported frame.
        m=self.m;P=a['POSITION'][grid]*100.;P[:,:,1]-=self.s.y0
        pigment=srgb(a['COLOR_0'][grid,:3]);center=P.mean(1);radius=P-center[:,None,:];r=len(P);t=seq(r)
        widths=np.sort(np.linalg.norm(radius,axis=-1),axis=1)[:,-2:];width=float(np.max(widths.mean(1)))
        if width<.36 or width>4.8 or center[0,1]-center[-1,1]<3.68:return False
        face=bool(center[:,2].max()>8.1 and np.min(center[:,1])>-6.3)
        side=float(np.sign(center[-1,0]));seed=ci*1.177+self.s.idx*.9
        if m.name in B:width*=1.09
        ctr=center.copy();body=sm((t-.24)/.68)
        ctr[:,0]+=(.378*np.sin(seed)+.37*side*np.sin(5.*t+seed))*body
        ctr[:,2]+=(.29+.32*np.cos(seed))*np.sin(t*np.pi)+(.21 if face else .0)*body
        ctr[:,1]-=body*(.345+.638*np.sin(seed)+(.462 if face else .0))
        # Reserve the pupil silhouette and a margin at either outer canthus.
        z=ctr[:,1];x=np.abs(ctr[:,0]);e=self.s.eye
        trim=bell(x-e,2.1)*sm((3.22-z)/2.26)*sm((z+1.2)/3.2)
        ctr[:,1]+=trim*1.23
        def clear_eye(pts,margin):
            # Keep side locks outside the eyelid arcs while permitting a long split at the nose bridge.
            xx=abs(pts[:,0]);yy=pts[:,1];d=xx-self.s.eye
            adj=sm((pts[:,2]-5.)/2.)*sm((2.95-yy)/1.6)*sm((yy+2.68)/1.63)
            inside=sat(1.-(d/(self.s.span+margin))**2)**.58
            pts[:,1]+=adj*inside*np.maximum(.0,2.58-yy)*.81
            pts[:,0]+=adj*np.sign(pts[:,0])*np.sign(d)*inside*.26
        clear_eye(ctr,.36)
        self.root=pigment[:max(1,r//7)].mean((0,1))*.96
        self.mid=pigment[r//4:3*r//5].mean((0,1))*.993
        self.tip=pigment[-2:].mean((0,1))
        keyframes={k:a[k][grid[:,0]] for k in ['JOINTS_0','WEIGHTS_0']}
        horizontal=radius[2,np.argmax(abs(radius[2,:,0]))];horizontal=norm(horizontal)
        if horizontal[0]<0:horizontal*=-1
        horizontal=norm(horizontal*.74+np.array([.26,.0,.0]))
        self.ribbon(None,width*.912,1.036,.93,.401+.06*np.sin(seed),.35*np.sin(seed*1.5),horizontal,cols=10,vert=ctr,attrs=keyframes)
        if (face or ci%3==1) and width>.64:
            direction=1 if np.sin(seed*2.3)>.0 else -1
            U,V=orient(ctr,horizontal,.35*np.sin(seed*1.5));V*=np.sign(np.mean(V[:,2])+.0001)
            b=np.sin(t*np.pi)**.63
            stray=ctr+U*(width*direction*(b*.45+body*.16))[:,None]+V*(width*(.026+.33*b))[:,None]
            stray[:,0]+=.51*direction*body**2;stray[:,1]-=(.12+.42*np.sin(seed))*body**1.62
            clear_eye(stray,.28)
            strand_width=min(.49,.201*width)
            self.ribbon(None,strand_width,1.069,.81,.47,.44*np.sin(seed*1.71),horizontal,cols=7,vert=stray,attrs=keyframes)
            if ci%3==0 and width>1.1 and face:
                fly=ctr+U*(width*direction*(-.59*b-.066*body))[:,None]+V*(width*(.36*b))[:,None]
                fly[:,0]-=direction*(.48+.26*np.sin(seed))*body**1.76;fly[:,1]-=.31*body
                clear_eye(fly,.19)
                self.ribbon(None,.108,1.138,.79,.57,.18,horizontal,cols=5,vert=fly,attrs=keyframes,thin=True)
        return True
    def candied(self):
        # Both outfits share the same new face and fringe, including the gaps between the twin buns and bangs.
        self.root=color('472837');self.mid=color('754549');self.tip=color('9e4844')
        for s in (-1,1):
            def add(ctrl,*args,**kw):self.ribbon([(x*s,y,z) for x,y,z in ctrl],*args,**kw)
            add([(1.25,14.9,1.7),(6.1,12.3,5.3),(9.64,7.1,5.91),(10.27,1.52,5.86),(9.65,-3.29,6.22),(9.36,-5.60,5.22)],1.92,.86,.58,.48,.34*s)
            add([(4.21,13.6,5.35),(8.25,8.34,7.73),(9.77,3.29,7.42),(9.3,-1.28,7.75),(8.45,-3.01,8.14),(6.7,-3.32+.31*s,8.92)],1.53,1.10,.71,.48,.20*s)
            add([(6.02,11.85,6.66),(8.35,7.53,8.09),(8.56,2.79,8.23),(8.28,-.72,8.49),(7.38,-2.88,8.82)],.43,1.26,.76,.56,.21*s)
            add([(8.62,6.31,7.71),(9.24,2.72,8.04),(8.92,-.63,8.32),(7.81,-3.01,8.54),(6.28,-3.79,8.99)],.128,1.29,.77,.57,.21*s,cols=6,thin=True)
            for j in range(3):
                add([(-1.21*s,15.37,1.33-j*.4),(1.87+j*.7,13.91,7.27-.77*j),(4.49+1.28*j,10.03,10.86-j*1.29),(6.18+1.54*j,6.72,10.24-1.18*j),(7.29+1.33*j,3.71+.33*j,9.32-j*1.55),(8.01+1.23*j,1.42+.78*j,8.53-j*1.65)],2.19-.14*j,.99+.04*j,.74,.411,-.28*s)
        for i,(ctrl,w,pigment) in enumerate([
           ([(-1.17,15.3,1.09),(-1.62,12.64,7.41),(-2.47,9.51,11.29),(-4.38,6.26,11.19),(-6.59,4.18,10.34),(-8.36,3.91,9.21)],2.34,1.05),
           ([(-.83,15.24,2.23),(-1.62,12.2,8.81),(-1.29,8.87,11.67),(-.11,5.49,12.04),(1.2,3.16,11.59),(2.87,2.23,11.38)],2.17,1.11),
           ([(-.64,15.07,2.38),(.94,12.04,8.77),(2.35,8.87,11.03),(2.99,5.97,11.51),(4.45,3.78,11.35),(5.71,3.17,10.65)],1.57,.98),
           ([(-.84,13.26,7.43),(-1.77,10.36,11.16),(-2.06,7.3,11.91),(-1.26,4.26,11.78),(.43,2.46,11.59)],.66,1.15),
           ([(-1.67,11.17,10.26),(-3.24,8.67,11.76),(-4.03,6.64,11.72),(-5.67,4.42,10.83),(-7.75,3.56,9.98)],.43,1.21),
           ([(-.68,11.61,10.04),(.49,9.49,11.81),(1.01,6.88,12.3),(1.4,4.61,12.21),(3.56,2.43,11.81)],.178,1.32),
           ([(-2.04,10.58,10.96),(-2.49,8.17,11.83),(-2.91,6.17,11.97),(-3.73,4.23,11.64),(-5.32,3.14,11.06)],.139,1.30)]):
            self.ribbon(ctrl,w,pigment,.52,.422,.223*np.sin(i),rows=24,cols=10 if i<3 else 7)
