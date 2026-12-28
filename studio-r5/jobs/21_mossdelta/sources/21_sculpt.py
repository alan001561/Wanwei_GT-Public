"""21 · 泽上百工。米制 Y 向上；面索引按 Godot 顺时针。除标准库外只用 numpy。"""
from __future__ import annotations
from pathlib import Path
import struct, random, json, math, hashlib
from math import pi, sin, cos, sqrt, atan2, exp
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "project/districts/glass_deep/21_mossdelta/craft"
TAU = 2*pi
def v(*xyz): return np.asarray(xyz, dtype=float)
def unit(a): return a / max(1.e-12, np.linalg.norm(a))
def mul(hexcode, s=1):
    if isinstance(hexcode, str):
        c = np.array(tuple(bytes.fromhex(hexcode)), dtype=float)/255
    else:
        c = np.asarray(hexcode,dtype=float)
    return np.clip(c*s,0,1)
def arc(c,r,t): return np.asarray(c)+v(cos(t)*r,0,sin(t)*r)

W,REED,STONE,LEAF,IRON,GLOW,POT,SILK,FISH,FIRE,WICK = range(11)
PAL = ["湿木","竹篾","片岩","水叶","铜扣","灯纸","釉陶","布","鳞","炭火","亮苔"]

class Form:
    def __init__(self, name, zh):
        self.name, self.zh = name, zh
        self.p, self.n, self.c, self.uv, self.idx = [], [], [], [], []

    def dot(self, p, n, c, k, uv=(0,0)):
        self.p.append(p)
        self.n.append(n)
        self.c.append((*mul(c),k/15))
        self.uv.append(uv)
        return len(self.p)-1

    def cell(self,a,b,c,d, flip=False):
        if flip: self.idx.extend((a,c,b,a,d,c))
        else: self.idx.extend((a,b,c,a,c,d))

    def panel(self,a,b,c,d,clr,k=W,uv=None):
        a,b,c,d = map(np.asarray, (a,b,c,d))
        n = unit(np.cross(c-a,b-a)+np.cross(d-a,c-a))
        if not np.linalg.norm(n): return
        i = len(self.p)
        u,h = np.linalg.norm(b-a),np.linalg.norm(d-a)
        if uv is None: uv = ((0,0),(u,0),(u,h),(0,h))
        for j,p in enumerate((a,b,c,d)): self.dot(p,n,clr,k,uv[j])
        self.cell(i,i+1,i+2,i+3)

    def sweep(self, pts, rad, clr, k=REED, seg=7, closed=False, cap=True):
        pts = np.array(pts,dtype=float)
        m = len(pts)
        rs = np.broadcast_to(rad, (m,))
        t = unit(pts[1]-pts[0])
        side = unit(np.cross(t, v(0,1,0) if abs(t[1])<0.95 else v(1,0,0)))
        start = len(self.p)
        length = 0.
        for j,p in enumerate(pts):
            if j: length += np.linalg.norm(p-pts[j-1])
            t = unit(pts[(j+1)%m if closed else min(j+1,m-1)] - pts[(j-1)%m if closed else max(j-1,0)])
            side = unit(side - t*np.dot(side,t))
            up = np.cross(t,side)
            for l in range(seg):
                a = TAU*l/seg
                n = side*cos(a)+up*sin(a)
                self.dot(p+n*rs[j],n,clr,k,(length,l*TAU*rs[j]/seg))
        for j in range(m if closed else m-1):
            for l in range(seg):
                a = start+j*seg
                b = start+((j+1)%m)*seg
                l2 = (l+1)%seg
                self.cell(a+l,b+l,b+l2,a+l2)
        if not closed and cap:
            for j,d in [(0,1),(m-1,-1)]:
                a = start+j*seg
                n = unit(pts[j]-pts[j+d])
                center = self.dot(pts[j],n,clr,k)
                for l in range(seg):
                    b = a+l
                    c = a+(l+1)%seg
                    self.idx.extend((center,b,c) if d>0 else (center,c,b))

    def ring(self,p,r,rad,c,k=REED,m=22,seg=6):
        self.sweep([arc(p,r,TAU*j/m) for j in range(m)],rad,c,k,seg,True)

    def pot(self,p,profile,clr,k=POT,m=20,rough=0,side=1.0):
        # 剖面由下到上，可沿内壁折返；尖端用小封口圈避免退化面。
        start = len(self.p)
        for j,(h,r) in enumerate(profile):
            dy,dr = np.subtract(profile[min(j+1,len(profile)-1)],profile[max(0,j-1)])
            for l in range(m):
                a = TAU*l/m
                rr = r*(1+rough*(0.41*sin(3*a+0.5*h)+0.37*sin(5*a+h)+0.22*sin(8*a-h)))
                normal = unit(v(dy*cos(a),-dr,dy*sin(a)/side))
                self.dot(v(*p)+v(rr*cos(a),h,rr*sin(a)*side),normal,mul(clr,1+0.04*sin(l*2.6+j)),k,(a*r,h))
        for j in range(len(profile)-1):
            for l in range(m):
                a = start+j*m+l
                b = start+j*m+(l+1)%m
                self.cell(a,b,b+m,a+m)

    def oval(self,c,r,clr,k=LEAF,m=12,q=6,tip=0,lean=0):
        start = len(self.p)
        for j in range(q+1):
            theta = -pi/2+0.012+(pi-0.024)*j/q
            for l in range(m):
                a = l*TAU/m
                n = v(cos(a)*cos(theta),sin(theta),sin(a)*cos(theta))
                s = np.asarray(r)*n
                s[1] += tip*n[0]+lean*n[2]
                self.dot(v(*c)+s,unit(n/r),mul(clr,0.87+0.13*n[1]),k,(l/m,j/q))
        for j in range(q):
            for l in range(m):
                a = start+j*m+l
                b = start+j*m+(l+1)%m
                self.cell(a,b,b+m,a+m)
        for j in [0,q]:
            a = start+j*m
            for i in range(1,m-1):
                self.idx.extend((a,a+i+1,a+i) if j==0 else (a,a+i,a+i+1))

    def beam(self,a,b,width,depth,clr,k=W,chamfer=.12):
        # 纵纤维端头斜削。梁轴水平时 depth 是竖向高度。
        a,b = v(*a),v(*b)
        direction = unit(b-a)
        u = unit(np.cross(direction, v(0,1,0) if abs(direction[1])<.98 else v(0,0,1)))
        w = np.cross(direction,u)
        f = 1-chamfer
        rim = [(1,f),(f,1),(-f,1),(-1,f),(-1,-f),(-f,-1),(f,-1),(1,-f)]
        off = [u*x*width*.5+w*y*depth*.5 for x,y in rim]
        for j in range(8):
            e = off[j]
            g = off[(j+1)%8]
            self.panel(a+e,b+e,b+g,a+g,mul(clr,1 if j%2 else 1.11),k)
        for j,p in enumerate((a,b)):
            for l in range(1,7):
                i = len(self.p)
                for h in (0,l,l+1):
                    self.dot(p+off[h],direction*(j*2-1),mul(clr,.78),k,rim[h])
                self.idx.extend((i,i+1,i+2) if j==0 else (i,i+2,i+1))

    def transform(self,first,mat,offset):
        self.p[first:] = list((np.array(self.p[first:])@mat.T)+offset)
        self.n[first:] = list(np.array(self.n[first:])@mat.T)

    def save(self):
        p,n,uv,c = [np.asarray(a,dtype="<f4") for a in (self.p,self.n,self.uv,self.c)]
        idx = np.asarray(self.idx,dtype="<i4").reshape(-1,3)
        tri = p[idx]
        assert len(n)==len(p) and np.isfinite(p).all() and np.isfinite(uv).all()
        assert np.max(np.abs(np.linalg.norm(n,axis=1)-1))<1.e-4, self.name
        normals = np.cross(tri[:,2]-tri[:,0],tri[:,1]-tri[:,0])
        good = np.linalg.norm(normals,axis=1)>1.e-10
        reverse = np.sum(normals*np.mean(n[idx],axis=1),axis=1)<0
        idx[reverse] = idx[reverse][:,[0,2,1]]
        idx = idx[good]
        data = struct.pack("<4sII",b"Z21B",len(p),idx.size)+p.tobytes()+n.tobytes()+uv.tobytes()+c.tobytes()+idx.tobytes()
        path = OUT/f"21_{self.name}.m21"
        path.write_bytes(data)
        return {"key": self.name, "title": self.zh,"triangles":len(idx),"vertices":len(p),
                "min":p.min(axis=0).round(5).tolist(),"max":p.max(axis=0).round(5).tolist(),
                "materials":[PAL[i] for i in sorted(set(np.round(c[:,3]*15).astype(int)))],
                "sha256":hashlib.sha256(data).hexdigest()}

def trap(fine=True):
    a = Form("trap" if fine else "trap_lo","倒须双口竹虾笼")
    # 笼身沿 X，纵篾轻拱，压一挑一，两侧倒须收束向内。
    n = 28 if fine else 14
    def r(x): return .247-.041*(x/.57)**4
    def p(x,theta,rr): return (x,.247+rr*cos(theta),rr*sin(theta))
    def hoop(x,rr,g,c):
        a.sweep([p(x,j*TAU/n,rr) for j in range(n)],g,c,REED,6 if fine else 4,True)
    for j in range(n):
        t = TAU*j/n
        xs = np.linspace(-.57,.57,13 if fine else 6)
        a.sweep([p(x,t,r(x)+.0025*cos(pi*i+j*pi)) for i,x in enumerate(xs)],
                .008 if fine else .011,mul("cc9342",.9+.08*sin(j*1.7)),REED,5 if fine else 4)
    for j,x in enumerate(np.linspace(-.558,.558,13 if fine else 6)):
        a.sweep([p(x,i*TAU/n,r(x)+.006*cos((i+j)*pi)) for i in range(n)],.0065,
                "e3bb70" if j%3 else "75412a",REED,5 if fine else 4,True)
    for x in (-.57,-.34,0,.34,.57): hoop(x,r(x)+.009,.014,"aa682c")
    for side in (-1,1):
        for j in range(n):
            t = TAU*j/n
            a.sweep([p(.564*side,t,.21),p(.48*side,t+.09,.112),p(.346*side,t+.18,.061)],
                    [.007,.006,.004],"d6a861",REED,4)
        hoop(.35*side,.063,.008,"713822")
        for d in range(3 if fine else 1): hoop(side*(.327+d*.013),.257,.006,"a44526")
    a.sweep([(-.338,.502,0),(-.25,.558,0),(0,.592,0),(.25,.558,0),(.338,.502,0)],.013,"653726")
    a.sweep([(-.14,.575,0),(-.09,.605,0),(.1,.605,0),(.14,.575,0)],.02,"ca4525",SILK)
    return a

def lamp(fine=True):
    a = Form("lamp" if fine else "lamp_lo","橘绢鱼灯")
    # 挂环、口圈、六瓣骨架、灯衣和水滴形尾坠
    shape = [(.13,.069),(.164,.116),(.21,.196),(.33,.239),(.44,.246),(.572,.207),(.633,.125),(.657,.072)]
    a.pot((0,0,0),shape,"ffad49",GLOW,20 if fine else 10,.12)
    for i in range(10 if fine else 5):
        theta = TAU*i/(10 if fine else 5)
        line = [arc((0,y,0),r*1.045,theta+.09*sin(y*5)) for y,r in shape]
        a.sweep(line,.008,"933f22",REED,5)
    for y,r in ((.143,.105),(.615,.16),(.646,.11)):
        a.ring((0,y,0),r,.013,"6f3925",IRON,14,5)
    for y in [.108,.65]:
        a.pot((0,y,0),[(0,.08),(.017,.115),(.042,.08),(.048,.012)],"a6662e",IRON,14)
    a.sweep([(-.075,.68,0),(-.074,.752,0),(0,.799,0),(.074,.752,0),(.075,.68,0)],.011,"673a29",IRON)
    a.oval((0,.074,0),(.048,.056,.048),"c14022",SILK,8,4)
    for i in range(8 if fine else 3):
        a.sweep([arc((0,.062,0),.01,i),arc((.007,-.032,0),.03,i),arc((.02,-.122+.013*sin(i),.01),.038,i+.14)],
                [.008,.009,.004],"d8542c",SILK,4)
    return a

def shrimp(cooked=False):
    a = Form("prawn" if cooked else "shrimp","荷香熟虾" if cooked else "碧须河虾")
    shell = "fc723c" if cooked else "65b8b1"
    stripe = "ffce81" if cooked else "d2e9bc"
    tail = "c6351e" if cooked else "327672"
    a.oval((.065,.038,0),(.064,.034,.026),shell,FISH,14,7,.003)
    a.sweep([(.1,.06,0),(.129,.056,0),(.175,.065,0)],[.009,.007,.0007],stripe,FISH)
    for j in range(6):
        ang = j*(.4 if cooked else .192)
        x = .012-(.065 if cooked else .125)*sin(ang)
        y = .046-(.06 if cooked else .048)*(1-cos(ang))
        rr = .033-j*.0029
        a.oval((x,y,0),(.024,rr,rr*.88),mul(shell,1.05-.042*j),FISH,10,5,rr*.3*sin(ang))
        a.sweep([(x+.006,y+rr*cos(t),.9*rr*sin(t)) for t in np.linspace(-1.5,1.5,7)],
                .0021,stripe,FISH,4)
    for j in range(-2,3):
        a.oval((x-.019 if not cooked else x+.02,y-.012,j*.012),(.029,.004,.009),tail,FISH,8,4,-.006 if cooked else .013)
    for side in (-1,1):
        a.sweep([(.098,.047,side*.012),(.112,.059,side*.023)],.0046,tail,FISH,5)
        a.oval((.113,.06,side*.023),(.0084,.0084,.0084),"1c2e2c",IRON,8,5)
        a.oval((.116,.063,side*.03),(.002,.002,.002),"fce9bc",WICK,5,3)
        for i in range(2):
            a.sweep([(.119+.163*t,.042+.052*sin(t*pi)-.055*t+i*.012,side*(.012+(.055+.06*i)*t**1.3)) for t in np.linspace(0,1,9)],
                    np.linspace(.0024,.0006,9),stripe,FISH,4)
        for i in range(6):
            u = .076-i*.019
            a.sweep([(u,.023,.016*side),(u+.013,.008,.032*side),(u-.004,-.006,.044*side)],[.003,.002,.0009],shell,FISH,4)
        a.sweep([(.074,.02,side*.012),(.114,.011,side*.04),(.15,.023,side*.046)],[.004,.003,.006],shell,FISH,5)
    return a

def fry():
    a = Form("fry","银刃小鱼")
    a.oval((0,.0,0),(.19,.068,.046),"68b7ad",FISH,12,6)
    for side in (-1,1):
        a.oval((.135,.014,.032*side),(.011,.012,.008),"182f37",IRON,6,4)
        a.sweep([(x,.01+.01*cos(i*.6),side*.046*sqrt(1-(x/.19)**2)) for i,x in enumerate(np.linspace(-.16,.12,7))],.0045,"faf2c5",FISH,5)
        a.oval((-.20,.039*side,0),(.064,.027,.007),"e4a253",FISH,8,4,-.039*side)
        a.oval((.025,-.024,.055*side),(.05,.009,.019),"d9db91",FISH,6,3,.011)
    a.oval((-.025,.056,0),(.085,.029,.006),"386c6a",FISH,8,4,.014)
    return a

def leaf(a,p,r,theta,tilt=0.0,co="52ad77",fine=True):
    # 不完整圆扇和径向筋，伞缘起伏；主脉与叶身共用同一曲面。
    def point(t,u):
        rr = r*u*(.927+.055*sin(5*t+1.3)+.037*cos(10*t+.8)+.036*sin(17*t))
        y = r*(.19*u**1.75+.07*sin(4*t)*u*u+.034*cos(9*t)*u**3+tilt*cos(t)*u)
        return v(*p)+v(cos(theta+t)*rr,y,sin(theta+t)*rr)
    q,m = (5,40) if fine else (3,16)
    first = len(a.p)
    for j in range(m+1):
        t = .115+(TAU-.23)*j/m
        for l in range(q+1):
            u = .025+.975*l/q
            n = unit(np.cross(point(t+.007,u)-point(t-.007,u), point(t,u+.005)-point(t,u-.005)))
            a.dot(point(t,u),n,mul(co,.71+.30*u+.075*cos(t*10)),LEAF,(u*cos(t),u*sin(t)))
    for j in range(m):
        for l in range(q):
            i = first+j*(q+1)+l
            a.cell(i,i+1,i+q+2,i+q+1)
    if fine:
        for t in np.linspace(.14,TAU-.14,12):
            a.sweep([point(t,u)+v(0,.004,0) for u in np.linspace(0,.94,6)],np.linspace(.0065*r,.0014*r,6),"abd272",LEAF,4)
    a.oval(p,(.057*r,.037*r,.056*r),"d4de82",LEAF,8,4)

def parasol(fine, variant):
    a = Form(f"leaf{variant}"+("" if fine else "_lo"),["圆伞水荇","斜展荷叶","卷心蓝叶"][variant])
    h = [.7,1.06,.46][variant]
    r = [.51,.67,.37][variant]
    p = v(.17,h,-.025)
    a.sweep([(0,-.08,0),(.029,h*.35,.027),(.128,h*.7,.02),p],[.023,.021,.017,.011],"67945b",LEAF,6)
    leaf(a,p,r,2.17*variant,[-.16,.31,.11][variant],["53ac78","8aba65","329783"][variant],fine)
    if fine:
        a.oval(p+v(-.1*r,.022*r,.13*r),(.018,.010,.017),"b8eee5",FISH,9,5)
    return a

def flower():
    a = Form("lotus","浮灯花")
    a.sweep([(0,-.10,0),(.034,.386,.025),(0,.758,0)],[.015,.012,.01],"699751",LEAF,6)
    for l in range(3):
        for k in range(8-l):
            j = k*TAU/(8-l)+l*.41
            first = len(a.p)
            a.oval((.094-l*.026,.804+l*.017,0),(.119-l*.025,.025,.048),["e78575","ffbc99","ffedc5"][l],LEAF,8,5,.043+l*.023)
            a.transform(first,np.array(((cos(j),0,-sin(j)),(0,1,0),(sin(j),0,cos(j)))),v(0,0,0))
    a.oval((0,.88,0),(.049,.035,.049),"ffd36d",GLOW)
    return a

def reeds(fine):
    a = Form("reeds"+("" if fine else "_lo"),"泽畔香蒲")
    rand = random.Random(211)
    for j in range(17 if fine else 8):
        p = arc((0,-.075,0),rand.uniform(.04,.32),j*2.39996)
        t = rand.random()*TAU
        h = rand.uniform(.46,1.37)
        if j%5==1:
            b = p+v(.074*cos(t),h,.074*sin(t))
            a.sweep([p,p+v(.014,h*.7,.02),b],[.012,.009,.006],"8faf55",LEAF,5)
            a.oval(b,(.031,.145,.03),"974e32",REED,7,5)
            a.sweep([b+v(0,.13,0),b+v(0,.19,0)],[.008,.001],"dbbf82",REED,4)
        else:
            lat = v(-sin(t),0,cos(t))
            fwd = v(cos(t),0,sin(t))
            pts = [p+fwd*(h*.32*u**2)+v(0,h*(u-.31*u**4),0) for u in np.linspace(0,1,6)]
            for l in range(5):
                w = [.012,.023,.025,.02,.012,.0008]
                a.panel(pts[l]-lat*w[l],pts[l]+lat*w[l],pts[l+1]+lat*w[l+1],pts[l+1]-lat*w[l+1],
                        mul(["648951","759751","a2bb63"][j%3],.65+.112*l),LEAF)
    return a

def steamer():
    a = Form("steamer","火塘与两屉竹甑")
    for j in range(12):
        t = TAU*j/12
        p = arc((0,.14+.018*sin(j),0),.54,t)
        a.oval(p,(.204,.162,.183),mul("64696a",.86+.16*cos(j*7)),STONE,10,5,.026)
    for j in range(8):
        t = TAU*j/8
        a.beam(arc((0,.089,0),.48,t),arc((0,.137,0),.118,t+.25),.11,.113,"422e2a")
        a.oval(arc((0,.164,0),.268,t),(.103,.038,.067),"ed6129",FIRE,7,4)
    a.pot((0,0,0),[(.207,.05),(.242,.35),(.319,.505),(.417,.562),(.45,.574),(.467,.55),(.431,.472),(.331,.15)],"343939",IRON,32)
    for l in range(2):
        p = v(0,.414+l*.195,0)
        a.pot(p,[(0,.445),(.18,.45),(.197,.435),(.18,.416),(.01,.412)],"d8a151",REED,30,.03)
        for h in (.021,.153,.189):
            a.ring(p+v(0,h,0),.451,.011,"8c5527",REED,32)
        for j in range(12):
            t = j*TAU/12
            a.sweep([arc(p+v(0,h,0),.462,t+.022*sin(h*42)) for h in (0,.03,.16,.18)],.008,"f8ce78",REED,5)
    for j in range(-8,9):
        x = j*.045
        z = sqrt(.416**2-x*x)
        a.beam((x,.732,-z),(x,.732,z),.037,.018,"edbf75",REED)
    for sign in [-1,1]:
        a.sweep([(.426*sign,.69,-.094),(.537*sign,.74,-.082),(.573*sign,.751,0),(.537*sign,.74,.082),(.426*sign,.69,.094)],.021,"a4642c",REED)
    return a

def lid():
    a = Form("lid","交纬蒸笠")
    a.pot((0,0,0),[(0,.434),(.048,.46),(.11,.337),(.152,.167),(.157,.01)],"dab06a",REED,32,.024)
    for j in range(32):
        t = TAU*j/32
        a.sweep([arc((0,h,0),r,t+.16*r) for h,r in ((.162,.055),(.157,.177),(.12,.341),(.053,.464))],.005,"9a622f",REED,4)
    for i in range(8): a.ring((0,.16-.118*((i+1)/8)**2,0),.054*(i+1),.006,"edbd6e",REED,32,4)
    a.ring((0,.024,0),.454,.014,"814925")
    a.sweep([(-.106,.149,0),(-.089,.240,0),(0,.264,0),(.089,.240,0),(.106,.149,0)],.019,"723c24",REED,8)
    return a

def plate():
    a = Form("plate","双鱼纹青釉盘与荷叶")
    a.pot((0,0,0),[(0,.22),(.032,.23),(.054,.318),(.089,.397),(.111,.401),(.12,.393),(.11,.384),(.062,.304),(.05,.008)],"9ed6c5",POT,32)
    a.ring((0,.112,0),.4,.009,"d3ad62",IRON,32)
    a.ring((0,.091,0),.367,.007,"246d71",POT,32)
    leaf(a,(0,.065,0),.381,.9,.016,"5b994a")
    return a

def jar():
    a = Form("jar","绳耳积水陶瓮")
    a.pot((0,0,0),[(0,.18),(.042,.20),(.085,.199),(.226,.29),(.407,.314),(.51,.297),(.625,.203),(.663,.184),(.69,.198),(.708,.22),(.731,.218),(.727,.185),(.68,.164),(.568,.207),(.49,.231),(.479,.005)],"487e73",POT,24,.046)
    for i,(h,r) in enumerate([(.087,.204),(.51,.307),(.578,.257),(.725,.221)]):
        a.ring((0,h,0),r,.0085,"a86737" if i%2==0 else "ebc984",POT,24,5)
    for t in np.linspace(0,TAU,9)[:-1]:
        a.sweep([arc((0,.54+.029*cos(j*TAU/6),0),.29-.024*cos(j*TAU/6),t+j*TAU/48) for j in range(7)],.007,"d2ad66",POT,4)
    for i in (-1,1):
        a.sweep([(.238*i,.602,0),(.357*i,.62,0),(.383*i,.571,0),(.35*i,.49,0),(.287*i,.47,0)],.028,"246265",POT,8)
    a.oval((0,.60,0),(.192,.008,.19),"36777c",FISH,16,4)
    return a

def desk():
    a = Form("desk","榫接归舟食案")
    for sx in [-1,1]:
        for sz in [-1,1]:
            a.beam((.875*sx,.0,.313*sz),(.812*sx,.818,.285*sz),.109,.111,"604333")
        a.beam((.819*sx,.62,-.374),(.819*sx,.62,.374),.126,.115,"a05d30")
        a.beam((.841*sx,.245,-.318),(.841*sx,.245,.318),.076,.078,"825032")
    for sz in [-1,1]:
        a.beam((-.987,.696,.29*sz),(.987,.696,.29*sz),.119,.149,"825032")
        for sx in [-1,1]:
            a.oval((.812*sx,.696,.352*sz),(.024,.024,.009),"d09859",IRON,8,4)
    for i in range(5):
        z = (i-2)*.173
        a.beam((-1.078+.009*cos(i),.812,z),(1.078+.007*sin(i),.812,z),.168,.091,mul("996539",1+.1*cos(i*1.81)))
    for x in [-.61,.63]:
        a.pot((x,.858,.066),[(0,.06),(.014,.07),(.03,.074),(.08,.112),(.11,.122),(.116,.114),(.079,.102),(.037,.045),(.035,.002)],"b6d0b2",POT,16)
        a.ring((x,.965,.066),.122,.0045,"374f55",POT,16,5)
        for j in [-1,1]:
            a.sweep([(x+.16*j*.23,.872,-.189),(x+.018+j*.016,.871,-.006)], [.007,.004],"c9884a",REED,6)
    return a

def kettle():
    a = Form("kettle","乌铜煮茶铫")
    a.pot((0,0,0),[(0,.128),(.066,.21),(.162,.245),(.242,.21),(.309,.133),(.328,.135),(.346,.095),(.369,.008)],"79503b",IRON,18,.05)
    a.sweep([(-.183,.148,0),(-.286,.18,0),(-.335,.253,0),(-.371,.299,0),(-.423,.307,0)],[.077,.058,.042,.036,.039],"9c6241",IRON,10)
    a.sweep([(.232*cos(t),.175+.334*sin(t),0) for t in np.linspace(.19,pi-.19,15)],.014,"46352b",IRON,7)
    a.sweep([(.232*cos(t),.177+.334*sin(t),0) for t in np.linspace(1.,2.14,9)],.022,"d09d56",REED,6)
    a.oval((0,.367,0),(.045,.028,.045),"ba8446",IRON,8,4)
    return a

def spool():
    a = Form("spool","补网梭与藤绳")
    for j in range(10):
        a.ring((0,.026+j*.031,0),.207-.003*j+.017*cos(j*4.3),.021,mul("cfaa61",.84+.15*sin(j)),REED,26,6)
    for j in range(3):
        x = j*.074-.073
        a.beam((x,0,.03),(x+.058,.47+j*.037,-.054),.043,.018,"d7a961",REED)
    a.sweep([(.2,.048,0),(.244,.021,.207),(.408,.021,.232),(.414,.021,.081),(.355,.021,.06),(.286,.02,.195)],.015,"c49a59")
    return a

def chime():
    a = Form("chime","倒挂莲铃和水纹签")
    a.pot((0,0,0),[(.25,.171),(.27,.16),(.304,.14),(.422,.112),(.468,.087),(.495,.038),(.509,.008)],"ba7743",IRON,16,.12)
    a.ring((0,.279,0),.154,.008,"e3b669",IRON,16)
    a.sweep([(0,.084,0),(0,.614,0)],.009,"692d28",SILK,5)
    a.oval((0,.216,0),(.047,.038,.05),"bb834b",IRON,8,5)
    for k in range(4):
        y = .184-.09*k
        a.panel((-.046,y,.013*k),(.046,y,.013*k),(.044,y-.09,.013*k+.013),(-.044,y-.09,.013*k+.013),"9dccac" if k!=1 else "d6b25a",SILK)
    return a

def tide_stick():
    a = Form("rod","刻痕丰枯水尺")
    a.beam((0,-.19,0),(0,2.265,0),.159,.116,"6e4435")
    for j in range(21):
        y = j*.098+.169
        a.beam((-.055,y,.059),(.071 if j%5==0 else .003,y,.059),.014,.021,
               "ca532e" if j%5==0 else "eddfac",SILK)
    a.pot((0,2.242,0),[(0,.112),(.051,.119),(.136,.042),(.155,.006)],"c59959",IRON,8)
    a.sweep([(-.078,1.119,0),(-.087,1.068,.191),(-.114,.906,.192),(-.091,.88,.135)],.015,"cf4f29",SILK)
    return a

def ledge(i,fine):
    a = Form("rock"+str(i)+("" if fine else "_lo"),["蜂窝砾","板榴石","积苔片岩","层理砾"][i])
    n = 13 if fine else 8
    rr = random.Random(422+i)
    var = [rr.uniform(.76,1.13) for _ in range(n)]
    rock = ["7e8e88","557577","486566","807a65"][i]
    rings = [(-.13,.45),(.026,.84),(.185,.97),(.358,.871),(.46,.62),(.495,.325),(.51,.033)]
    start = 0
    for j,(h,r) in enumerate(rings):
        for k in range(n):
            theta = k*TAU/n+.081*sin(j*.9+i)
            radius = var[k]*r
            y = h+.029*r*sin(theta*3+i)+.044*r*cos(theta*2+j*.3)
            p = v(radius*cos(theta)+h*.235,y,radius*sin(theta)*(.65+.126*i))
            nrm = unit(v(cos(theta),[-.75,-.34,.076,.67,1.61,4,21][j],sin(theta)))
            moss = (.45+.37*sin(theta*3)+.18*sin(theta*7)) if j>2 else 0
            c = (1-moss)*mul(rock)+moss*mul("419478" if i in (0,2) else "77985b")
            a.dot(p,nrm,c*(.65+.065*j+.046*cos(k)),STONE,(p[0],p[2]))
    for j in range(len(rings)-1):
        for k in range(n):
            d = start+j*n+k
            b = start+j*n+(k+1)%n
            a.cell(d,b,b+n,d+n)
    for j in [0,len(rings)-1]:
        b = j*n
        for k in range(1,n-1): a.idx.extend((b,b+k,b+k+1))
    if fine and i in [1,2]:
        for j in range(6):
            x = -.48+j*.101
            y = .437+.034*sin(j*.92)
            a.oval((x,y,.17+.14*cos(j*3)),(.155,.053,.10),mul("499c72",.82+.2*sin(j*2.1)),LEAF,7,4,.016)
    return a

def main():
    OUT.mkdir(parents=True,exist_ok=True)
    pieces = [shrimp(),shrimp(True),fry(),flower(),steamer(),lid(),plate(),jar(),desk(),kettle(),spool(),chime(),tide_stick()]
    for quality in (True,False):
        pieces += [trap(quality),lamp(quality),reeds(quality)]
        pieces += [parasol(quality,i) for i in range(3)]
        pieces += [ledge(i,quality) for i in range(4)]
    index = [piece.save() for piece in pieces]
    assert len(set(a['sha256'] for a in index))==len(index)
    (ROOT/'sources'/'21_models.json').write_text(json.dumps(index,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print('21 · 泽上百工   母件 %d，含简化版 %d，三角面 %d' % (len(set(i['key'].removesuffix('_lo') for i in index)),len(index),sum(i['triangles'] for i in index)))
    for i in index:
        print('%-10s %5d  %s  ' % (i['key'], i['triangles'], i['title']), np.round(i['min'],4), np.round(i['max'],4))

if __name__=="__main__":
    main()
