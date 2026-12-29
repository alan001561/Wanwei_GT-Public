"""裁布和伞骨，第二组 UV 为开合铰接与承水权重。"""
from loom40 import *

SILKS=[
    ("晒蓝升帘","indigo","roll",4.76,2.44),
    ("留一盏长伞","umbrella","umbrella",2.08,1.18),
    ("合水双槽棚","canvas","gutter",5.8,2.73),
    ("迎茶对开绢","plum","split",3.86,2.24),
    ("花瓣折棚","goldcloth","petal",4.62,2.48),
    ("小舟弦棚","emerald","saddle",5.35,2.89),
    ("织灯流苏帘","batik","fringe",3.64,2.13),
    ("听雨拱棚","indigo","vault",5.16,2.54)]

def silk(index,low):
    title,mat,kind,w,h=SILKS[index-1]
    m=Model("cloth%02d"%index,title,"silk",low)
    m.data=dict(cut=kind,width=w,depth=h,pigment=mat)
    m.hook("固定端",ZERO)
    if index==2:
        m.part("漆柄")
        m.pipe("walnut",[(0.,-.091,0.),(0.,.233,0.),(0.,1.115,0.)],[.021,.015,.012],7 if low else 14)
        m.pipe("walnut",[(0.,-.082,0.),(.014,-.124,0.),(.064,-.142,0.),(.113,-.125,0.),(.127,-.078,0.)],.019,6 if low else 12)
        m.ring("brass",(0.,.096,0.),.02,.005)
        m.lathe("brass",[(1.063,.041),(1.084,.034),(1.13,.014),(1.172,.011)],caps=True)
        m.hook("握处",ZERO)
        m.hook("伞珠",(1.04,.633,0.))
        m.hook("檐口",(0.,.633,1.04))
        ribs=16
        def cover(u,v):
            t=u*TAU
            r=.018+1.021*v
            return polar(r*(1.-.019*(1.-cos(t*ribs))*.5*v),t,1.083-.217*v-.234*v*v-.017*(1.-cos(t*ribs))*.5*sin(pi*v))
        m.part("分水绢面")
        m.weights=lambda p:(min(1.,hypot(p[0],p[2])/1.04),max(0.,min(1.,hypot(p[0],p[2])/1.04)))
        m.surface(mat,16 if low else 64,4 if low else 13,cover,1,True,lambda u,v:(u*4,v),True)
        m.part("骨与撑条")
        for k in range(0,ribs,2 if low else 1):
            t=k/ribs
            steps=3 if low else 8
            rib=[add(cover(t,j/steps),(0.,-.011,0.)) for j in range(steps+1)]
            m.pipe("bamboo",rib,.008,4 if low else 6,False)
            m.pipe("brass",[(0.,.513,0.),add(cover(t,.48),(0.,-.02,0.))],.0055,4,False)
            if not low:
                m.bead("brass",rib[-1],.014,7,4)
                m.pipe("goldthread",[add(cover(t,j/7),(0.,.004,0.)) for j in range(1,8)],.0027,4,False)
        m.part("包缘")
        for vv in (1.,) if low else (.855,.921,1.):
            steps=16 if low else 64
            m.pipe("goldthread",[add(cover(i/steps,vv),(0.,.001,0.)) for i in range(steps+1)],.006 if vv==1. else .0035,4,False,True)
        m.weights=lambda p:(0.,0.)
        m.lathe("brass",[(.483,.023),(.521,.032),(.561,.019)],caps=True)
        return m
    m.part("横撑")
    m.pipe("bamboo",[(-w*.5-.135,0.,0.),(w*.5+.135,0.,0.)],.042,6 if low else 12)
    for s in (-1.,1.):
        m.pipe("brass",[(s*(w*.5+.098),0.,0.),(s*(w*.5+.18),0.,0.)],.053)
        m.hook("左榫" if s<0 else "右榫",(s*w*.5,0.,0.))
    if kind in ("roll","split","fringe"):
        count={"roll":1,"split":2,"fringe":7}[kind]
        gap={"roll":0.,"split":.043,"fringe":.023}[kind]
        for j in range(count):
            left=-w*.5+j*w/count+gap*.5
            breadth=w/count-gap
            folds=13 if kind=="roll" else 7 if kind=="split" else 2
            def sheet(u,v):
                x=left+u*breadth+.015*sin(v*pi*2.+j)*v
                sag=.052*sin(pi*u)**2+.018*sin(pi*2.*folds*u)
                if kind=="fringe":sag+=.094*cos(j*1.04)
                y=-(h+sag)*v
                z=.045+.066*sin(TAU*u*folds+.32*v)+.016*cos(u*TAU*folds*2)+.078*v*v
                return (x,y,z)
            m.part("绢幅%02d"%(j+1))
            m.weights=lambda p:(min(1.,max(0.,-p[1]/h)),min(1.,max(0.,-p[1]/h)))
            m.surface(mat,folds*(2 if low else 6),4 if low else 15,sheet,-1,True,lambda u,v:(u*max(1.,breadth/1.5),v))
            m.part("压脚与镶边")
            for vv in ([.993] if low else [.05,.912,.974,.999]):
                pts=folds*(2 if low else 5)
                m.pipe("goldthread",[add(sheet(k/pts,vv),(0.,0.,.007)) for k in range(pts+1)],.01 if vv>.96 else .006,4,False)
            for i in (0.,1.):
                m.pipe("bamboo" if kind=="roll" else "goldthread",[sheet(i,k/5) for k in range(6)],.012,4)
            if kind=="roll":
                m.pipe("walnut",[(left-.052,-h-.041,.129),(left+breadth+.052,-h-.041,.129)],.034)
            if kind=="fringe":
                tip=sheet(.5,1.)
                m.pipe("vermilion",[tip,add(tip,(0.,-.217,0.))],.012)
                m.bead("brass",add(tip,(0.,-.158,0.)),.034)
            if not low:
                m.part("穿绊")
                for k in range(0,folds,2):
                    p=sheet((k+.5)/folds,0.)
                    m.ring("bamboo",(p[0],0.,0.),.063,.011,10,X,4)
        m.hook("提绳",(w*.46,-h*.78,.21))
        m.hook("檐口",(0.,-h,.158))
    else:
        def canopy(u,v):
            t=2*u-1.
            x=t*w*.5
            z=.018+h*v
            if kind=="gutter":
                y=-.57*v-.31*(1.-abs(t))*(.12+.88*v)-.045*(1.-cos(4*pi*t))*sin(pi*v)
            elif kind=="petal":
                x*=.84+.16*v
                z-=.23*(1.-cos(5*pi*t))*.5*v
                y=-.612*v+.178*sin(pi*v)+.11*cos(5*pi*t)*v
            elif kind=="saddle":
                y=-.483*v-.443*(1.-t*t)*v+.128*sin(pi*v)*cos(t*pi)
            else:
                y=-.4*v-.809*t*t*(.44+.56*v)+.072*sin(pi*v)
            return x,y,z
        def bias(p):
            v=max(0.,min(1.,p[2]/h))
            return v,v*(1.-.4*min(1.,abs(p[0]/(w*.5))))
        m.weights=bias
        m.part("引水篷面")
        columns=12 if low else 46
        m.surface(mat,columns,5 if low else 15,canopy,-1,True,lambda u,v:(u*3.,v*1.5))
        m.part("帆骨")
        for u in ([0.,.5,1.] if low else [0.,.25,.5,.75,1.]):
            m.pipe("bamboo",[add(canopy(u,i/6),(0.,-.027,0.)) for i in range(7)],.023,5)
            if not low:m.pipe("goldthread",[add(canopy(u,i/8),(0.,.012,0.)) for i in range(9)],.009,4,False)
        m.part("垂沿")
        def scallop(u,v):
            return add(canopy(u,1.),(0.,-(.117+.074*(1.-cos(u*20*pi)))*v,.028*v))
        m.surface(mat,20 if low else 60,2,scallop,-1,True,lambda u,v:(u*4.,v*.28))
        for fn in ([lambda t:scallop(t,1.)] if low else [lambda t:scallop(t,.93),lambda t:canopy(t,.97)]):
            n=20 if low else 60
            m.pipe("goldthread",[add(fn(i/n),(0.,0.,.012)) for i in range(n+1)],.009,4,False)
        for s in (0.,1.):
            m.pipe("walnut",[canopy(s,0.),canopy(s,1.)],.045,7)
        gutter=.5 if kind in ("gutter","saddle") else 1.
        lip=scallop(gutter,1.)
        m.hook("檐口",lip)
        m.hook("提绳",add(canopy(.98,1.),(0.,-.65,.014)))
        m.part("铜嘴")
        m.pipe("copper",[add(lip,(0.,.136,-.024)),lip,add(lip,(0.,-.057,.092))],[.044,.059,.029],7 if low else 12,False)
        m.hook("吐水",add(lip,(0.,-.057,.092)))
    return m
