# -*- coding: utf-8 -*-
"""器物、汤灶与九座地脉大鼎。单件底心是安装原点，兽面例外，背部栓心是装配面。"""
from q39_geometry import *

# 口半径，高，足比，腹比，瓣数，起伏，耳式，釉名
BOWLS=[
 (.127,.094,.43,.86, 0,.00,0,'青梅盏'),
 (.142,.109,.41,.91, 6,.036,1,'绯莲钵'),
 (.110,.128,.54,.98, 0,.00,2,'杏黄提杯'),
 (.149,.090,.48,.76, 8,.023,3,'玄羽浅釜'),
 (.118,.136,.46,1.04, 0,.00,1,'雾蓝深盅'),
 (.145,.115,.39,.84, 5,.028,4,'竹影温盘'),
 (.132,.108,.51,.99, 9,.019,2,'葡萄耳盏'),
 (.113,.082,.36,.79, 4,.038,0,'月魄小盏'),
 (.154,.117,.42,.89,10,.022,3,'碧鳞双耳釜'),
 (.139,.123,.53,1.01,0,.00,4,'琥珀回口钵'),
 (.123,.102,.46,.91, 7,.035,0,'桃瓣汤盏'),
 (.152,.131,.35,.82, 6,.015,1,'潮生行钵')
]
def bowl(w,i):
    R,H,foot,belly,k,f,ears,title=BOWLS[i]
    n=w.res(max(56,k*9),max(16,k*3))
    if k:n=(n//k)*k
    gla=GLAZES[i]
    b=foot*R
    e=belly*R
    w.spin('rubbed',ORIGIN,[(0,0),(b-.005,0),(b,.002),(b,.009),(b-.003,.013),(0,.013)],w.res(40,14))
    prof=[(.001,.009),(b*.92,.009),(b+.009,H*.16),(e*.84,H*.31),(e*.978,H*.55),(e,H*.68),(R-.005,H*.9),(R,H-.003),(R,H)]
    if w.low:prof=prof[::2]
    w.spin('cast',ORIGIN,prof,n,lobes=k,flute=f,tile=(2,1))
    w.spin('gilt',ORIGIN,[(R-.006,H*.894),(R+.001,H-.004),(R+.001,H-.001),(R-.002,H+.001),(R-.006,H+.0005),(R-.008,H-.003)],n,lobes=k,flute=f)
    w.spin(gla,ORIGIN,[(R-.0078,H-.002),(R-.011,H-.009),(min(R-.013,e-.003),H*.68),(e*.92,H*.54),(e*.77,H*.36),(b,H*.25),(.0,H*.24)],n,lobes=k,flute=f)
    if not w.low:
        w.ring('gilt',(0,H*.68,0),e,.002,n,5,lobes=k,flute=f)
        w.ring('rubbed',(0,.0095,0),b,.0018,36,5)
        w.ring('pearl' if gla!='pearl' else 'jade',(0,H-.008,0),R-.0108,.00125,n,5,lobes=k,flute=f)
        for j in range(k or (8+i%3)):
            a=tau*j/(k or (8+i%3))
            arc=[]
            for s in range(9):
                a1=a+(s/8-.5)*tau/(k or (8+i%3))*.86
                h=.32+.225*(2*s/8-1)**2
                rr=(.85+.135*(h-.32)/.225)*e*(1+f*cos(a1*k))
                arc.append(polar(a1,rr,H*h))
            w.sweep('gilt',arc,.00143,5)
            w.oval(gla,polar(a,e*.952*(1+f),H*.498),.0045,.007,.0045,7,5)
        # 圈足内的窑印
        w.ring('gilt',(0,H*.247,0),b*.39,.0012,24,5)
        for j in (-1,1):
            w.stem('gilt',(b*j*.115,H*.25,-.007),(b*j*.115,H*.25,.007),.001,n=5)
    if ears:
        for s in ([-1,1] if ears in (1,3,4) else [1] if ears==2 else []):
            if ears in (1,2):
                pts=bez((s*(R-.008),H*.86,0),(s*(R+.064),H*1.14,0),(s*(R+.06),H*.35,0),(s*(e*.89),H*.412,0),w.res(12,6))
                w.sweep('rubbed',pts,.008,w.res(9,5))
                if not w.low:w.oval(gla,pts[5],.009,.009,.009,9,6)
            elif ears==3:
                pts=bez((s*(R-.012),H*.84,-.035),(s*(R+.07),H*1.08,-.034),(s*(R+.07),H*1.08,.034),(s*(R-.012),H*.84,.035),w.res(10,5))
                w.sweep('gilt',pts,.0065,w.res(8,5))
            else:
                w.oval('rubbed',(s*(R+.012),H*.94,0),.033,.008,.024,w.res(17,8),w.res(8,4))
                w.oval(gla,(s*(R+.019),H*.978,0),.021,.007,.015,w.res(14,7),w.res(7,4))
    # 内壁最小半径按实际汤面插值，低档也包含多边形内切圆余量。
    y=H-.014
    r=(R-.011)+(min(R-.013,e-.003)-(R-.011))*(.005/(H-.009-H*.68))
    fill=r*(1-f)*cos(pi/max(16,k*3))-.003
    w.hook('Grip',(0,H*.395,0))
    w.hook('Liquid',(0,y,0))
    w.hook('InnerRim',(fill,y,0))
    w.hook('Pour',(0,H,R))
    w.hook('SetDown',ORIGIN)

def beast(w):
    n=w.res(36,14)
    # 鼓额、口鼻和卷眉。兽首贴背板的四颗榫钉落在硬铜面内。
    w.spin('cast',ORIGIN,[(0,0),(.564,0),(.603,.045),(.58,.098),(.49,.145),(0,.148)],n,FRONT,ell=(1.15,.94))
    w.ring('rubbed',(0,0,.084),.577,.034,n,6,FRONT,ell=(1.15,.94))
    w.oval('oxidized',(0,.079,.151),.522,.44,.275,n,w.res(14,6))
    w.oval('cast',(0,-.068,.398),.337,.252,.235,n,w.res(12,6))
    for s in (-1,1):
        w.oval('rubbed',(s*.248,.129,.367),.134,.096,.08,w.res(18,8),w.res(10,5))
        w.oval('amber',(s*.246,.138,.422),.087,.069,.055,w.res(16,8),w.res(8,4))
        w.oval('black',(s*.24,.14,.468),.024,.048,.014,w.res(12,7),w.res(8,4))
        w.oval('cast',(s*.162,-.006,.581),.123,.087,.096,w.res(18,8),w.res(10,5))
        w.oval('black',(s*.166,.005,.665),.053,.039,.02,w.res(12,7),w.res(6,4))
        pts=bez((s*.067,.153,.424),(s*.195,.406,.526),(s*.432,.19,.421),(s*.553,.348,.235),w.res(13,6))
        w.sweep('gilt',pts,[.078-.049*j/(len(pts)-1) for j in range(len(pts))],w.res(10,6))
        horn=bez((s*.362,.28,.155),(s*.71,.55,.128),(s*.43,.648,.214),(s*.59,.786,.271),w.res(14,6))
        w.sweep('cast',horn,[.121*(1-j/(len(horn)-1))+.011 for j in range(len(horn))],w.res(12,6))
        chin=bez((s*.245,-.132,.547),(s*.446,-.075,.604),(s*.569,-.44,.372),(s*.67,-.172,.24),w.res(11,5))
        w.sweep('rubbed',chin,[.043-.029*j/(len(chin)-1) for j in range(len(chin))],w.res(8,5))
        w.stem('pearl',(s*.202,-.1,.585),(s*.164,-.258,.693),.042,.009,w.res(10,6))
        if not w.low:
            for j in (2,5,8):
                w.ring('gilt',horn[j],.134-.116*j/14,.008,13,5,norm(sub(horn[j+1],horn[j-1])))
            for a in (.46,2.54):
                w.oval('rubbed',(s*.595*sin(a),.49*cos(a),.121),.04,.04,.053,12,6)
            for j in range(3):
                pts=bez((s*(.291+j*.047),.034,.357),(s*(.48+j*.015),.127,.315),(s*(.38+j*.074),-.186,.272),(s*(.326+j*.092),-.272,.256),8)
                w.sweep('gilt',pts,.012,6)
    w.spin('rubbed',(0,-.21,.445),[(.108,0),(.168,.045),(.156,.211),(.18,.26),(.17,.299),(.11,.3),(.108,.255),(.105,.04)],n,FRONT)
    w.spin('black',(0,-.21,.536),[(.12,.158),(.11,.011),(0,.012)],n,FRONT)
    w.ring('gilt',(0,-.21,.719),.151,.022,n,7,FRONT)
    w.oval('jade',(0,.357,.39),.066,.094,.033,n//2,7)
    w.hook('Jet',(0,-.21,.746))
    w.hook('Mount',ORIGIN)

def valve(w):
    n=w.res(48,18)
    w.spin('cast',ORIGIN,[(0,-.199),(.126,-.199),(.14,-.13),(.099,-.088),(.102,.078),(.066,.113),(0,.119)],n,FRONT)
    w.ring('rubbed',ORIGIN,.344,.041,n,w.res(10,6),FRONT)
    w.ring('gilt',(0,0,.022),.345,.018,n,6,FRONT)
    for j in range(6):
        a=tau*j/6
        def r(u,h=0):return (u*cos(a),u*sin(a),h)
        w.sweep('cast',bez(r(.087),r(.135,.031),r(.271,-.025),r(.337),w.res(7,3)),.024,w.res(8,5))
        w.oval('rubbed',r(.343),.049,.049,.049,w.res(14,7),w.res(7,4))
        if not w.low:
            for c in (.121,.293):w.ring('gilt',r(c),.027,.006,11,5,r(1))
    w.spin('jade',(0,0,.099),[(.073,.0),(.068,.029),(.032,.045),(0,.047)],n,FRONT)
    w.stem('rubbed',(0,.344,.016),(0,.344,.126),.03,.027,w.res(12,6))
    w.spin('lacquer',(0,.344,.089),[(.024,0),(.045,.015),(.039,.088),(.048,.118),(.031,.13),(0,.132)],w.res(16,8),FRONT)
    w.hook('Grip',(0,.344,.158))
    w.hook('Spindle',ORIGIN)

def stove(w):
    n=w.res(40,16)
    # 灶门向前，内燃床另有动态火光。足、耐火泥、笼屉、扣环相套。
    w.spin('bluestone',ORIGIN,[(0,0),(.57,0),(.624,.051),(.618,.129),(.558,.161),(0,.161)],n,lobes=8,flute=.031)
    w.spin('brick',ORIGIN,[(.55,.139),(.56,.22),(.512,.45),(.538,.687),(.49,.751),(.4,.766),(.385,.654),(0,.65)],n)
    w.spin('cast',ORIGIN,[(.53,.64),(.58,.69),(.573,.76),(.524,.808),(.421,.808),(.39,.764),(.39,.678)],n)
    w.ring('rubbed',(0,.771,0),.546,.021,n,6)
    w.ring('black',(0,.202,0),.562,.024,n,6)
    w.spin('coal',ORIGIN,[(0,.648),(.397,.652),(.392,.764),(0,.763)],n)
    for j in range(12 if not w.low else 6):
        a=j*tau/(12 if not w.low else 6)
        w.oval('ember' if j%3!=2 else 'coal',polar(a,.258,.772),.089,.026,.111,w.res(9,6),w.res(5,4))
    for j in range(3):
        a=tau*(j+.5)/3
        w.sweep('black',[polar(a,.464,.793),polar(a,.378,.891),polar(a,.13,.895),polar(a,.062,.89)],.033,w.res(9,6))
        w.ring('gilt',polar(a,.464,.793),.054,.014,w.res(14,8),5)
    # 三爪铆住的承火圈。圈面与 Pot 共用标高，留透火眼，最小月魄小盏亦有实接触。
    seat=.929
    w.spin('black',ORIGIN,[(.02,.894),(.1,.894),(.107,.902),(.107,seat-.006),(.1,seat),(.024,seat),(.019,seat-.006),(.02,.894)],w.res(42,18))
    w.ring('rubbed',(0,.912,0),.107,.003,w.res(42,18),5)
    # 弧顶灶口，门沿铆钉及通风格栅。
    w.oval('black',(0,.401,.496),.254,.18,.057,n//2,w.res(10,5))
    w.ring('cast',(0,.403,.532),.207,.029,n,6,FRONT,ell=(1.19,.86))
    for j in range(-2,3):
        h=.132-.018*abs(j)
        w.stem('rubbed',(j*.066,.4-h,.561),(j*.066,.4+h,.561),.011,n=w.res(8,5))
    if not w.low:
        for j in range(16):
            a=tau*j/16
            w.oval('rubbed',polar(a,.568,.715),.021,.023,.022,8,5)
        for j in range(11):
            a=tau*(j+1)/12
            w.stem('ochre',polar(a,.53,.225),polar(a,.531,.63),.018,n=6)
        w.ring('gilt',(0,.807,0),.461,.008,n,5)
    w.hook('Pot',(0,seat,0))
    w.hook('Flame',(0,.77,0))
    w.hook('Approach',(0,0,1.38))

DINGS=[
 # 口径半宽，腹部最高，足高，腰腹宽，瓣数，起伏系数，三足/四足，题名
 (5.45,10.6,3.35,5.76,12,.018,3,'天井·聚沫'),
 (3.32,6.2,1.82,3.49, 6,.051,3,'梅烟·抱春'),
 (3.09,7.3,2.34,3.14, 8,.037,4,'莲房·听雨'),
 (3.67,6.42,1.57,3.47, 4,.087,4,'松脂·含风'),
 (2.84,7.12,2.02,3.22,10,.042,3,'桂露·留香'),
 (3.56,5.89,1.72,3.87, 5,.036,3,'九曲·归帆'),
 (3.16,6.97,1.98,3.6, 9,.043,3,'紫苏·踏露'),
 (4.68,8.1,2.75,4.45, 8,.028,4,'望潮·孤星'),
 (3.62,6.65,2.13,3.97, 6,.038,3,'赤霞·夜渡')
]
def ding(w,i):
    r,h,b,v,k,f,feet,title=DINGS[i]
    s=r/4.
    gla=GLAZES[i]
    n=k*w.res(max(7,72//k),max(3,24//k))
    def Y(t):return b+(h-b)*t
    def radius(a):return 1+f*cos(k*a)
    # 鼎足上托腹底，下落莲座。不同鼎使用柱足、兽足或弯足。
    for j in range(feet):
        a=tau*(j+.5)/feet
        c=polar(a,r*.694)
        w.spin('bluestone',c,[(0,0),(.72*s,0),(.762*s,.144*s),(.62*s,.362*s),(.489*s,.398*s),(0,.398*s)],w.res(18,9),lobes=6,flute=.051)
        path=bez(at(c,a,0,.29*s),polar(a,r*(.76+.04*(i%3)),b*.53),polar(a,r*.53,b*.85),polar(a,r*.697,Y(.185)),w.res(10,4))
        w.sweep('cast',path,[s*(.37+.15*cos(tau*j/len(path))+.25*j/len(path)) for j in range(len(path))],w.res(16,8))
        w.ring('rubbed',add(c,(0,.48*s,0)),.478*s,.089*s,w.res(21,9),6)
        if not w.low:
            for side in (-1,0,1):
                w.oval('gilt',add(c,ry((side*.259*s,.409*s,.376*s),a)),s*.166,s*.227,s*.16,10,6)
            w.sweep('rubbed',[at(p,a,s*(.368+.138*cos(tau*t/len(path))+.241*t/len(path))) for t,p in enumerate(path)],.064*s,7)
    prof=[(0,b-.19*s),(.35*r,b-.17*s),(.68*r,b-.056*s),(.835*v,Y(.107)),(.962*v,Y(.309)),(v,Y(.55)),(.984*v,Y(.704)),(.945*r,Y(.842)),(.967*r,Y(.94)),(r,h)]
    if w.low:prof=[prof[t] for t in (0,2,3,5,7,9)]
    w.spin('cast' if i%3!=2 else 'oxidized',ORIGIN,prof,n,lobes=k,flute=f,tile=(5,2))
    w.spin('oxidized',ORIGIN,[(r,h),(.911*r,h-.084*s),(.908*r,Y(.766)),(.8*r,Y(.28)),(0,Y(.203))],n,lobes=k,flute=f,tile=(4,1))
    w.spin('rubbed',ORIGIN,[(.954*r,Y(.926)),(r+.077*s,h-.215*s),(r+.188*s,h-.09*s),(r+.149*s,h+.099*s),(.958*r,h+.143*s),(.891*r,h+.087*s),(.884*r,h-.148*s),(.916*r,h-.247*s)],n,lobes=k,flute=f,tile=(3,1))
    for rr,hh,thick,m in [(v*.961,Y(.319),.128,'rubbed'),(v*.984,Y(.701),.14,'gilt'),(r*.959,Y(.871),.094,'rubbed'),(r+.094*s,h+.036*s,.051,'gilt')]:
        w.ring(m,(0,hh,0),rr,thick*s,n,w.res(7,4),lobes=k,flute=f,tile=(3,1))
    # 高举的双耳，拱心的穿孔从远端辨认。
    for side in (-1,1):
        xx=side*r*.861
        lift=r*(.45+.117*(i%3))
        half=r*(.278+.04*(i%2))
        pts=bez((xx,h-.176*s,-half),(xx*1.26,h+lift*1.35,-half*1.55),(xx*1.26,h+lift*1.35,half*1.55),(xx,h-.176*s,half),w.res(21,9))
        w.sweep('cast',pts,.235*s,w.res(13,7))
        if not w.low:
            w.sweep('gilt',[(p[0]+.226*s*side,p[1],p[2]) for p in pts],.049*s,6)
            for j in (3,7,11,15,19):
                w.ring('rubbed',pts[j],.238*s,.039*s,16,6,norm(sub(pts[j+1],pts[j-1])))
        for p in (pts[0],pts[-1]):w.oval('rubbed',add(p,(0,.157*s,0)),.412*s,.34*s,.41*s,w.res(15,8),w.res(8,5))
    # 腹部错金连弧。圆钉与钩云纹均为凸起的可编辑几何。
    petals=k if k>=7 else k*2
    for j in range(petals):
        a=tau*j/petals
        rr=v*radius(a)
        w.oval('rubbed',polar(a,rr,Y(.548)),.146*s,.212*s,.146*s,w.res(11,6),w.res(7,4))
        if not w.low:
            w.oval(gla,polar(a,rr+.097*s,Y(.556)),.084*s,.115*s,.084*s,9,6)
            for side in (-1,1):
                pts=[]
                for z in range(12):
                    t=z/11
                    phase=a+side*pi/petals*(.855-.563*sin(t*1.48*pi)*(.7-.22*t))
                    h0=.674-.303*t
                    r0=.984+(1-.984)*(1-(h0-.55)/.154) if h0>.55 else 1-.037*(.55-h0)/.241
                    pts.append(polar(phase,r0*v*radius(phase)+.011*s,Y(h0)))
                w.sweep('rubbed',pts,.044*s,6)
            w.stem('rubbed',polar(a,.838*v*radius(a),Y(.113)),polar(a,.963*v*radius(a),Y(.301)),.062*s,.11*s,7)
            w.oval('gilt',polar(a,.953*r*radius(a),Y(.849)),.118*s,.111*s,.111*s,9,6)
    w.hook('Mask',(0,Y(.537),v*(1+f)-.065))
    w.hook('Water',(0,h-.269*s,0))
    w.hook('InnerRim',(.86*r*(1-f),h-.269*s,0))
    w.hook('Steam',(0,h+.15,0))
    w.hook('Base',ORIGIN)
