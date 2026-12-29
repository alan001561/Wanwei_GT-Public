# -*- coding: utf-8 -*-
"""汤院装配件。门心、窗心、灯钩、各层搁板的承托面都以成品尺寸登记。"""
from q39_geometry import *

def lantern(w):
    n=w.res(32,12)
    w.spin('paper',ORIGIN,[(.094,.084),(.181,.119),(.216,.212),(.219,.35),(.199,.399),(.143,.471),(.071,.487)],n,lobes=8,flute=.023)
    for y in (.09,.47):
        w.spin('cast',(0,y,0),[(0,-.031),(.14,-.031),(.173,-.018),(.166,.016),(.112,.048),(0,.048)],n)
        w.ring('gilt',(0,y,0),.17,.01,n,5)
    w.spin('black',ORIGIN,[(0,0),(.094,0),(.092,.066),(.135,.083),(0,.094)],n)
    w.ring('rubbed',(0,.552,0),.073,.013,w.res(16,8),5,FRONT)
    for j in range(8):
        a=tau*j/8
        w.sweep('rubbed',[polar(a,r,h) for r,h in [(.15,.107),(.191,.143),(.226,.241),(.219,.357),(.195,.408),(.151,.466)]],.006,w.res(6,4))
    if not w.low:
        for j in range(1,7):w.ring('vermilion',(0,.163+.036*j,0),.22-.016*((j-3.5)/2.5)**2,.0028,n,4)
        for side in (-1,1):
            pts=bez((side*.08,.122,.151),(side*.178,.253,.194),(side*.22,.204,.198),(side*.196,.047,.236),9)
            w.sweep('vermilion',pts,.007,6)
            w.stem('vermilion',pts[-1],(pts[-1][0],.003,pts[-1][2]+.014),.013,.023)
    w.hook('Hang',(0,.637,0))
    w.hook('Light',(0,.274,0))

def pier(w):
    n=w.res(14,8)
    w.spin('bluestone',ORIGIN,[(0,0),(.364,0),(.395,.078),(.373,.162),(.254,.239),(.225,.709),(.29,.823),(.283,.894),(0,.895)],n,lobes=4,flute=.052)
    w.spin('cast',(0,.78,0),[(.202,0),(.322,.066),(.29,.098),(.329,.134),(.322,.165),(0,.165)],n)
    w.ring('gilt',(0,.241,0),.269,.017,n,5)
    if not w.low:
        for j in range(4):
            a=j*pi/2
            w.hewn('oxidized',polar(a,.252,.303),(.133,.309,.023),.009,a)
            w.oval('rubbed',polar(a,.282,.532),.036,.054,.036,8,6)
    w.hook('Lamp',(0,.945,0))

def stand(w):
    # 引泉台。铜栓和兽口置于同一垂直装配面，两只阀轮互不共轴。
    w.hewn('bluestone',ORIGIN,(5.12,.2,1.62),.078)
    w.hewn('tufa',(0,.2,-.164),(4.76,1.357,1.024),.112)
    w.hewn('bluestone',(0,1.557,-.173),(4.874,.132,1.118),.047)
    w.hewn('cast',(0,1.683,-.173),(4.92,.068,1.145),.024)
    w.hewn('wet',(0,.199,.549),(2.023,.179,.512),.058)
    for side in (-1,1):
        x=side*1.603
        w.spin('cast',(x,1.071,.342),[(0,0),(.514,.002),(.539,.041),(.501,.096),(0,.104)],w.res(36,14),FRONT)
        w.ring('rubbed',(x,1.071,.446),.484,.021,w.res(36,14),6,FRONT)
        w.stem('cast',(side*2.13,.446,-.32),(side*2.13,1.826,-.32),.142,n=w.res(16,8))
        w.sweep('oxidized',bez((side*2.13,1.812,-.32),(side*2.13,2.21,-.32),(side*1.39,1.98,-.34),(side*.346,1.982,-.34),w.res(12,5)),.107,w.res(12,6))
        for j in range(5 if w.low else 13):
            a=(j/(4 if w.low else 12)-.5)*pi*1.31
            dx=.438*sin(a)
            dy=.438*cos(a)
            w.stem('gilt' if j%3==0 else 'jade',(x+dx,1.071+dy,.461),(x+dx*1.081,1.071+dy*1.081,.461),.012,n=w.res(7,4))
    w.spin('tufa',(0,1.421,-.271),[(0,.0),(.754,.023),(.795,.476),(.744,.604),(0,.604)],w.res(32,14),FRONT)
    if not w.low:
        for j in (-2,-1,0,1,2):
            w.hewn('wet',(j*.33,.358,.671),(.203,.03,.245),.009)
        for s in (-1,1):
            w.ring('rubbed',(2.13*s,1.792,-.32),.148,.026,16,6)
            w.hewn('cast',(s*2.335,.211,.0),(.122,1.335,.906),.037)
    w.hook('Mask',(0,1.416,.335))
    w.hook('Mix',(-1.603,1.071,.626))
    w.hook('Flow',(1.603,1.071,.626))
    w.hook('Fill',(0,.696,1.381))
    w.hook('Drain',(0,.38,1.54))

def shelf(w):
    for s in (-1,1):
        x=s*1.133
        for d in (-1,1):
            z=d*.232
            w.hewn('bark',(x,0,z),(.119,1.79,.111),.016)
            w.hewn('cast',(x,0,z),(.139,.111,.137),.012)
            if not w.low:
                for y in (.545,.91,1.275,1.709):
                    w.hewn('rubbed',(x,y,z),(.126,.044,.123),.01)
        for j in range(3):
            w.stem('timber',(x,.151+j*.448,-.219),(x,.58+j*.448,.212),.029,n=w.res(8,5))
    w.hewn('lacquer',(0,1.708,0),(2.511,.084,.714),.021)
    w.hewn('indigo',(0,1.339,-.245),(2.203,.365,.027),.009)
    for j in range(3):
        y=.592+.365*j
        w.hewn('timber',(0,y-.069,0),(2.311,.069,.554),.018)
        w.hewn('oxidized',(0,y-.052,.273),(2.291,.048,.024),.009)
        for i in range(4):
            p=((i-1.5)*.514,y,.006)
            w.hook('Bowl%02d'%(i+4*j),p)
            if not w.low:
                w.hewn('linen',(p[0],y-.052,.294),(.24,.04,.012),.003)
                w.ring('gilt',(p[0],y-.032,.302),.012,.003,10,4,FRONT)
    w.hewn('timber',(0,.105,-.004),(2.171,.346,.424),.029)
    for i in (-1,1):
        w.hewn('lacquer',(i*.525,.172,.195),(.991,.249,.053),.017)
        w.ring('gilt',(i*.525,.289,.238),.054,.012,16,5,FRONT)
    w.hook('Preview',(0,1.11,.537))

def table(w):
    for j in (-1,1):
        for k in (-1,1):
            x=j*.741
            z=k*.271
            w.hewn('bark',(x,0,z),(.104,.721,.104),.016)
            w.hewn('cast',(x,0,z),(.113,.082,.119),.017)
            if not w.low:
                w.sweep('lacquer',bez((x,.434,z),(x,.674,z),(x*.76,.608,z),(x*.541,.689,z),8),.033,7)
        w.hewn('timber',(j*.741,.142,0),(.083,.071,.537),.013)
        w.hewn('timber',(0,.612,j*.271),(1.459,.109,.071),.016)
    w.hewn('lacquer',(0,.71,0),(1.886,.082,.851),.022)
    w.hewn('indigo',(0,.79,0),(.803,.006,.82),.002)
    if not w.low:
        for s in (-1,1):
            w.hewn('plait',(s*.37,.796,0),(.021,.002,.804),.0005)
            for j in range(9):
                x=(j-4)*.086
                w.sweep('linen',[(x,.794,s*.398),(x,.785,s*.433),(x,.709,s*.442)],.006,5)
        for i in (-1,1):
            w.stem('bark',(.519+i*.022,.803,-.143),(.512+i*.016,.804,.157),.005,.009,8)
        w.oval('pearl',(.517,.8,-.073),.073,.012,.022)
    w.hook('Serve',(0,.796,0))
    w.hook('Lamp',(-.644,.792,0))

def roof(w):
    # 分列瓦垄与翼角。每列有向上起翘的檐线，檩条、瓦当和滴水分别建模。
    n=w.res(34,12)
    rows=w.res(9,5)
    half=7.72
    def line(t,k,side):
        edge=abs(t)**3.84
        return (t*(half-.756*(1-k)),(1-k)**1.66*2.72+edge*(.194+.847*k*k),side*k*5.71)
    for side in (-1,1):
        grid=[[line(-1+2*i/n,j/rows,side) for i in range(n+1)] for j in range(rows+1)]
        uv=[[(i*7/n,j*3/rows) for i in range(n+1)] for j in range(rows+1)]
        w.grid('teal',grid,uv,flip=side==1)
        w.grid('bark',[[(x,y-.128,z) for x,y,z in row] for row in grid],uv,flip=side==-1)
        w.sweep('lacquer',[(x,y-.13,z) for x,y,z in grid[-1]],.123,w.res(8,5))
        w.sweep('gilt',[(x,y-.166,z+.119*side) for x,y,z in grid[-1]],.026,w.res(6,4))
        for i in range(n+1):
            t=-1+2*i/n
            ridge=[add(line(t,j/rows,side),(0,.018,0)) for j in range(rows+1)]
            w.sweep('tile',ridge,.081 if i not in (0,n) else .155,w.res(7,5))
            if not w.low:
                end=ridge[-1]
                w.stem('tile',end,add(end,(0,-.039,.138*side)),.104,.113,10)
                w.ring('rubbed',add(end,(0,-.041,.14*side)),.079,.015,10,5,FRONT)
                w.oval('jade',add(end,(0,-.041,.15*side)),.046,.046,.017,8,5)
                if i%2==0:
                    w.sweep('timber',[(x,y-.181,z) for x,y,z in ridge],.086,7)
        for s in (-1,1):
            cur=[(x,y-.104,z) for x,y,z in (row[0 if s<0 else -1] for row in grid)]
            w.sweep('timber',cur,.125,w.res(8,5))
            last=cur[-1]
            pts=bez(add(last,(-s*.644,-.276,-side*.568)),last,add(last,(s*.548,.288,side*.391)),add(last,(s*.61,.87,side*.639)),w.res(13,5))
            w.sweep('rubbed',pts,[.182-.147*i/(len(pts)-1) for i in range(len(pts))],w.res(9,5))
    w.sweep('tile',[line(-1+2*i/n,0,1) for i in range(n+1)],.221,w.res(12,6))
    for s in (-1,1):
        pts=bez((s*6.585,2.893,0),(s*7.652,2.945,0),(s*7.591,3.72,0),(s*7.306,3.877,0),w.res(15,6))
        w.sweep('cast',pts,[.264-.201*i/(len(pts)-1) for i in range(len(pts))],w.res(11,6))
        w.hook('EaveL' if s<0 else 'EaveR',(s*5.86,-.24,4.52))
    w.hook('Ridge',(0,2.72,0))

def hall(w):
    n=w.res(16,8)
    # 双侧榫接透窗。正门 4.4 米净空，背面为透格长窗，后窗位置不冒充出口。
    for side in (-1,1):
        for j in (-1,0,1):
            x=side*6.2
            z=j*4.2
            w.spin('bluestone',(x,0,z),[(0,0),(.345,0),(.355,.124),(.317,.289),(.246,.391),(0,.391)],n)
            w.stem('lacquer',(x,.34,z),(x,3.82,z),.211,.184,n=n)
            for y in (.434,3.18,3.46):
                w.ring('rubbed',(x,y,z),.208,.027,n,6)
            for i in range(3):
                r=.61+.34*i
                w.hewn('timber' if i!=1 else 'oxidized',(x,3.33+i*.163,z),(r,.167,.317),.029,pi*.5*(i%2))
            if not w.low:
                for v in (-1,1):
                    pts=bez((x,2.65,z),(x,3.34,z),(x+v*.537,3.26,z),(x+v*.884,3.552,z),8)
                    w.sweep('rubbed',pts,.059,7)
        for z in (-2.1,2.1):
            panel(w,(side*6.2,0,z),3.96,pi*.5*side)
        for z in (-4.2,4.2):
            panel(w,(side*4.241,0,z),3.734,0 if z>0 else pi)
        w.hewn('lacquer',(0,3.57,side*4.2),(13.398,.271,.313),.042)
        w.hewn('bark',(side*6.2,3.57,0),(.284,.292,9.495),.037)
        w.hewn('cast',(side*2.372,0,4.2),(.393,.253,.488),.051)
        w.hewn('lacquer',(side*2.372,.242,4.2),(.308,3.405,.312),.033)
        w.hewn('rubbed',(side*2.372,2.936,4.2),(.344,.064,.346),.017)
        w.hewn('timber',(side*2.387,0,-4.2),(.296,3.656,.294),.032)
    panel(w,(0,0,-4.2),4.58,pi)
    w.hewn('timber',(0,3.02,4.2),(4.808,.551,.255),.051)
    w.hewn('black',(0,3.052,4.354),(3.081,.467,.074),.025)
    for j in (-1,1):
        w.hewn('gilt',(0,3.267+j*.195,4.391),(3.066,.027,.021),.006)
    w.hewn('tufa',(0,-.007,4.194),(4.441,.016,.601),.006)
    for j in range(-2,3):
        x=j*.791
        pts=[(x+k*.07,2.969+.039*cos(k*.485),4.23+.026*sin(k*.982)) for k in range(-5,6)]
        cloth=[[(a,b-t*(.524+.091*cos(j)),c+.083*t*t) for a,b,c in pts] for t in (0,.5,1)]
        w.grid('indigo',cloth,flip=True)
        w.grid('indigo',[[(a,b,c-.007) for a,b,c in row] for row in cloth])
        w.sweep('plait',cloth[-1],.017,5)
        if not w.low:w.ring('linen',(x,2.695,4.324),.102,.01,15,5,FRONT)
    w.hook('Door',(0,0,4.2))
    w.hook('WindowL',(-6.2,1.734,2.1))
    w.hook('WindowR',(6.2,1.734,2.1))
    w.hook('Roof',(0,3.875,0))
    w.hook('Sign',(0,3.276,4.404))
    w.hook('Bath',(0,0,-1.32))
    w.hook('Story',(4.856,0,.546))

def panel(w,p,width,a):
    def local(x,y,z=0):return add(p,ry((x,y,z),a))
    for m,y,h,d in [('bluestone',0,.226,.297),('tufa',.226,.731,.198),('timber',.936,.114,.303),('bark',2.697,.101,.266),('ochre',2.783,.552,.21),('timber',3.331,.232,.272)]:
        w.hewn(m,local(0,y),(width,h,d),min(.027,h*.21),a,grain=1.45)
    for j in range(1,5 if w.low else 10):
        x=width*(j/(5 if w.low else 10)-.5)
        w.hewn('timber',local(x,1.018),(.057,1.724,.091),.009,a)
    if not w.low:
        for y in (1.251,1.476,2.291,2.516):w.hewn('bark',local(0,y),(width,.041,.077),.006,a)
        for j in (-1,0,1):
            x=j*width*.296
            pts=[local(x+u,1.878+v,.072) for u,v in [(-.344,0),(0,.369),(.344,0),(0,-.369),(-.344,0)]]
            w.sweep('rubbed',pts,.021,6)
            w.oval('jade',local(x,1.878,.049),.061,.067,.061,9,6)
        for j in (-1,1):
            w.hewn('porous',local(j*width*.258,.25,.102),(width*.398,.543,.04),.012,a)

def bath(w):
    # 矿华池边由连续分瓣的泉石砌成，背部进水，前方两级坐台。
    n=w.res(28,14)
    w.spin('wet',ORIGIN,[(0,0),(1,0),(1,.19),(.932,.35),(.893,.38),(.856,.319),(.821,.091),(0,.089)],n,ell=(2.941,1.612),tile=(4,1))
    for j in range(n):
        def edge(r,h):
            return [(sin((j+t)*tau/n)*r*2.927,h,cos((j+t)*tau/n)*r*1.607) for t in (.012,.5,.988)]
        cap=[edge(1.009,.295),edge(1.007,.392),edge(.991,.416),edge(.849,.415),edge(.836,.39),edge(.836,.27)]
        w.grid(('tufa','porous','tufa','ochre','tufa')[j%5],cap)
        w.grid('wet',[[row[q] for row in cap] for q in (0,2)])
    w.hewn('wet',(0,.0,1.723),(2.432,.134,.522),.039)
    w.hewn('porous',(0,.133,1.561),(2.24,.118,.423),.041)
    w.hewn('rock',(0,0,-1.765),(2.484,.412,.812),.071)
    w.hewn('tufa',(0,.41,-1.835),(1.884,.631,.639),.077)
    w.hook('Mask',(0,.929,-1.503))
    w.hook('Water',(0,.33,0))
    w.hook('Sit',(0,.25,1.663))

def portico(w):
    # 横跨路心的一架引路牌楼，不封路。
    for s in (-1,1):
        x=4.75*s
        w.hewn('bluestone',(x,0,0),(1.085,.332,1.142),.077)
        w.hewn('tufa',(x,.332,0),(.77,.773,.816),.069)
        w.stem('lacquer',(x,1.102,0),(x,5.147,0),.296,.254,w.res(19,9))
        for y in (1.128,4.051,4.622):
            w.ring('cast',(x,y,0),.294,.053,w.res(18,8),6)
        w.hewn('timber',(x,4.617,0),(1.873,.253,.481),.034)
        w.hewn('oxidized',(x,4.846,0),(.628,.291,1.513),.032)
        w.sweep('timber',bez((x,3.284,0),(x,4.33,0),(x-s*1.128,4.108,0),(x-s*1.759,4.372,0),w.res(12,6)),.126,w.res(10,5))
    w.hewn('lacquer',(0,4.291,0),(11.812,.331,.469),.043)
    w.hewn('bark',(0,5.074,0),(11.934,.238,.746),.048)
    w.hewn('oxidized',(0,4.009,0),(3.685,1.03,.61),.047)
    for s in (-1,1):
        w.hewn('rubbed',(0,4.111,s*.316),(3.581,.066,.071),.017)
        w.hewn('rubbed',(0,4.859,s*.316),(3.581,.066,.071),.017)
    n=w.res(28,11)
    for side in (-1,1):
        rows=[]
        for t in (0,.29,.69,1):
            rows.append([(u*(5.99+.53*t),5.161+.977*(1-t)**1.45+.735*abs(u)**4,side*1.46*t) for u in [-1+2*j/n for j in range(n+1)]])
        w.grid('tile',rows,flip=side==1)
        w.grid('bark',[[(x,y-.119,z) for x,y,z in row] for row in rows],flip=side==-1)
        w.sweep('rubbed',rows[-1],.102,w.res(8,5))
        for j in range(n+1):w.sweep('teal',[row[j] for row in rows],.086,w.res(7,4))
    w.hook('Lintel',(0,4.481,.342))
    w.hook('LampL',(-3.673,3.564,.261))
    w.hook('LampR',(3.673,3.564,.261))

def courtyard_items():
    return [(k,title,fn,None) for k,title,fn in [
        ('lantern','八骨绢灯',lantern),('pier','泉路灯座',pier),('stand','双栓分泉台',stand),
        ('shelf','四列借盏架',shelf),('table','池畔食案',table),('roof','重垄翘檐',roof),
        ('hall','汤院榫窗与门架',hall),('bath','矿华折沿池',bath),('portico','循灯牌楼',portico)]]
