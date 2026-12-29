# -*- coding: utf-8 -*-
"""食材与行旅小物。托盘可独立装卸，食材有相应籽、叶脉、果棱与刀口。"""
from q39_geometry import *
import random
FLAVORS=['梅子','莲子','松仁','桂花','藕片','紫苏','栗子','陈皮','山笋']
def leaf(w,p,a,l,width,h,m='leaf',tilt=0.):
    pts=[]
    mid=[]
    n=w.res(7,4)
    for j in range(n+1):
        t=j/n
        r=width*(.038+.962*sin(pi*t)**.72)
        yy=h*t+.187*l*sin(pi*t)
        bend=l*t*(.78+.219*t)
        row=[add(p,ry((side*r,yy-.29*abs(side)*r+side*tilt*r,bend),a)) for side in (-1,0,1)]
        pts.append(row)
        mid.append(row[1])
    w.grid(m,pts,flip=True)
    w.grid(m,[[(x,y-.0018,z) for x,y,z in row] for row in pts])
    if not w.low and l>.09:w.sweep('reed' if m!='plum' else 'rose',mid,.0023,4)

def tray(w,i):
    n=w.res(24,12)
    rng=random.Random(115+i)
    w.spin('plait',ORIGIN,[(0,0),(.217,.0),(.224,.018),(.256,.079),(.242,.084),(.219,.029),(0,.03)],n,ell=(1.,.776))
    for j in range(2 if w.low else 5):
        w.ring('reed' if j%2==0 else 'tea',(0,.022+.057*j/(1 if w.low else 4),0),.229+.02*j/(1 if w.low else 4),.0067,n,5,ell=(1.,.776))
    if not w.low:
        for j in range(n):
            a=j*tau/n
            w.sweep('plait',[(r*sin(a),h,r*cos(a)*.776) for r,h in [(.219,.006),(.244,.035),(.251,.064),(.252,.084)]],.0042,5)
    for s in (-1,1):
        leaf(w,(-.067*s,.043,.0),pi*.5*s,.23,.074,.014,'fern',.15)
    # 同一膳盘上的物类独立布置，简化版保留剪影。
    if i in (0,1,2,6):
        count=(10,27,22,0,0,0,10)[i]
        if w.low:count=count*2//3
        for j in range(count):
            a=2.39996*j
            r=.176*sqrt((j+.35)/count)
            h=.113-.059*(r/.176)**2
            p=(r*sin(a),h,r*.758*cos(a))
            if i==0:
                w.oval(('rose','plum','rose','amber')[j%4],p,.053,.05,.051,w.res(12,7),w.res(7,4))
                if not w.low:
                    w.sweep('bark',[add(p,(0,.047,0)),add(p,(.01,.061,.004)),add(p,(.023,.064,.01))],.0031,5)
                    if j%2==0:leaf(w,add(p,(0,.053,0)),a,.054,.017,.011)
            elif i==1:
                w.oval('pearl',p,.026,.022,.027,w.res(10,6),w.res(6,4))
                if not w.low:w.oval('moss',add(p,(0,.021,.004)),.008,.003,.006,7,4)
            elif i==2:
                w.oval('salt',p,.017,.016,.046,w.res(10,6),w.res(6,4),d=norm((.19*sin(a),1,.21*cos(a))))
                if not w.low:w.stem('tea',add(p,(0,.016,-.029)),add(p,(.004,.016,.024)),.0019,n=4)
            else:
                w.spin('lacquer',p,[(0,-.036),(.041,-.029),(.054,-.005),(.046,.019),(.015,.04),(.002,.064)],w.res(13,7),lobes=3,flute=.054)
                w.oval('salt',add(p,(0,-.022,.026)),.031,.021,.022,w.res(9,6),w.res(6,4))
    elif i==3:
        for j in range(w.res(18,8)):
            a=j*2.4
            r=.163*sqrt((j+.25)/w.res(18,8))
            p=(r*sin(a),.097-r*.23,r*cos(a)*.84)
            for z in range(4):leaf(w,p,pi*z*.5+a,.033,.011,.015,'amber' if j%4 else 'pearl')
            w.oval('rose',add(p,(0,.013,0)),.007,.008,.007,6,4)
    elif i==4:
        for j in range(w.res(6,4)):
            p=(.105*sin(j*1.341),.044+j*.015,.075*cos(j*1.341))
            w.spin('pearl',p,[(.012,0),(.082,0),(.086,.009),(.084,.015),(.013,.015),(.011,0)],n,lobes=7,flute=.039)
            for k in range(7):
                o=at(p,k*tau/7,.047,.015)
                w.oval('plait',o,.012,.0012,.014,w.res(9,5),4)
                if not w.low:w.ring('salt',o,.013,.0016,9,4)
    elif i==5:
        for j in range(w.res(11,7)):
            a=j*2.4
            p=(.041*sin(a),.041+.005*j,.024*cos(a))
            leaf(w,p,a,.134,.055,.059+.054*sin(a),'plum' if j%3 else 'fern',.27)
    elif i==7:
        for j in range(w.res(8,5)):
            a=j*2.41
            x=.104*sin(a)
            z=.076*cos(a)
            rows=[]
            for k in range(w.res(15,8)):
                t=k/w.res(14,7)
                r=.053*(1-.597*t)
                rows.append([(x+r*cos(t*tau*1.2),.045+.082*t+y,z+r*sin(t*tau*1.2)) for y in (0,.026)])
            w.grid('amber',rows)
            w.grid('salt',[[(x+.001,y,z+.002) for x,y,z in row] for row in rows],flip=True)
    else:
        for j in range(7):
            p=polar(j*2.39,.064+.008*j,.038)
            d=norm(add(mul(axis(2.39*j),.412),UP))
            w.spin('salt',p,[(0,0),(.047,0),(.042,.081),(.024,.118),(.001,.155)],w.res(13,7),d)
            if not w.low:
                for k in range(3):w.ring('tea',add(p,mul(d,.036+k*.031)),.045-.0045*k,.0039,11,4,d)
    w.hook('Handle',(.247,.069,0))

def stool(w):
    for j in range(3):
        a=j*tau/3
        w.stem('timber',polar(a,.273,.0),polar(a,.194,.621),.041,.032,w.res(10,6))
        w.stem('cast',polar(a,.273,.004),polar(a,.263,.067),.047,.044,w.res(10,6))
    w.ring('bark',(0,.239,0),.239,.023,w.res(24,10),w.res(7,4))
    w.spin('timber',ORIGIN,[(0,.58),(.304,.58),(.324,.591),(.321,.645),(.302,.658),(0,.658)],w.res(24,12))
    if not w.low:w.ring('rubbed',(0,.619,0),.322,.006,24,5)
    w.hook('Tray',(0,.658,0))

def reedbed(w):
    rng=random.Random(3919)
    for j in range(w.res(15,8)):
        a=2.4*j
        p=polar(a,rng.random()*.25,.002)
        leaf(w,p,a,rng.uniform(.183,.521),rng.uniform(.037,.083),rng.uniform(.162,.451),'leaf' if j%4==0 else 'fern',rng.uniform(-.32,.32))
    for j in range(w.res(4,2)):
        a=2.4*j
        p=polar(a,.179)
        q=polar(a+.192,.363,.556+.066*sin(j))
        w.sweep('leaf',bez(p,add(p,(0,.372,0)),add(q,(0,-.058,.024)),q,w.res(9,5)),.008,5)
        w.stem('reed',q,add(q,mul(norm((sin(a)*.34,1,cos(a)*.34)),.137)),.021,.012,w.res(8,5))
        if not w.low:
            for k in range(5):leaf(w,q,tau*k/5,.051,.014,.023,'pearl')

def jugs(w):
    for j,(p,r,h,g) in enumerate([((-.221,0,.017),.243,.471,'lake'),((.161,0,.209),.17,.392,'pearl'),((.243,0,-.196),.194,.565,'sumi')]):
        n=w.res(25,11)
        w.spin(g,p,[(0,0),(r*.49,0),(r*.73,h*.11),(r,h*.533),(r*.932,h*.726),(r*.58,h*.889),(r*.63,h),(r*.485,h),(r*.459,h*.812),(0,h*.74)],n)
        w.ring('gilt',add(p,(0,h,0)),r*.571,.011,n,5)
        w.spin('plait',p,[(0,h*.954),(r*.529,h*.955),(r*.677,h+.033),(r*.238,h+.076),(0,h+.081)],n)
        for v in range(w.res(3,1)):w.ring('reed',add(p,(0,h*.844+v*.008,0)),r*(.688-.031*v),.008,n,5)
        if not w.low:
            pts=bez(add(p,(-r*.681,h*.842,0)),add(p,(-r*1.421,h*1.022,0)),add(p,(-r*1.23,h*.503,0)),add(p,(-r*.983,h*.506,0)),11)
            w.sweep('rubbed',pts,.017,7)
            w.hewn('linen',add(p,(0,h*.471,r*.973)),(.13,h*.227,.011),.003)

def linens(w):
    for j in range(4):
        y=j*.067
        a=sin(j*2.276)*.088
        w.hewn('linen' if j!=1 else 'indigo',(0,y,0),(.617,.067,.395),.027,a)
        if not w.low:
            for s in (-1,1):
                w.hewn('plait',ry((s*.251,y+.002,0),a),(.014,.066,.398),.004,a)
            w.stem('plait',ry((-.251,y+.034,.198),a),ry((.251,y+.034,.198),a),.003,n=5)
    w.stem('bark',(-.27,.279,-.133),(.124,.279,.054),.012,.018,9)
    w.oval('jade',(.161,.281,.068),.087,.013,.046,w.res(18,9),w.res(8,4))

def outcrop(w,index):
    rng=random.Random(index*169+97)
    count=w.res(6,4)
    for j in range(count):
        p=polar(j*2.389,.691*rng.random(),-.062)
        h=rng.uniform(.36,.882)*(.664 if j>2 else 1.097)
        r=rng.uniform(.359,.598)
        n=w.res(12,7)
        dips=[rng.uniform(.786,1.2) for _ in range(n)]
        for k in range(3):
            rows=[]
            frac=(.402,.756,1.)[k]
            for t,rr in ((0,.977),(.165,1.031),(.852,.991),(1,.884),(1.025,.014)):
                y=((.0,.389,.739)[k]+t*(.407,.369,.26)[k])*h
                row=[]
                for i in range(n+1):
                    a=i*tau/n
                    q=r*rr*dips[i%n]*(1-.153*k)
                    row.append(add(p,(q*sin(a)+y*.17,y+.081*q*cos(a),q*cos(a)*.898)))
                rows.append(row)
            w.grid(('rock','wet','porous','bluestone','ochre')[(k+index*3+j%2)%5],rows,closed=True)
        if j<=2 and not w.low:
            for z in range(4):
                a=tau*z/4
                leaf(w,at(p,a,r*.425,h*.938),a,.145,.047,.052,'fern')

def life_items():
    items=[('flavor%02d'%i,FLAVORS[i]+'箩',tray,i) for i in range(9)]
    items.extend([(k,title,fn,None) for k,title,fn in [
        ('stool','三足供盘凳',stool),('reeds','石隙灯心草',reedbed),
        ('jugs','封口药瓮',jugs),('linens','归还的浴巾与匙',linens)]])
    items.extend([('outcrop%d'%i,'泉边矿脊'+str(i+1),outcrop,i) for i in range(3)])
    return items
