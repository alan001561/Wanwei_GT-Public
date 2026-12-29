"""二十款可以分别熄启的绢灯。悬挂点为原点，负 Y 指向穗尾。"""
from loom40 import *

# 名称、光色、暖度标注（开尔文）、能量、骨材、分瓣、从下到上的半径序列
LIGHTS=[
("沾雨绣球","#ffbd68",2470,1.00,"copper",12,[.115,.214,.310,.357,.372,.356,.303,.217,.115]),
("窗格六角","#ffd78c",2850,.84,"walnut",6,[.214,.332,.332,.332,.332,.205]),
("并蒂葫芦","#ff9c55",2100,.91,"brass",10,[.102,.218,.264,.218,.116,.141,.192,.178,.084]),
("鳞光鲤","#ff8763",1920,.93,"copper",8,[]),
("覆水莲","#ffc29d",2610,.94,"brass",9,[]),
("开屏双扇","#ffd6a0",3030,.80,"bamboo",7,[]),
("月渡小舟","#ffd587",2750,.86,"walnut",9,[]),
("三盏蒸笼","#f7bd66",2420,.85,"bamboo",7,[]),
("冰裂菱镜","#a5e3df",5100,.73,"copper",4,[.039,.293,.397,.216,.047]),
("双檐宫灯","#ffb465",2280,1.03,"vermilion",8,[.163,.272,.282,.290,.316,.284,.148]),
("星杓七子","#f3db98",3220,.72,"brass",7,[]),
("绕丝春茧","#ffe3ac",3430,.91,"bamboo",11,[.09,.166,.206,.229,.236,.224,.202,.162,.082]),
("金梭","#ffce73",2610,.82,"walnut",8,[.029,.114,.203,.267,.198,.116,.027]),
("伞菌夜明","#95d7c0",4790,.69,"bamboo",12,[.075,.117,.119,.107,.120,.349,.391,.305,.167,.061]),
("青瓷镂火","#ffa463",2140,.77,"jade",8,[.153,.233,.260,.267,.227,.139,.137]),
("抱月环","#ffdc92",3090,.90,"brass",10,[]),
("听风钟","#ffc473",2590,.90,"copper",9,[.36,.303,.283,.259,.254,.226,.163,.051]),
("走马八面","#ff9254",2030,1.08,"vermilion",8,[.28,.34,.336,.335,.336,.34,.284]),
("竹节长明","#f0cf77",2940,.89,"bamboo",6,[]),
("照羽花冠","#ffb181",2390,.93,"brass",7,[])]

def lamp(index,low):
    title,colour,kelvin,energy,frame,facets,radii=LIGHTS[index-1]
    m=Model("lamp%02d"%index,title,"lights",low)
    m.hook("吊钩",ZERO)
    m.hook("焰心",(0.,-.625,0.))
    m.hook("触绳",(.08,-1.22,0.))
    m.data=dict(colour=colour,kelvin=kelvin,energy=energy,frame=frame,segments=facets,profile=radii)
    m.part("提梁")
    m.ring("brass",(0.,-.048,0.),.045,.0075,8 if low else 16,axis=Z)
    m.pipe("brass",[(0.,-.082,0.),(0.,-.278,0.)],.013,5 if low else 8)
    m.lathe(frame,[(0.,.094),(.017,.066),(.04,.047),(.082,.021)],(0.,-.206,0.),caps=True)
    m.part("焰罩")
    top=-.201
    bottom=-1.005 if index not in (12,13) else -1.125
    mid=(bottom+top)*.5
    if radii:
        profile=[(bottom+(top-bottom)*j/(len(radii)-1),r) for j,r in enumerate(radii)]
        faceted=index in (2,9,10,18)
        fluted=index in (1,3,12,13,14,17)
        def flutes(p,t,v):
            r=1.-.059*cos(facets*t+(.48*v if index==12 else 0.)) if fluted else 1.
            return p[0]*r,p[1],p[2]*r
        n=facets if faceted else facets*(1 if low else 4)
        m.lathe("wick",profile,segments=n,warp=flutes,smooth=not faceted,repeat=2. if index in (9,12,17) else 1.)
        m.part("箍口")
        for h,r in (profile[0],profile[-1]):
            m.lathe(frame,[(h-.017,r*.94),(h-.008,r+.017),(h+.012,r+.017),(h+.022,r*.94)],segments=facets if faceted else (10 if low else 24),smooth=not faceted,caps=True)
        m.part("灯骨")
        for j in range(0,facets,2 if low and facets%2==0 and not faceted else 1):
            a=TAU*j/facets
            rib=[polar(r*(.947 if fluted else 1.)+.004,a-(.48*k/((len(profile)-1)*facets) if index==12 else 0.),y) for k,(y,r) in enumerate(profile)]
            m.pipe(frame,rib,.013 if faceted else .007,4 if low else 6,False)
        if index in (2,18):
            for h,r in (profile[1],profile[-2]):
                m.ring("brass",(0.,h,0.),r+.003,.013,facets)
            if not low:
                for j in range(facets):
                    a,b=TAU*j/facets,TAU*(j+1)/facets
                    p,q=polar(radii[2]+.01,a,mid),polar(radii[2]+.01,b,mid)
                    l,r=mix(p,q,.09),mix(p,q,.91)
                    up,dn=add(mix(p,q,.5),(0.,.133,0.)),add(mix(p,q,.5),(0.,-.133,0.))
                    m.pipe("brass",[l,up,r,dn,l],.0065,4,False,True)
                    if index==18: m.pipe("vermilion",[mix(p,q,.2),up,mix(p,q,.8)],.01,5,False)
        if index==10:
            m.part("重檐")
            for y,rr in [(-.263,.398),(-.921,.375)]:
                m.lathe("roof",[(y-.014,rr),(y,rr+.039),(y+.052,rr*.52),(y+.092,.084)],segments=8,smooth=False)
                m.ring("brass",(0.,y,0.),rr+.04,.012,8)
                if not low:
                    for j in range(8):
                        a=j*TAU/8
                        m.pipe("brass",[polar(.087,a,y+.09),polar(rr*.61,a,y+.046),polar(rr+.043,a,y+.01),polar(rr+.063,a,y+.037)],.009,5,False)
        if index==15:
            m.part("瓷骨")
            for k in range(0,len(profile),2):
                h,r=profile[k]
                m.ring("jade",(0.,h,0.),r+.008,.034,10 if low else 24)
            for j in range(8):
                a=TAU*j/8
                m.pipe("jade",[polar(r+.008,a+.27*sin(i*pi*.5),y) for i,(y,r) in enumerate(profile)],.020,4 if low else 7,False)
        if index==17:
            m.part("钟舌")
            m.pipe("copper",[(0.,-1.,0.),(0.,-1.174,0.)],.013)
            m.bead("brass",(0.,-1.169,0.),.044)
        if index in (3,12,14) and not low:
            for y,r in profile[2:-2:2]:
                m.ring("brass",(0.,y,0.),r+.003,.005,28)
    elif index==4:
        m.bead("wick",(0.,-.605,0.),(.427,.244,.185),10 if low else 24,6 if low else 14)
        m.pipe("copper",[(-.236,-.419,0.),(0.,-.197,0.),(.211,-.391,0.)],.009)
        m.part("尾鳍与鳞目")
        for sign in (-1,1):
            def fin(u,v):
                return (.316+.297*u,-.6+sign*(.086*(1-u)+u*(.028+.217*v)),.06*sin(pi*u)*cos(3*pi*v))
            m.surface("carmine",3 if low else 8,3 if low else 7,fin)
            m.pipe("brass",[fin(0.,1.),fin(.53,1.),fin(1.,1.)],.008)
            m.bead("ink",(-.284,-.566,sign*.137),.035)
            if not low:
                for k in range(4):
                    pts=[]
                    for q in range(11):
                        t=(q/10-.5)*1.76
                        x=-.137+.114*k+.065*cos(t*2.3)
                        pts.append((x,-.603+.23*sin(t),sign*(.187*sqrt(max(0.,1-(x/.43)**2))*cos(t)+.005)))
                    m.pipe("vermilion",pts,.007,4,False)
        bottom=-.85
    elif index in (5,20):
        m.bead("wick",(0.,-.603,0.),(.18,.31,.18))
        m.pipe("brass",[(0.,-.195,0.),(0.,-.996,0.)],.015)
        m.part("覆瓣" if index==5 else "翎片")
        for j in range(facets):
            a=TAU*j/facets
            s=1. if j%2==0 else .9
            def petal(u,v):
                spread=(.010+.388*(sin(pi*v)**.79))*(2*u-1)
                if index==5:
                    r=.05+.36*sin(2.36*v)*s+.036*sin(pi*u)
                    y=-1.+v*.628+.078*sin(pi*v)
                else:
                    r=.048+(.36+.094*sin(3*a))*v+.067*sin(pi*v)+.03*sin(pi*u)
                    y=-1.02+.816*v-.059*sin(2*pi*v)
                return polar(r,a+spread+.26*v,y)
            m.surface("wick" if index==5 or j%2==0 else "carmine",3 if low else 7,4 if low else 11,petal,-1)
            m.pipe("brass",[petal(.5,v/(4 if low else 10)) for v in range(5 if low else 11)],.007,4,False)
            if not low:
                for i in (0.,1.):m.pipe("brass",[petal(i,v/9) for v in range(10)],.004,4,False)
    elif index==6:
        for s in (-1.,1.):
            def fan(u,v):
                a=(u-.5)*1.95
                r=.067+.462*v
                return (sin(a)*r,-.603+s*cos(a)*r,s*.029+sin(u*pi*14)*.023)
            m.surface("wick",14,1 if low else 4,fan,1,False)
            for j in range(0,15,4 if low else 2):
                m.pipe("bamboo",[fan(j/14,0.),fan(j/14,1.)],.009,4)
            m.pipe("vermilion",[fan(u/14,1.) for u in range(15)],.014,5,False)
        m.bead("brass",(0.,-.605,0.),.097)
        bottom=-1.134
    elif index==7:
        m.part("舟底")
        def hull(u,v):
            t=(u-.5)*2.
            return (t*.579,-.936+.22*t*t+.102*v,(v-.5)*.341*max(.03,1-t*t))
        for sign in (-1.,1.):
            def side(u,v):
                x,y,z=hull(u,v)
                return x,y,sign*(.037+.138*v)*max(.03,1.-(2*u-1.)**2)
            m.surface("walnut",6 if low else 18,2,side)
            m.pipe("brass",[side(i/12,1.) for i in range(13)],.014)
        m.part("月帆")
        def sail(u,v):return (.019+u*(.404-.342*v),-.805+.603*v+.057*u*(1.-v),.082*sin(pi*u)*sin(pi*v))
        m.surface("wick",3 if low else 9,3 if low else 7,sail,1)
        m.pipe("bamboo",[(0.,-.177,0.),(0.,-.87,0.)],.017)
        m.pipe("brass",[sail(0.,0.),sail(1.,0.),sail(1.,1.)],.008)
        m.bead("wick",(-.198,-.56,0.),.177)
        m.pipe("brass",[(-.19,-.812,0.),(-.19,-.415,0.),(0.,-.165,0.)],.009)
        bottom=-.92
    elif index==8:
        for i in range(3):
            y=-.975+i*.264
            r=.312-.036*i
            m.lathe("wick",[(y,.167),(y+.061,r*.94),(y+.173,r),(y+.212,r*.97)],caps=True)
            m.ring("bamboo",(0.,y+.194,0.),r,.023)
            m.ring("brass",(0.,y+.025,0.),.206,.012)
            if not low:
                for k in range(10):
                    m.pipe("bamboo",[polar(.21,TAU*k/10,y+.017),polar(r,TAU*k/10+.16,y+.187)],.008,4,False)
        m.pipe("copper",[(0.,-.18,0.),(0.,-1.,0.)],.015)
    elif index==11:
        m.part("七星斗柄")
        points=[(-.435,-.776,.06),(-.263,-.69,-.06),(-.096,-.583,.04),(.099,-.59,0.),(.327,-.719,-.016),(.402,-.434,.03),(.168,-.382,-.024)]
        m.pipe("brass",points+[points[3]],.014)
        for j,p in enumerate(points):
            r=.078+.016*(j%3)
            m.bead("wick",p,r)
            if not low:m.ring("brass",p,r+.004,.006)
        m.pipe("copper",[points[1],(0.,-.167,0.),points[-1]],.009)
        m.pipe("copper",[points[2],(0.,-.908,0.),points[3]],.007)
        bottom=-.908
    elif index==16:
        m.ring("wick",(0.,-.617,0.),.346,.083,14 if low else 36,Z,6 if low else 14)
        for r in (.258,.431):
            m.ring("brass",(0.,-.617,0.),r,.013,14 if low else 36,Z)
        m.bead("wick",(.083,-.576,0.),.094)
        m.pipe("copper",[(.016,-.339,0.),(.083,-.509,0.)],.009)
        bottom=-1.046
    elif index==19:
        for j in range(3):
            y=-1.118+.303*j
            x=.052*sin(j*pi*.5)
            m.lathe("wick",[(y,.122),(y+.044,.142),(y+.254,.139),(y+.292,.127)],(x,0.,0.),caps=True)
            for yy in (y+.008,y+.273):
                m.ring("bamboo",(x,yy,0.),.142,.017)
            for k in range(0,6,3 if low else 1):
                m.pipe("bamboo",[add((x,0.,0.),polar(.141,k*pi/3,y+.015)),add((x,0.,0.),polar(.14,k*pi/3,y+.284))],.007,4,False)
        bottom=-1.125
    m.part("坠穗")
    if index!=17:
        m.pipe("vermilion",[(0.,bottom+.025,0.),(0.,bottom-.151,0.)],.011,5)
        m.bead("brass",(0.,bottom-.095,0.),.034)
        m.lathe("vermilion",[(bottom-.279,.039),(bottom-.168,.022),(bottom-.138,.028),(bottom-.114,.011)],segments=6 if low else 14,caps=True)
        if not low:
            for k in range(8):
                a=TAU*k/8
                m.pipe("goldthread",[polar(.023,a,bottom-.16),polar(.039,a+.26,bottom-.267-.032*cos(a))],.003,4,False)
    return m
