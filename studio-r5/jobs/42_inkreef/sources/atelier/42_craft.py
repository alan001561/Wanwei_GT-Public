"""珊庭民用器物及可重复拼接的建筑构件。"""
from math import cos,sin,pi
from importlib import import_module
g=import_module('42_curves')
at,blend,T=g.at,g.blend,g.T


def stove(b):
    # 岩砌灶腹、铜箍、陶釜、两耳、竹勺和一圈粥面。
    b.lathe('slate',(0,0,0),[(0,0),(.64,0),(.69,.065),(.663,.184),(.58,.253),(.52,.56),(.575,.62),(.559,.71),(.49,.74),(.37,.69),(.33,.34),(0,.28)],n=42)
    for j in range(9):
        a=j*T/9
        if j in (2,3): continue
        b.plank('rock',(.527*cos(a),.399,.527*sin(a)),(.159,.34,.356),'acb5b2',a,.052)
    b.egg('rock',(0,.388,.492),(.267,.196,.086),'393643')
    for j in range(3):
        b.tube('wood',[(-.196+j*.16,.203,.717),(.01,.367,.501)],(.039,.053),'754535',9)
        b.egg('paper',(-.127+j*.125,.375,.562),(.057,.105+j*.022,.046),'ff8839',10)
    b.hoop('brass',(0,.176,0),.664,.023)
    b.hoop('brass',(0,.62,0),.57,.032)
    b.lathe('glaze',(0,0,0),[(0,.649),(.236,.649),(.39,.738),(.461,.86),(.452,.986),(.409,1.053),(.441,1.079),(.445,1.126),(.405,1.138),(.384,1.118),(.41,.979),(.389,.861),(.254,.762),(0,.72)],n=48)
    b.hoop('brass',(0,1.112,0),.431,.018)
    for k in (-1,1):
        b.hoop('brass',(k*.495,1.038,0),.111,.028,vertical=True,squash=.68)
        b.tube('brass',[(k*.398,.881,0),(k*.47,.951,0),(k*.531,.958,0)],(.04,.032,.024))
    b.egg('rice',(0,1.038,0),(.394,.034,.398),'fbdbb0',25)
    b.tube('wood',[(.184,1.054,-.156),(.39,1.229,-.282),(.593,1.4,-.392)],[.023,.019,.024])
    b.egg('wood',(.151,1.069,-.144),(.1,.036,.057),'eedfac',13,-.42)
    for i in range(5):
        t=i*2.4
        b.egg('leaf',(.21*cos(t),1.072,.201*sin(t)),(.053,.008,.019),'ffefbe',9,t)
    b.point('steam',(0,1.076,0))
    b.point('serve',(0,1.15,.48))
    b.point('fire',(0,.41,.67))


def bowl(b):
    b.lathe('glaze',(0,0,0),[(0,0),(.066,0),(.07,.022),(.116,.044),(.163,.088),(.175,.135),(.186,.151),(.179,.159),(.168,.149),(.129,.075),(0,.029)],n=36)
    b.hoop('brass',(0,.152,0),.181,.005)
    b.egg('rice',(0,.135,0),(.167,.027,.168),'fff5db',25)
    for j in range(5 if b.low else 12):
        a=j*2.4
        r=.038+.088*(.5+.5*cos(j*2.))
        b.egg('leaf' if j%3 else 'nacre',(r*cos(a),.161,r*sin(a)),(.018,.008,.007),'ffffff' if j%3 else 'ff9768',8,a)
    b.tube('wood',[(.083,.157,0),(.251,.224,0)],(.009,.012))
    b.point('pickup',(0,.095,.02))
    b.point('steam',(0,.164,0))


def lamp(b):
    b.lathe('slate',(0,0,0),[(0,0),(.282,0),(.294,.062),(.26,.127),(.19,.146),(.135,.232),(.119,.624),(.207,.688),(.226,.766),(.187,.797),(0,.79)],n=18)
    b.hoop('brass',(0,.2,0),.151,.017)
    b.lathe('paper',(0,0,0),[(.152,.79),(.216,.857),(.232,1.053),(.209,1.217),(.159,1.267)],'fff0b8',22)
    for j in range(8):
        a=j*T/8
        b.tube('brass',[(r*cos(a),y,r*sin(a)) for r,y in [(.16,.778),(.226,.858),(.239,1.05),(.217,1.209),(.162,1.278)]],.01,sides=6)
    b.lathe('glaze',(0,0,0),[(0,1.282),(.22,1.222),(.337,1.248),(.34,1.28),(.24,1.319),(.124,1.416),(.058,1.48),(0,1.49)],n=28,distort=lambda x,y,z,a,v:(x,y+.041*cos(4*a)*(x*x+z*z)*8,z))
    b.hoop('brass',(0,1.236,0),.22,.015)
    b.egg('brass',(0,1.504,0),(.062,.09,.062))
    b.point('wick',(0,1.046,0))
    b.point('ground',(0,0,0))


def bench(b):
    for s in (-1,1):
        for z in (-.36,.36):
            b.tube('wood',[(.911*s,0,z),(.856*s,.624,z*.89)],(.065,.072),sides=8)
            b.hoop('brass',(.902*s,.105,z*.99),.061,.009,n=14)
        b.plank('wood',(.86*s,.545,0),(.16,.155,.95),'d4b499')
        b.plank('wood',(0,.538,.34*s),(1.72,.156,.066),'aa876c')
    for j in range(5):
        b.plank('wood',(0,.678,(j-2)*.203),(2.36,.118,.202),['f5e2da','ebc6aa'][j%2])
    for s in (-1,1):
        b.plank('brass',(1.079*s,.678,0),(.066,.125,1.022),'edc894')
        b.point('seat_e' if s>0 else 'seat_w',(.51*s,.737,0))
    b.point('dish',(0,.737,0))


def urn(b):
    b.lathe('glaze',(0,0,0),[(0,0),(.21,0),(.22,.058),(.274,.145),(.316,.417),(.308,.553),(.236,.64),(.156,.694),(.149,.731),(.167,.754),(.176,.79),(.134,.8),(.11,.752),(.134,.686),(.212,.619),(.257,.43),(.21,.19),(0,.09)],n=32)
    for i in range(3):
        b.hoop('hemp',(0,.684+i*.018,0),.184-.009*i,.013)
    for s in (-1,1):
        b.hoop('brass',(.294*s,.535,0),.076,.017,vertical=True,squash=1.32)
    b.point('neck',(0,.79,0))


def basket(b):
    b.lathe('hemp',(0,0,0),[(0,0),(.215,0),(.342,.328),(.333,.336),(.289,.291),(.196,.051),(0,.048)],'ceaa8f',25)
    for j in range(5 if b.low else 12):
        t=j/(4 if b.low else 11)
        b.hoop('hemp',(0,.045+t*.288,0),.239+.112*t,.016,'e5bd88',24)
    for j in range(6 if b.low else 12):
        a=j*T/(6 if b.low else 12)
        b.tube('wood',[(.215*cos(a),0,.215*sin(a)),(.356*cos(a),.346,.356*sin(a))],(.021,.014),'edd6ba',6)
    b.tube('hemp',[(.338*cos(i*pi/14),.33+.349*sin(i*pi/14),0) for i in range(15)],.021)
    b.point('pickup',(0,.68,0))
    b.point('tray',(0,.235,0))


def arch(b):
    # 拱肋净宽 6 米，腰线 2.78 米，拱顶标高 5.22 米。
    for s in (-1,1):
        b.plank('slate',(s*3.34,.209,0),(.94,.418,1.18))
        b.plank('brass',(s*3.34,.443,0),(.825,.073,1.045))
        b.plank('rock',(s*3.34,1.588,0),(.67,2.23,.922),'cad2cc',0,.073)
        for z in (-1,1):
            b.plank('glaze',(s*3.34,1.59,z*.469),(.42,1.96,.062))
            for h in (.81,2.36):
                b.hoop('brass',(s*3.34,h,z*.516),.104,.017,vertical=True,squash=1.28)
        b.plank('brass',(s*3.34,2.623,0),(.75,.067,.978))
        b.plank('slate',(s*3.34,2.749,0),(.896,.213,1.173))
        b.point('jamb_e' if s==1 else 'jamb_w',(s*3.,0,0))
    for j in range(15):
        a=(j+.5)*pi/15.
        key=j==7
        w=.879 if key else .617
        def fn(u,v,i,l):
            t=a+(u-.5)*pi/15.17
            rr,zz=[(0,-.415),(0,.415),(.057,.484),(w-.052,.484),(w,.405),(w,-.41),(w-.054,-.475),(.057,-.475),(0,-.415)][l]
            return ((3+rr)*cos(t),2.799+(2.43+rr)*sin(t),zz*(1.24 if key else 1))
        b.grid('glaze' if key else 'slate',1 if b.low else 3,8,fn,('ffffff','cfdacc','d6c6af')[j%3])
        for q in [0.,1.]:
            def end(u,v,i,l):
                r=v*w
                t=a+(q-.5)*pi/15.17
                return (cos(t)*(3+r),2.799+sin(t)*(2.43+r),(u-.5)*.814)
            b.grid('slate',1,1,end,flip=q==1)
    for s in (-1,1):
        for width in (.116,.53):
            b.tube('brass',[((3+width)*cos(j*pi/ thirty),2.793+(2.43+width)*sin(j*pi/thirty),.485*s) for j in range(thirty+1)],.031,sides=7)
        b.hoop('brass',(0,5.515,.61*s),.206,.035,vertical=True)
        b.egg('paper',(0,5.507,.62*s),(.106,.141,.04),'fff9c7')
    b.point('lintel',(0,5.222,0))
    b.point('door',(0,0,0))
    b.point('sill',(0,.211,0))


def canopy(b):
    for s in (-1,1):
        for t in (-1,1):
            x,z=3.131*s,2.375*t
            b.lathe('slate',(x,0,z),[(0,0),(.341,0),(.348,.09),(.28,.153),(.246,.396),(.18,.416),(0,.416)],n=12)
            b.tube('wood',[(x,.392,z),(x,3.76,z)],(.176,.149),sides=10,repeat=(1,3))
            for y in (.53,2.93,3.32):
                b.hoop('brass',(x,y,z),.173,.022,n=14)
            for i in range(3):
                b.plank('wood',(x,3.202+i*.153,z),(.665+i*.193,.148,.469+i*.16),['b59472','eeceaf'][i%2])
            b.tube('wood',[(x,2.687,z),(x-.739*s,3.36,z)],.082,sides=8)
            b.tube('wood',[(x,2.771,z),(x,3.36,z-.793*t)],.078,sides=8)
        b.plank('wood',(3.13*s,3.602,0),(.241,.317,5.85))
        b.plank('wood',(0,3.508,2.378*s),(7.2,.315,.24),'fbddb8')
        b.plank('brass',(0,3.451,2.51*s),(6.99,.039,.031))
        # 连续起翘屋脊、滴水和不规则瓦垄。
        def roof(u,v,i,j):
            x=(u-.5)*(7.8+v*.44)
            y=5.515-1.896*v**.58+.478*abs(2*u-1)**4+.067*cos(u*T*26)
            return x,y,s*v*3.125
        b.grid('glaze',b.n(104,.5),b.n(15),roof,lambda u,v,i,j: blend('91bac7','fcf3da',v*.6+.33*(i%3)/3),s<0,(5,2))
        b.tube('brass',[roof(j/52,1,0,0) for j in range(53)],.075,sides=7,repeat=(6,1))
        for j in range(0,27,2 if b.low else 1):
            b.tube('slate',[roof(j/26,l/8,0,0) for l in range(9)],.061,'b4ced5',sides=7)
        for t in (-1,1):
            b.tube('wood',[roof(.5+.5*t,j/8,0,0) for j in range(9)],.101,sides=9)
            b.tube('brass',[(4.08*t,4.1,3.12*s),(4.31*t,4.19,3.18*s),(4.382*t,4.498,3.254*s)],(.11,.076,.005))
    b.tube('slate',[(j*.326,5.49+.466*abs(j/12)**4,0) for j in range(-12,13)],.155,sides=11)
    b.point('door',(0,0,2.375))
    b.point('eave',(0,3.326,2.57))
    b.point('window',(-3.134,1.53,0))


def drying(b):
    for s in (-1,1):
        b.tube('wood',[(s*1.328,0,0),(s*1.306,2.22,0)],(.086,.06))
        b.plank('rock',(s*1.329,.113,0),(.433,.226,.531))
    for j in range(3):
        pts=[(x*.168,2.046-.554*j-.178*(1.-(x/8)**2),0) for x in range(-8,9)]
        b.tube('hemp',pts,.022,sides=5)
        for k in range(2,16,3 if b.low else 2):
            x,y,z=pts[k]
            d=.42+.098*sin(j+k)
            b.ribbon('leaf',[(x,y,0),(x+.039,y-.121,.072),(x-.044,y-d*.77,.019),(x+.024,y-d,.052)],[.012,.162,.12,.007],'dcd88a',k*.16)
    b.point('twine',(0,1.891,.056))


def bell(b):
    b.lathe('brass',(0,0,0),[(.323,.12),(.367,.09),(.383,.149),(.318,.236),(.262,.632),(.206,.748),(.079,.81),(.071,.855),(0,.866)],n=32)
    for j in range(3):
        b.hoop('glaze',(0,.254+j*.083,0),.324-.011*j,.018)
    b.hoop('brass',(0,.845,0),.12,.029,vertical=True)
    b.tube('hemp',[(0,.728,0),(0,.119,0)],.034)
    b.egg('wood',(0,.098,0),(.079,.098,.079))
    b.point('hang',(0,.993,0))
    b.point('strike',(.291,.319,0))


thirty=30


def catalogue():
    return [('stove','双耳潮釜','烹煮',stove),('bowl','青釉鲜粥','携回',bowl),('lamp','六曲潮灯','引导',lamp),
            ('table','双箍共食案','共食',bench),('urn','潮丝储瓮','储藏',urn),('basket','折枝提篓','采集',basket),
            ('arch','嵌铜券窗','门窗',arch),('canopy','回潮小灶亭','进出',canopy),('drying','晾藻架','晾晒',drying),
            ('bell','报汐铜铃','报潮',bell)]
