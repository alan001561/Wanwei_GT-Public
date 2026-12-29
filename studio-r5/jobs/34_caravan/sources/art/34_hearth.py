"""灶头可拾取器物。局部 +Z 朝向来客。"""
def knot(o,c,s=1.,tone=RED):
    c=vec(c)
    for k in (-1,1):
        o.sweep(cubic(c,c+V((k*.18,-.025,.055))*s,c+V((k*.105,.16,-.03))*s,c+V((0,.018,0))*s,8),.012*s,tone,17,5)
        o.sweep([c,c+V((k*.028,-.05,0))*s,c+V((k*.05,-.14,k*.02))*s],[.018*s,.012*s,.004*s],tone,17,5)
    o.oval(c,(.028*s,.026*s,.021*s),GOLD,2,8,4)

def fruit(o,c,r,angle=0,leaf=False,detail=False):
    x,y,z=c
    # 两头凹进去的枣核轮廓，两种熟度的果皮。
    tint=o.r.choice(('a72530','da4b32','9c2831','cb3e2f','c33523'))
    if detail:
        o.turn(c,[(-1.05*r,.22*r),(-.92*r,.69*r),(-.38*r,r),(.48*r,.94*r),(.96*r,.66*r),(1.14*r,.3*r),(.99*r,.14*r)],tint,13,10)
        o.bar((x,y+r,z),(x+r*.32,y+r*1.5,z),r*.085,TEA,1,5)
        o.oval((x-r*.57,y+r*.39,z+r*.74),(r*.095,r*.19,r*.04),'ffb478',13,6,4)
    else:
        o.oval(c,(r*.96,r*1.17,r*.91),tint,13,7,4,angle)
    if leaf:
        o.sweep([V(c)+r*off for off in (Y,Y*1.5+X*.8,Y*1.58+X*1.75)],
                [(r*.03,r*.035),(r*.45,r*.08),(r*.025,r*.015)],'6d974d',10,6,Z)

def bowl(o,c,s=1.,full=True,detail=True):
    x,y,z=c
    o.turn(c,[(a*s,b*s) for a,b in [(0,.08),(.025,.084),(.035,.1),(.075,.148),(.139,.174),(.155,.18),(.159,.16),(.112,.144),(.06,.075)]],
           [PETROL,BLUE,INDIGO,PETROL,CREAM,WHITE,CREAM,SAND],4,18 if detail else 12)
    if detail:
        o.band((x,y+.134*s,z),.173*s,.006*s,GOLD,2,16)
    if full:
        o.oval((x,y+.14*s,z),(.158*s,.055*s,.158*s),WHITE,14,14,5)
        for k in range(3 if detail else 2):
            fruit(o,(x+.066*s*cos(2.1*k),y+.19*s,z+.063*s*sin(k*2.1)),.033*s,k*.6,k==0,detail and k==0)
        if detail:
            for k in range(15):
                a=k*2.4
                r=s*sqrt(o.r.random())*.137
                o.oval((x+r*cos(a),y+.14*s+.055*s*sqrt(1-(r/.16/s)**2),z+r*sin(a)),(.015*s,.008*s,.008*s),SAND if k%5==0 else WHITE,14,5,3,a)

def basket(o,c,rad=.31,h=.18,full=True):
    x,y,z=c
    o.turn(c,[(0,.8*rad),(h*.52,rad*.95),(h,rad),(h,rad-.024),(h*.6,rad*.9),(h*.28,rad*.8)],CANE,18,16)
    for q in (.19,.74,1):
        o.band((x,y+q*h,z),rad*(.82+.18*q),.013,PINE,18,18)
    for j in range(12):
        ax=V((cos(j*pi/6),0,sin(j*pi/6)))
        o.sweep([V(c)+rad*.814*ax,V(c)+Y*h*.54+rad*.956*ax,V(c)+h*Y+rad*ax],.009,WOOD,18,4)
    if full:
        o.oval((x,y+h*.8,z),(.91*rad,.36*rad,.91*rad),PLUM,13,10,4)
        for j in range(19):
            a=j*2.4
            f=sqrt(j/20)
            fruit(o,(x+rad*.83*f*cos(a),y+h*.88+rad*.32*sqrt(1-f*f),z+rad*.83*f*sin(a)),rad*.185,j*.8,j in (0,7,17),j in (0,3))

def stool(o,w,d,h):
    for k in (-1,1):
        for j in (-1,1):
            x=k*(w/2-.16)
            z=j*(d/2-.12)
            start=len(o.verts)
            o.beam((x*1.045,0,z*1.06),(x,h-.08,z),.108,.114,WALNUT)
            for k0 in range(start,start+8):
                px,py,_=o.verts[k0]
                o.verts[k0]=(px,py,0.)
            o.turn((x*1.04,.045,z*1.05),[(0,.082),(.035,.082),(.046,.068)],GOLD,2,8,False)
        o.beam((-w*.48,h-.15,k*(d/2-.12)),(w*.48,h-.15,k*(d/2-.12)),.13,.07,WOOD)
        o.beam((k*(w/2-.16),.22,-d*.47),(k*(w/2-.16),.22,d*.47),.08,.08,HEART)
    o.beam((-w*.46,.235,0),(w*.46,.235,0),.075,.08,WALNUT)
    for i,tint in enumerate((WOOD,HEART,WOOD)):
        o.plank((0,h-.047,(i-1)*d/3),(w,.094,d/3-.005),tint)
    for x in (-w*.42,w*.42):
        for z in (-d*.38,d*.38):
            o.oval((x,h,z),(.026,.004,.026),TEA,2,7,3)

def stove():
    o=Craft('steamer','两节竹甑搁在带风门的陶灶上，缺口朝右边饭碗。')
    o.turn((0,0,0),[(0,.48),(.06,.56),(.14,.56),(.21,.49),(.51,.52),(.65,.59),(.70,.58),(.74,.44),(.64,.39)],
           [JET,WALNUT,TEA,'803b30','ae5034',JET,TEA,'cb6533'],12,20)
    for h,r in ((.18,.5),(.58,.566),(.714,.557)):
        o.band((0,h,0),r,.016,GOLD,2)
    for k in (-1,1):
        o.sweep(cubic((k*.47,.37,-.16),(k*.78,.4,-.28),(k*.78,.38,.28),(k*.47,.37,.16)),.043,WALNUT,12)
    o.oval((0,.36,.503),(.28,.159,.029),TEA,12)
    o.oval((0,.354,.524),(.224,.114,.016),PEACH,20)
    for x in (-.14,-.048,.048,.14):
        o.beam((x,.23,.534),(x,.48,.536),.021,.027,TEA,2)
    for y in (.698,.917):
        o.turn((0,y,0),[(0,.45),(.055,.47),(.215,.47),(.235,.46),(.235,.428),(.145,.417)],CANE,18,24)
        for dy in (.018,.192,.227):
            o.band((0,y+dy,0),.47,.013,PINE,18,24)
        for j in range(8):
            a=j*pi*.25
            o.beam((.47*cos(a),y+.032,.47*sin(a)),(.47*cos(a),y+.18,.47*sin(a)),.04,.02,WOOD,18)
    o.oval((0,1.116,0),(.419,.107,.419),CREAM,14,20,5)
    for i in range(13):
        a=2.4*i
        r=.34*sqrt(i/13)
        fruit(o,(cos(a)*r,1.246-.078*(r/.34)**2,sin(a)*r),.056,i*.7,i%4==1,i%3==0)
    o.transform((0,1.174,-.415),pitch=1.08)
    o.turn((0,0,-.41),[(0,.455),(.032,.473),(.074,.461),(.13,.16),(.13,.085)],HEART,18,24)
    for r in (.152,.25,.34,.46):
        o.band((0,.148-r*.223,-.41),r,.012,PINE,18,22)
    o.sweep(cubic((-.119,.106,-.41),(-.13,.25,-.41),(.13,.25,-.41),(.119,.106,-.41)),.019,WOOD,18)
    o.close()

def silk(o,x,y,z,w,d,drop,tone):
    o.sheet([[V((x+w*(i/10-.5),y+v+sin(i*1.93)*.011*(1+2*-v),z+u+sin(i*1.34)*.017)) for i in range(11)]
             for u,v in ((0,0),(-.02,.022),(-d*.48,.02),(-d+.015,.025),(-d,.012),(-d-.01,-.027),(-d-.017,-drop*.67),(-d,-drop))],tone,3)

def preserves():
    o=Craft('preserves','打包案有整枣、剖开的枣片、裹叶成品和抽出的麻线。')
    stool(o,2.72,1.17,.91)
    o.transform((0,0,0),pi)
    silk(o,-.06,.917,.48,.98,1.079,.5,PETROL)
    o.transform()
    for x in (-.394,.273):
        o.beam((x,.48,.614),(x,.908,.613),.022,.021,SAND,17)
    for i in range(3):
        z=.609
        x=(i-1)*.16
        o.sweep([(x,.586,z),(x+.065,.675,z),(x,.764,z),(x-.065,.675,z),(x,.586,z)],.01,GOLD,17,4)
    basket(o,(-.91,.917,0),.34,.21)
    o.plank((.01,.97,.09),(.91,.047,.683),PINE)
    for i in range(4):
        for j in range(3):
            x=-.31+.176*i
            z=-.12+.196*j
            o.oval((x,1.025,z),(.061,.033,.079),PLUM,13,9,4,(i-1.5)*.13)
            o.oval((x,1.05,z),(.043,.015,.058),PEACH,13,8,4)
            if i>1:
                o.oval((x,1.064,z),(.013,.007,.032),WALNUT,18,6,3)
    for i in range(3):
        x=.718+i*.168
        z=.05 if i!=1 else -.17
        o.turn((x,.92,z),[(0,.145,.165),(.036,.155,.173),(.19,.132,.16),(.259,.059,.112)],MOSS if i%2 else SAND,3,7,False)
        o.band((x,1.021,z),.163,.011,RED,17,9)
        knot(o,(x,1.179,z),.74)
    o.sweep(cubic((.71,1.184,.05),(.34,1.055,.4),(.924,.916,.7),(.696,.634,.664),13),.007,RED,17,4)
    o.close()

def tea_set():
    o=Craft('meal','四只碗有意错开，给最后的来客留出一双筷子。')
    stool(o,2.51,1.32,.75)
    for i in (-1,1):
        for j in (-1,1):
            bowl(o,(i*.715,.751,j*.415),1,True,i==1 and j==1)
            for d in (0,.034):
                o.sweep([(.714*i+j*.246+d,.764,j*.60),(.72*i+j*.256+d,.765,j*.214)],[.012,.006],WALNUT,1,6)
    basket(o,(0,.751,0),.284,.127)
    o.close()
    o=Craft('bowl','最后一碗新添的热枣饭。')
    bowl(o,(0,0,0),1.29)
    o.close()
    o=Craft('bench','磨出手泽的矮凳，横栓外露。')
    stool(o,1.73,.52,.392)
    o.close()

def lantern(near=True):
    o=Craft('lantern' if near else 'lantern_far','串枣八棱纱灯，双铜箍、压绸筋、回纹底座和三束穗。','吊线挂点','02_灯绳')
    n=16 if near else 8
    o.turn(OR,[(-.836,.126),(-.784,.196),(-.635,.263),(-.422,.269),(-.288,.214),(-.233,.135)],
           ['f35e27','ff9d3b','ffca66','ffad44','ff7328'],5,n)
    o.turn(OR,[(-.27,.15),(-.238,.191),(-.208,.161),(-.185,.063),(-.152,.057)],GOLD,2,n,False)
    o.turn(OR,[(-.922,.048),(-.872,.157),(-.841,.188),(-.803,.16)],GOLD,2,n,False)
    o.bar((0,-.189,0),OR,.017,WALNUT,18,6)
    if near:
        for a in (i*pi/4 for i in range(8)):
            u=V((sin(a),0,cos(a)))
            o.sweep([Y*h+u*r for h,r in ((-.251,.17),(-.30,.226),(-.42,.275),(-.63,.27),(-.779,.208),(-.819,.166))],.010,PLUM,17,4)
        for h,r in ((-.30,.226),(-.335,.246),(-.716,.234),(-.756,.219),(-.53,.274)):
            o.band((0,h,0),r,.007,RED,17,16,steps=4)
        for i in (-1,0,1):
            x=i*.060
            h=-1.234+abs(i)*.078
            o.bar((x,-.888,0),(x,-.958,0),.008,PLUM,17,5)
            o.turn((x,0,0),[(h,.033),(h+.097,.021),(-.985,.016),(-.972,.031),(-.954,.02)],[RED,RED,JM,PLUM],27,7)
        o.band((0,-.14,0),.046,.01,GOLD,2,10,'z')
    else:
        o.sweep([(0,-.889,0),(0,-1.16,0)],[.022,.049],RED,27,5)
    o.close()

def pillar():
    o=Craft('wick','回灯立柱弯向行人一侧，底部为两重压脚石。','柱脚','02_灯绳')
    o.turn(OR,[(0,.298),(.071,.315),(.111,.271),(.301,.211),(.335,.238),(.387,.191)],JET,0,8,False)
    o.turn(OR,[(.375,.113),(.488,.134),(.526,.111),(3.86,.09),(4.048,.127),(4.154,.078)],WALNUT,1,9,False)
    for h in (.45,.568,3.291,3.879,4.066):
        o.turn((0,h,0),[(0,.136),(.057,.135),(.078,.114)],GOLD,2,10,False)
    o.beam((-.277,3.797,0),(1.25,3.832,0),.118,.156,HEART)
    o.sweep(cubic((0,3.213,0),(.12,3.625,0),(.455,3.527,0),(.64,3.824,0)),.056,WOOD,1,7)
    o.sweep(cubic((-.524,3.628,0),(-.412,4.35,0),(.943,3.66,0),(1.359,4.01,0)),.054,PETROL,4,8)
    for d in (-.152,.11,1.062):
        o.band((d,3.801+.025*d,0),.092,.012,RED,18,10,'x')
    o.turn((0,4.076,0),[(0,.066),(.099,.09),(.232,.017)],JM,11,8)
    o.close()

stove()
preserves()
tea_set()
lantern()
lantern(False)
pillar()
