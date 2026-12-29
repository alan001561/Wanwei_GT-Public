"""花阴百果园的八套整形参数。枝、梢、果梗和根领以连续折线接合。
各档共用骨干，短枝与叶簇在较低档收束。果和花独立，收果不删除枝。
"""
from orchard_geometry import *

# 果名、成年树高、冠幅半径、侧枝仰角趋势、叶长、半宽、叶色、果色、花色、果半径和长宽比
KINDS=[
 ("绯桃",5.7,3.05,.21,.23,.038,(.87,.99,.78),(1.,.38,.24),(1.,.74,.78),.105,.99),
 ("秋梨",7.1,2.69,.6,.161,.063,(.74,.94,.84),(.96,.81,.29),(.96,.99,.96),.098,1.25),
 ("朱柿",6.9,3.16,.43,.21,.079,(1.,.91,.61),(1.,.4,.07),(1.,.95,.7),.11,.86),
 ("青梅",4.65,2.84,.31,.15,.055,(.72,.95,.82),(.67,.84,.21),(1.,.76,.78),.061,.97),
 ("紫李",5.44,2.61,.34,.172,.056,(.87,.8,.76),(.46,.17,.45),(1.,.94,.97),.076,1.02),
 ("金杏",5.15,3.12,.13,.178,.073,(.97,.94,.58),(1.,.62,.14),(1.,.87,.71),.074,.97),
 ("灯榴",4.23,2.47,.48,.144,.033,(.83,.85,.63),(.84,.16,.1),(1.,.28,.16),.119,1.06),
 ("香橘",4.79,2.52,.08,.193,.06,(.59,.84,.75),(1.,.52,.049),(1.,.98,.87),.093,.93)]
AGES=("幼株","老树","偏冠")

def flower(g,p,ix,scale=1.,low=False):
    c=KINDS[ix][8]
    for k in range(5):
        theta=k*2.399963 if ix==6 else k*tau/5+.18
        g.leaf(p,polar(theta,.064*scale,(.021+.011*sin(theta*3))*scale),.033*scale,c,
               -.009*scale,2 if low else 5,"petal",.21*sin(theta*2))
    g.bulb("skin",offset(p,y=.013*scale),(.017*scale,.013*scale,.017*scale),(1.,.69,.24),5 if low else 8,3)
    if not low:
        for j in range(7):
            q=add(p,polar(j*tau/7,.015*scale,.031*scale))
            g.tube("skin",[p,q],.0011*scale,(1.,.9,.41),3,caps=False)
            g.bulb("skin",q,.0034*scale,(1.,.6,.1),4,2)

def fruit(g,p,ix,scale=1.,low=False):
    spec=KINDS[ix]
    r=spec[9]*scale;h=r*spec[10];stem=(.053 if ix!=1 else .083)*scale
    c=spec[7]
    top=offset(p,x=.011*scale,y=-stem,z=.007*scale)
    g.tube("bark",[p,offset(p,x=.003*scale,y=-stem*.45),offset(top,y=-.022*scale)],[.007*scale,.005*scale,.007*scale],(.9,1.,.53),4 if low else 8,caps=False)
    profiles=[
        [(0,-1),(.16,-.9),(.54,-.69),(.89,-.34),(1.,.16),(.89,.7),(.53,1),(.25,.95),(.004,.79)],
        [(.004,-.9),(.45,-.95),(.79,-.78),(1.,-.41),(.96,-.06),(.66,.49),(.46,.88),(.18,1),(.003,.95)],
        [(.003,-.9),(.48,-.94),(.89,-.69),(1.,-.08),(.95,.5),(.65,.83),(.004,.92)],
        [(.002,-.95),(.49,-.82),(.84,-.52),(1.,0),(.84,.63),(.49,.92),(.004,.91)]]
    profile=profiles[min(3,ix)]
    if low:profile=profile[::2]+([profile[-1]] if len(profile)%2==0 else [])
    center=offset(top,y=-h*profile[-1][1])
    cols=[mix(c,(1.,.82,.41) if ix in (0,2,5) else (.92,.92,.71),.015+.18*(1-yy)**2/4) for _,yy in profile]
    g.lathe("skin",center,[(w*r,y*h) for w,y in profile],cols,8 if low else 24,
             .042 if ix in (0,2,6) else .011,2 if ix==0 else 5)
    if not low:
        if ix==0:
            path=[offset(center,x=-.002,y=y*h,z=w*r*.994) for w,y in profile[1:-1]]
            g.tube("skin",path,.0023*scale,(.83,.23,.17),5,caps=False)
        if ix==6:
            g.lathe("skin",offset(center,y=-h),[(r*.26,-h*.23),(r*.18,0),(r*.31,h*.12)],tint(c,.71),12,.18,6)
        for j in range(4 if ix==2 else 5):
            l=r*(.91 if ix==2 else .26)
            g.leaf(top,polar(tau*j/5,l,-r*.16),l*.37,(.65,.76,.43),.005,4,"leaf",.17)
        if ix in (0,1,4,7):
            g.leaf(p,(.115*scale,-.061*scale,.039*scale),.031*scale,KINDS[ix][6],.008*scale,8,"leaf",.41,.11)

def tree(ix,age,low=0):
    name,height,spread,rise,length,width,green,*_=KINDS[ix]
    seed=3884+ix*37+age*61
    g=Model(name+" · "+AGES[age],seed,low)
    rng=random.Random(seed);ht=height*(.62,1.15,.95)[age]
    radius=spread*(.51,1.09,1.)[age]
    thick=(.099,.408,.265)[age]*(.93+ix*.015)
    angle=rng.uniform(-2,2)
    lean=(.09,.23,1.12)[age]
    joints=[]
    for j,y in enumerate([-.047,.038,.116,.219,.319,.46,.579,.723,.892,.99]):
        p=((sin(j*.94+ix)*.135+lean*y)*min(1,j*.49),y*ht,.15*sin(1.3*j+angle)*min(1,j*.61))
        joints.append(p)
    g.tube("bark",joints,[thick*f for f in [1.52,1.12,.94,.89,.81,.69,.48,.34,.15,.042]],n=[13,8,5][low],wrinkle=.21,uvscale=.75)
    for j in range(7 if low<2 else 3):
        t=j*tau/7+angle; r=thick*(2.53+.7*sin(j*4))
        g.tube("bark",[joints[1],polar(t,r*.48,.16),polar(t+.15,r,.047),polar(t+.11,r*1.27,-.046)],
               [thick*.54,thick*.32,thick*.18,.013],n=5 if low else 8,wrinkle=.19,caps=False)
        if low==0:
            g.bulb("moss",polar(t+.31,r*.71,.078),(.18+thick*.28,.083,.14+thick*.27),(.81,.95,.8),7,4,.23)
    # 节点和挂点的坐标不依赖叶片简化档位。
    target=4.18 if age==1 else (1.76 if age==2 else 1.46)
    graft=(-1.48 if age>0 else -.85,target,-1.45 if age>0 else -.69)
    way=[joints[4 if age==1 else 3],(-.43,target+.52,-.52),(-1.01,target+.44,-1.07),
         offset(graft,x=.087,y=.19,z=.039),graft]
    g.tube("bark",way,[thick*.47,.081,.049,.017,.008],n=6 if low else 10,wrinkle=.083)
    g.hook("采摘接枝",graft);g.hook("根领",ZERO)
    if not low:
        for i in (1,2,3):
            for j in range(6):
                g.leaf(way[i],polar(j*2.4,.198,.051*sin(i+j)),width,green,.033,7,"leaf",.66*cos(j),.071)
        for f in (.22,.31,.4):
            g.tube("linen",[mix(way[0],way[1],f),mix(way[0],way[1],f+.048)],thick*.47*(1-f)+.081*f+.006,(.7,.36,.14),9,caps=False)
    ends=[]
    # 主枝分阶；老枝重力下垂，偏冠树向溪谷采光。
    for j in range(9 if age else 6):
        base=joints[min(3+j//2,7)]
        t=j*2.399963+angle
        reach=radius*(1.-.036*j)*rng.uniform(.81,1.18)
        if age==2:reach*=1+.31*cos(t)
        end=add(polar(t,reach),(.47*lean,ht*(.51+.042*j+.087*rng.random()),0))
        middle=add(mix(base,end,.48),polar(t+1.34,.293,.27+rise*.46))
        elbow=add(mix(middle,end,.62),polar(t-.8,.17,.23+rise*.51))
        path=[base,middle,elbow,end]
        g.tube("bark",path,[thick*.52,thick*.285,thick*.11,.017],n=[8,5,4][low],wrinkle=.097,caps=False)
        for k in range(5):
            start=mix(path[1+k//3],path[2+k//3],(.18,.55,.83,.41,.86)[k])
            yaw=t+(1 if k%2 else -1)*rng.uniform(.39,1.49)
            length2=radius*rng.uniform(.29,.56)
            tip=add(start,polar(yaw,length2,rng.uniform(.02,.16)*ht+rise*.27))
            ridge=add(mix(start,tip,.51),polar(yaw+.3,.062,.28))
            if low==2 and k in (0,3):continue
            g.tube("bark",[start,ridge,tip],[thick*.119,.022,.006],n=5 if not low else 3,caps=False)
            ends.append((tip,yaw))
            leaves=random.Random(seed*331+17*j+k)
            # 叶从真实短枝发出，近景中脊隆起，背面单独受光。
            for s in range((4,3,2)[low]):
                f=(.22,.51,.78,.98)[s] if low<2 else (.58,1.)[s]
                p=mix(ridge,tip,f) if f<.99 else tip
                az=yaw+s*2.4
                twig=add(p,polar(az,.23 if low==0 else .33,.09+.1*leaves.random()))
                if low<2:g.tube("bark",[p,twig],[.008,.003],n=3,caps=False)
                count=(12,6,5)[low]
                for b in range(count):
                    base2=mix(p,twig,(b+1)/count) if low!=2 else p
                    phi=az+2.399963*b
                    size=leaves.uniform(.83,1.28)*(1.26,1.95,3.22)[low]
                    direct=polar(phi,length*size,leaves.uniform(-.15,.12)*size)
                    col=tint(green,leaves.uniform(.81,1.18))
                    g.leaf(base2,direct,width*size*(1.21,1.35,1.6)[low],col,
                        size*leaves.uniform(.012,.043),(5,3,2)[low],"leaf",leaves.uniform(-1.06,1.06),.09)
    # 在老干和非对称树梢上补向光发出的新稍，避免顶端空尖。
    for k in range((38,18,9)[low]):
        t=k*2.4
        p=mix(joints[8],joints[9],(k%7+1)/7)
        a=(1.52,2.17,3.03)[low]
        g.leaf(p,polar(t,length*a,.11*sin(k)),width*a,green,.045,(4,3,2)[low],"leaf",.69*cos(k))
    fg=Model(name+" · 挂果",seed,low);bg=Model(name+" · 花候",seed,low)
    for index,(p,theta) in enumerate(ends):
        if index%(2 if low<2 else 4)==0:
            fruit(fg,p,ix,(.89,.93,1.04)[low],low>0)
            fg.hook("梗%02d"%index,p);g.hook("结果枝%02d"%index,p)
        if index%(1 if low<2 else 2)==0:
            flower(bg,p,ix,(1.34,1.83,2.95)[low],True)
            if low==0:
                flower(bg,add(p,polar(theta+.8,.049,.02)),ix,.97,True)
    return g,fg,bg

def botany(index):
    for ix,spec in enumerate(KINDS):
        for low in (0,1):
            fg=Model(spec[0]+" · 手采",ix,low)
            fruit(fg,ZERO,ix,1.28,low>0)
            fg.hook("柄端",ZERO);fg.hook("掌心",(0,-.16,0))
            key="fruit%d_%d"%(ix,low)
            index[key]=fg.dump(key)
            bg=Model(spec[0]+" · 花器",ix,low);flower(bg,ZERO,ix,1.21,low>0)
            key="flower%d_%d"%(ix,low)
            index[key]=bg.dump(key)
        for age in range(3):
            for low in range(3):
                for label,g in zip(("tree","crop","bloom"),tree(ix,age,low)):
                    key="%s%d%d_%d"%(label,ix,age,low)
                    index[key]=g.dump(key)
        print(spec[0],"三种树形、三个档位、花果套组已生成",flush=True)

if __name__=="__main__":
    index={};botany(index)
    (OUT/"38_botany.json").write_text(json.dumps(index,ensure_ascii=False,indent=1),encoding="utf8")
