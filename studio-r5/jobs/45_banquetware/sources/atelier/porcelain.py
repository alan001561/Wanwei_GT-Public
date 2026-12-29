"""十二式食器。尺寸为半径、内底高度、口沿高度、纵横比、收口系数、瓣数、起伏。"""
from kiln import *

FORMS=[
('雨过青花面碗',.119,.017,.089,1,.55,0,0,'dcece1','24586a'),
('虾红撇口盏',.107,.016,.073,1,.58,8,.014,'ffd7af','ae4131'),
('月白双耳钵',.129,.021,.081,.91,.69,0,0,'f3e9d4','487877'),
('芙蓉冷盘',.142,.014,.032,1,.70,10,.052,'ffebd5','d48879'),
('竹节承露屉',.132,.019,.045,1,.87,0,0,'accec2','27655a'),
('游鳞长盘',.191,.015,.037,.51,.72,6,.022,'b9e3d8','1c5460'),
('乌金浅盂',.131,.017,.052,1,.66,0,0,'3f5360','c2a365'),
('藕荷方胜碟',.139,.013,.030,.87,.71,4,-.078,'ebe0dc','906069'),
('螭尾船皿',.174,.017,.049,.60,.65,0,0,'f3dbad','805239'),
('梅子青煨盅',.109,.025,.100,1,.74,6,.018,'88c1a1','285d59'),
('堆雪高足杯',.097,.061,.109,1,.48,8,.041,'f1ede0','457887'),
('绛云点心托',.147,.017,.033,1,.74,12,.026,'c95a43','6b2f30')]
GOLD='e9b557'
def vessel(index,low):
    name,r,b,h,ratio,k,petals,wave,paint,edge=FORMS[index]
    m=Mesh()
    n=(24 if low else 72) if not petals else petals*max(4 if low else 8,(24 if low else 72)//petals)
    v=(h-b)
    ring=r*(.32 if index==10 else min(.52,k*.69))
    foot=[(.42*ring,b*.58),(.85*ring,.003),(.91*ring,.0002),
          (.97*ring,0),(ring,.001),(ring,b*.46)]
    m.lathe(ORIGIN,foot,'clay','c0956b',n,ratio=ratio)
    m.lathe(ORIGIN,[(0,b*.61),(.44*ring,b*.58)],'celadon',paint,n,ratio=ratio)
    body=[(ring,b*.46)]
    if index==10:
        body.extend([(ring*.94,.030),(ring*.63,.038),(ring*.49,.044),
                     (ring*.63,.049),(ring,.053)])
    body.extend([(r*k*.91,b-.006),(r*k,b-.0047)])
    for j in range(1,4 if low else 9):
        t=j/(3 if low else 8)
        a=t*pi*.5
        coeff=1-(1-t)**1.66 if index not in (2,4,9) else sin(a*1.19)
        body.append((r*(k+(1-k)*coeff),b-.0047+(v+.0029)*t**1.5))
    lip=body[-1][0]
    body.extend([(lip+.00055,h-.0003),(lip-.00032,h+.00069),(lip-.00165,h+.001),
                 (lip-.0032,h+.0004),(lip-.0038,h-.0008)])
    for j in range(1,4 if low else 10):
        t=1-j/(3 if low else 9)
        coeff=1-(1-t)**1.66 if index not in (2,4,9) else sin(t*pi*.595)
        body.append((r*(k+(1-k)*coeff)-.0043,b+(v-.0009)*t**1.65))
    body.extend([(r*k*.8,b-.0004),(r*.26,b-.00045),(0,b)])
    def bend(t,a,j):
        if index==8:
            return shift(t,y=max(0,abs(t[0]/r)-.54)**2*.091)
        if petals and t[1]>b:
            return shift(t,y=(t[1]-b)*wave*cos(petals*a)*1.4)
        return t
    m.lathe(ORIGIN,body,'celadon',paint,n,petals,wave,ratio,deform=bend)
    def band(p,q,mat,col,over=.00035):
        profile=[(rr+over,hh) for rr,hh in body[p:q]]
        m.lathe(ORIGIN,profile,mat,col,n,petals,wave,ratio,repeat=(8 if mat=='cloud' else 3),deform=bend)
    cut=len(body)-(3 if low else 9)-8
    band(cut-1 if low else cut-2,cut+1,'cloud' if index in (0,2,4,5,10) else 'ink',
         'fcf8de' if index in (0,2,4,5,10) else edge)
    band(cut,cut+5,'gold',GOLD,.00043)
    m.hoop((0,b*.52,0),ring,.00142,'celadon',edge,n,5,ratio)
    if not low:
        m.hoop((0,b+.00014,0),.285*r,.00084,'celadon',edge,n,5,ratio)
        m.hoop((0,b+.00016,0),.347*r,.00052,'gold',GOLD,n,4,ratio)
        # 釉下兰枝，可在吃完后看到。
        for j in range(3):
            path=[polar(r*(.024+.236*t/8),j*tau/3+.74*t/8,b+.00021) for t in range(9)]
            m.tube(path,[.00024,.00033,.00053,.00091,.00145,.00172,.00138,.00076,.00016],
                   'ink',edge,5,.3)
        if index in (3,5,7,11):
            for j in range(petals):
                a=tau*j/petals
                path=[(u,y,z*ratio) for u,y,z in [polar(r*(k*.83+.111*t/7),a-.13+.18*t/7,b+.0002) for t in range(8)]]
                m.tube(path,[.00021,.00055,.00088,.0012,.0012,.00093,.00041,.00021],'celadon',edge,5,.4)
    if index in (2,9):
        for sign in (-1,1):
            path=[(sign*(r*.92+.038*sin(t*pi/14)),h-.010+.007*sin(t*pi/14),
                   .026*cos(t*pi/14)) for t in range(15)]
            m.tube(path,.0052,'celadon',edge,6 if low else 10)
            m.hoop((sign*r*.97,h-.014,0),.012,.0019,'gold',GOLD,14,5,.84)
    if index==4:
        # 屉上的竹篦可拆，食物放在篦面。
        for i in range(-7,8):
            l=sqrt((r*.84)**2-(.0145*i)**2)
            m.block((0,b+.001,i*.0145),(2*l,.002,.0126),'wood','e0b878',.00052 if not low else 0,freq=16)
        m.hoop((0,b+.003,0),r*.84,.0027,'wood','ad713f',n,6)
    if index==8:
        for sign in (-1,1):
            path=[(sign*r*(.98+sin(t*pi/12)*.143),h+.013+.021*sin(t*pi/12),.017*cos(t*pi/12)) for t in range(13)]
            m.tube(path,.0033,'gold',GOLD,7)
    m.socket('45_grip_left',(-r*.84,b+.017,0))
    m.socket('45_grip_right',(r*.84,b+.017,0))
    m.socket('45_plate',(0,b+(.0022 if index==4 else 0),0))
    m.socket('45_rim',(0,h,ratio*lip))
    m.socket('45_base',ORIGIN)
    return m
