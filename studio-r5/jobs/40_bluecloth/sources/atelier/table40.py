"""烧作、茶食、编织与木作原尺件。底面均以 Y=0 为承托。"""
from loom40 import *
from lamps40 import lamp
from silks40 import silk

def jar(low):
    m=Model("jar","双耳接雨瓮","vessels",low)
    m.part("拉坯壁与内釉")
    profile=[(0.,.279),(.035,.282),(.081,.312),(.152,.343),(.287,.403),(.43,.444),(.661,.457),(.809,.425),(.846,.433),(.883,.453),(.913,.448),(.924,.435),(.918,.403),(.852,.396),(.676,.422),(.419,.405),(.252,.356),(.103,.267),(.084,.015)]
    m.lathe("jar",profile if not low else [profile[k] for k in (0,2,5,6,7,9,11,12,14,16,18)],segments=12 if low else 40)
    m.disk("jar",(0.,.08,0.),.28)
    for h,r in [(.092,.321),(.697,.453),(.768,.436),(.908,.453)]:
        m.ring("jade" if h>.7 else "copper",(0.,h,0.),r,.012,10 if low else 34)
    m.part("耳环")
    for s in (-1.,1.):
        m.pipe("jar",[(s*.416,.722,0.),(s*.512,.708,0.),(s*.523,.659,0.),(s*.494,.589,0.),(s*.443,.555,0.)],.032,5 if low else 11)
        if not low:m.ring("copper",(s*.498,.532,0.),.084,.009,18,X)
    if not low:
        m.part("刻水线")
        for h in [.465,.497,.529]:
            m.pipe("jade",[polar(.456,i*TAU/96,h+.031*cos(i*TAU/12)) for i in range(97)],.0045,4,False,True)
    m.hook("水位",(0.,.747,0.))
    m.hook("缸口",(0.,.925,0.))
    return m

def caddy(low):
    m=Model("caddy","笋衣三层热食提盒","table",low)
    m.part("三层屉")
    for j in range(3):
        y=j*.101
        m.lathe("vermilion" if j==1 else "lacquer",[(0.,.184),(.017,.19),(.081,.193),(.102,.196)],(0.,y,0.),caps=True)
        m.ring("brass",(0.,y+.018,0.),.19,.005)
        if not low:
            for i in range(16):
                a=i*TAU/16
                m.pipe("bamboo",[polar(.192,a,y+.021),polar(.195,a+.15,y+.056),polar(.196,a,y+.094)],.0022,4,False)
    m.part("绞提梁")
    pts=[(-.201,.065,0.),(-.21,.347,0.),(-.193,.429,0.),(-.154,.473,0.),(-.061,.501,0.),(.061,.501,0.),(.154,.473,0.),(.193,.429,0.),(.21,.347,0.),(.201,.065,0.)]
    m.pipe("bamboo",pts,.013)
    m.pipe("walnut",[(-.079,.5,0.),(.079,.5,0.)],.019)
    for sign in [-1.,1.]:
        m.bead("brass",(sign*.203,.115,0.),.017)
    m.part("食盖与封绳")
    m.lathe("vermilion",[(.294,.196),(.311,.207),(.327,.202),(.346,.173),(.357,.017)],caps=True)
    m.lathe("brass",[(.352,.019),(.369,.023),(.381,.027),(.389,.012)],caps=True)
    m.pipe("goldthread",[(-.193,.313,0.),(-.065,.355,0.),(0.,.365,0.),(.065,.355,0.),(.193,.313,0.)],.004)
    m.hook("握处",(0.,.505,0.))
    m.hook("蒸汽",(0.,.369,.077))
    m.hook("开盖轴",(-.195,.311,0.))
    return m

def bowl(low):
    m=Model("bowl","桂香藕圆与细葱","table",low)
    m.part("青白盏")
    m.lathe("china",[(0.,.065),(.013,.071),(.025,.064),(.041,.112),(.071,.146),(.134,.178),(.141,.181),(.145,.171),(.101,.147),(.065,.113),(.043,.025)])
    m.ring("jade",(0.,.137,0.),.18,.004)
    m.part("汤与藕圆")
    m.disk("soup",(0.,.114,0.),.153)
    for j in range(5):
        p=polar(.083,j*TAU/5,.122+.013*cos(j*1.368))
        m.bead("rice",p,(.044,.037,.046))
        if not low:
            for i in range(3):
                u=add(p,polar(.022,i*2.537,.031))
                m.bead("sesame",u,(.002,.002,.0045),5,3)
    for j in range(2 if low else 9):
        p=polar(.095*sin(j*.76),j*TAU/9,.161+.005*cos(j*.74))
        m.ring("spring",p,.009,.0022,5 if low else 8,axis=norm((.24*sin(j),1.,.4*cos(j))),sides=4)
    m.part("枣木箸")
    for z in (.069,.088):
        m.pipe("walnut",[(-.167,.148,z),(.236,.155,z-.02)],[.003,.005],5)
        m.pipe("vermilion",[(.163,.154,z-.016),(.235,.155,z-.02)],.0052,5)
    m.hook("蒸汽",(0.,.166,0.))
    m.hook("端取",(0.,.073,.154))
    return m

def pot(low):
    m=Model("pot","紫泥梨壶","table",low)
    m.part("梨腹")
    m.lathe("purple",[(0.,.068),(.016,.079),(.05,.11),(.089,.122),(.144,.104),(.187,.074),(.19,.068)],caps=True)
    m.part("竹把与壶嘴")
    m.pipe("purple",[(.092,.061,0.),(.149,.091,0.),(.164,.151,0.),(.217,.18,0.),(.23,.204,0.)],[.041,.033,.02,.016,.014],6 if low else 12,False)
    m.pipe("walnut",[(-.099,.074,0.),(-.14,.052,0.),(-.188,.073,0.),(-.202,.129,0.),(-.174,.169,0.),(-.129,.161,0.),(-.084,.152,0.)],.012)
    m.part("盖")
    m.lathe("purple",[(.19,.078),(.199,.082),(.211,.045),(.217,.013),(.239,.017),(.25,.006)],caps=True)
    m.ring("brass",(0.,.196,0.),.08,.0035)
    m.hook("出水",(.23,.204,0.))
    m.hook("握处",(-.197,.119,0.))
    return m

def basket(low):
    m=Model("basket","松针竹编菜篮","vessels",low)
    m.part("编篾")
    m.lathe("wicker",[(0.,.216),(.048,.236),(.23,.329),(.259,.337),(.255,.318),(.048,.217),(.022,.192)],segments=12 if low else 24)
    m.disk("bamboo",(0.,.027,0.),.218)
    m.ring("bamboo",(0.,.253,0.),.333,.013)
    if not low:
        for i in range(24):
            a=TAU*i/24
            # 底缘压在竹编足圈内，斜篾的圆管截面不再穿过承放面。
            m.pipe("bamboo",[polar(.216+.125*k/10+.005*cos(k*pi),a+.036*k,.003+k*.0247) for k in range(11)],.005,4,False)
        for k in range(10):
            m.pipe("goldthread",[polar(.221+.012*k+.005*cos(i*pi+k*pi),TAU*i/48+.036*k,.012+.024*k) for i in range(49)],.004,4,False,True)
    m.part("提梁")
    m.pipe("bamboo",[(.335*cos(pi*i/12),.24+.263*sin(pi*i/12),0.) for i in range(13)],.013)
    for j in range(7):
        p=polar(.176,j*TAU/7,.207+.056*sin(2*j))
        m.bead("loquat",p,(.081,.078,.077))
        m.pipe("leaf",[p,add(p,(.021,.103,-.02))],.008,4)
    m.hook("握处",(0.,.505,0.))
    return m

def furniture(low,bench):
    m=Model("stool" if bench else "table","矮凳" if bench else "如意榫茶案","wood",low)
    w,d,h,th=(.454,.396,.429,.037) if bench else (1.77,.832,.798,.061)
    for i in (-1.,1.):
        for j in (-1.,1.):
            a=(i*(w*.5-.049),0.,j*(d*.5-.047))
            b=(i*(w*.5-.087),h-th,j*(d*.5-.084))
            m.part("穿带腿")
            m.beam("walnut",add(a,(0.,.011,0.)),b,.064 if bench else .086)
            m.pipe("copper",[a,add(a,(0.,(h-th)*.1,0.))],.046 if bench else .062,6 if low else 10)
            if not low:
                m.beam("lacquer",mix(a,b,.69),add(b,(-i*.119,0.,0.)),.034,.047)
                m.beam("lacquer",mix(a,b,.724),add(b,(0.,0.,-j*.102)),.035,.03)
    m.part("边抹与望板")
    for sign in [-1.,1.]:
        m.beam("walnut",(-w*.5+.096,h-.101,sign*(d*.5-.081)),(w*.5-.096,h-.101,sign*(d*.5-.081)),.042,.075)
        m.beam("walnut",(sign*(w*.5-.071),h*.36,-d*.5+.07),(sign*(w*.5-.071),h*.36,d*.5-.07),.036,.045)
    for i in range(3):
        z=d*(i-1)/3
        m.beam("lacquer",(-w*.5,h-.5*th,z),(w*.5,h-.5*th,z),d/3-.001,th)
    if not low:
        for sign in (-1.,1.):
            m.pipe("brass",[(-w*.5,h-.016,sign*d*.5),(w*.5,h-.016,sign*d*.5)],.0037,5)
    m.hook("承放",(0.,h,0.))
    return m

def reel(low):
    m=Model("reel","靛线木绞盘","wood",low)
    m.part("线轴")
    m.lathe("bamboo",[(0.,.154),(.032,.154),(.043,.048),(.346,.048),(.356,.156),(.391,.154)],caps=True)
    m.part("绢纱")
    m.lathe("indigo",[(.033,.092),(.064,.133),(.22,.142),(.342,.129),(.358,.088)])
    if not low:
        for i in range(10):
            m.pipe("batik",[polar(.143,i*TAU/10+j*.157,.061+.013*j) for j in range(22)],.0028,4,False)
    m.hook("牵线",(.14,.27,0.))
    return m

def sash(low):
    m=Model("window","回纹支摘灯窗","wood",low)
    m.part("油纸")
    m.quad("window",(-1.,0.,0.),(1.,0.,0.),(1.,1.52,0.),(-1.,1.52,0.),Z)
    m.part("棂条")
    for y in [0.,.185,1.334,1.52]:
        m.beam("walnut",(-1.056,y+.032,.036),(1.056,y+.032,.036),.069,.064)
    for i in range(-4,5):
        m.beam("lacquer",(.256*i,0.,.027),(.256*i,1.552,.027),.044,.048)
        if not low and i!=4:
            for yy in (.116,1.442):
                m.beam("vermilion",(.256*i+.118,yy-.095,.051),(.256*i+.118,yy+.098,.051),.026,.026)
    if not low:
        for x in (-.513,.0,.513):
            m.pipe("brass",[(x-.24,.756,.06),(x,1.118,.06),(x+.24,.756,.06),(x,.393,.06),(x-.24,.756,.06)],.024,5,False,True)
            m.ring("brass",(x,.756,.064),.121,.016,16,Z)
    m.hook("上翻轴",(0.,1.576,0.))
    m.hook("支棍",(.822,.038,.076))
    return m

def sprig(low):
    m=Model("fern","石缝凤尾蕨","shore",low)
    m.lathe("leaf",[(0.,.022),(.009,.017),(.027,.009)],segments=6 if low else 10,caps=True)
    for i in range(5 if low else 9):
        a=i*2.39996
        r=.27+.19*abs(cos(i*.84))
        h=.18+.21*abs(sin(i*.36))
        def spine(v): return polar(r*v,a,.005+.027*v+h*sin(v*pi*.81))
        m.pipe("leaf",[spine(i/6) for i in range(7)],.004,4,False)
        if low:
            m.surface("leaf",1,5,lambda u,v:add(spine(v),polar((u-.5)*.073*sin(pi*v)+.002,a+pi*.5)),1)
        else:
            for j in range(1,9):
                v=j*.108
                for side in [-1,1]:
                    def leaf(u,t):
                        base=add(spine(v),polar(t*(.025+.096*sin(pi*v)),a+side*.94,t*.014))
                        return add(base,polar((u-.5)*(.003+.041*sin(pi*t)),a+.11,.016*sin(t*pi)))
                    m.surface("leaf",1,3,leaf,-side)
    m.hook("根际",ZERO)
    return m

if __name__=="__main__":
    export_all([lambda low,n=i:lamp(n,low) for i in range(1,21)]+[lambda low,n=i:silk(n,low) for i in range(1,9)]
               +[jar,caddy,bowl,pot,basket,lambda low:furniture(low,False),lambda low:furniture(low,True),reel,sash,sprig])
