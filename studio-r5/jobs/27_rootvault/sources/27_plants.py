"""十二味母株。生长期、根脚、侧脉和花序都由同一份定义编辑。"""
from rv27_mesh import *

# 名称、叶形、成株高度、叶展、叶面、叶缘、花、喜阴、喜水、适土、线索、茶语
PLANTS=[
("灯盏姜","spoon",.89,.52,"3e8564","c2d977","ffad42",.42,.67,0,"匙叶两两相迎，金盏藏在叶窝。","我先把小盏捂热，等你来。"),
("雪齿苏","saw",1.08,.42,"396f6d","b0e0cd","eee8da",.74,.49,2,"霜白锯齿，叶背像薄薄一层雪。","借一点凉气，把茶香托起来。"),
("回潮蕨","fern",1.15,.59,"236557","8dcd75","d79c4b",.86,.83,1,"成对羽片，最嫩的一枝还握着拳。","绕了山路一圈，我也认得你。"),
("浮月钱","lotus",.72,.45,"367c75","a7d996","ffe2a6",.34,.9,1,"叶柄着在盘心，弧形叶缘托水珠。","月亮落在碗底，留给晚归的人。"),
("丹枫芹","maple",1.03,.54,"853f52","e1955a","ffd8ae",.28,.54,0,"一枚叶片分五指，根部朱红。","我把秋色装进你袖口了。"),
("绡带兰","strap",1.22,.49,"286977","71dccc","95dbff",.6,.63,2,"长叶下垂如绡，花梗上悬小铃。","细水慢慢响，别急着起身。"),
("紫心藤","heart",.96,.43,"623d68","d5909d","fac6de",.82,.57,0,"心形叶互生，叶柄旁探出卷须。","手心里这点暖，一人分一半。"),
("节露青","bamboo",1.48,.46,"416743","bdd171","dfbb69",.55,.75,1,"中空分节，斜披针叶带一点黄。","竹节空一寸，刚好吹声哨。"),
("赤珠景","bead",.69,.38,"466c50","e89d69","f35d35",.18,.28,2,"肉叶密排，顶端缀着漆红果。","叮，第一颗红珠滚到你碗边。"),
("三叠香","trio",.8,.44,"357554","b7dd80","fcdd57",.47,.55,0,"三片倒心小叶共用一根长柄。","三叶叠成小舟，送你渡香。"),
("白穗荻","plume",1.52,.45,"536e55","c5c785","f8edc7",.19,.71,1,"窄叶抱茎，穗子向风倒在一边。","顺着风，隔着山也闻得到。"),
("星砂葵","star",1.28,.47,"326052","86b976","ffcf74",.25,.43,2,"细绒阔叶翻卷，花心有一圈金砂。","星子熬得正好，快叫大家来。")]

def blade(g,p,angle,L,W,rise,bend,shape,c0,c1,rng,coarse=False,dry=False,weight=.65):
    forward,side=radial(angle),radial(angle+pi/2)
    seg=5 if coarse else (16 if shape in ('maple','saw','heart','lotus','trio','star') else 10)
    cols=[-1.,0.,1.] if coarse else [-1.,-.5,0.,.5,1.]
    bend2=rng.uniform(-.19,.19);twist=rng.uniform(-.24,.24)
    def shape_at(t,q):
        a=sin(pi*t)
        s=t
        if shape=='spoon': w=a**.7*(.3+1.05*t)
        elif shape=='saw': w=a**.86*(1+.15*cos(t*16*pi))
        elif shape=='lotus': w=a**.41*(1+.05*cos(t*10*pi))
        elif shape=='maple': w=a**.6*(.88+.32*cos((t-.43)*5*pi))
        elif shape=='strap': w=a**.47*(1.23-.72*t)
        elif shape=='heart':
            w=a**.57*(1.68-1.42*t)
            s=t-.3*abs(q)*sin(t*pi)**.42*(1-t)**2
        elif shape=='trio':
            w=a**.53*(.27+1.52*t)
            s=t*(1-.18*t**7*(1-abs(q)))
        elif shape=='bead':w=a**.68*(.85+.38*t)
        elif shape=='star':w=a**.65*(1+.105*sin(t*15*pi))
        else:w=a**.78*(1.06-.23*t)
        half=W*max(.016,w)
        mid=mad(mad(p,forward,L*s),side,bend2*L*a)
        height=rise*s+bend*a+half*((.09 if not dry else .45)*q*q+twist*q*t+.15*(1-abs(q)))
        if shape=='lotus': height+=.105*W*cos(6*pi*t)*q*q
        if shape=='strap':height+=.25*W*sin(t*tau)
        if dry:height+=.11*W*sin(20*t+q)
        return add(mad(mid,side,half*q),(0,height,0))
    rows=[]
    for i in range(seg+1):
        t=i/seg;row=[]
        for q in cols:
            pt=shape_at(t,q)
            u=diff(shape_at(t,1),shape_at(t,-1))
            v=diff(shape_at(min(1,t+.004),q),shape_at(max(0,t-.004),q))
            n=unit(cross(u,v))
            cc=between(c0,c1,.08+.45*t+.28*abs(q)+(.12 if abs(q)<.1 else 0))
            row.append(g.vert(pt,n,cc,((q+1)*.5,t),LEAF,weight*(.3+.7*t)))
        rows.append(row)
    g.grid(rows)
    if shape=='bead' and not coarse:
        g.pod(shape_at(.55,0),(W*.74,W*.48,W*.7),between(c0,c1,.45),LEAF,7,4,wind=.4)
    if not coarse:
        # 高光主脉独立于叶面。中脉和每对侧脉的弧线共用叶片方程
        r=min(.0032,max(.0007,W*.027))
        nerve=between(c1,'fff3c2',.28)
        points=[shape_at(i/seg,0) for i in range(seg+1)]
        g.tube(points,[r*(1-.8*i/seg) for i in range(seg+1)],nerve,FIBRE,4,False,wind=weight)
        if W>.061 and shape not in ('strap','plume','bamboo'):
            for start in (.22,.46,.66):
                for s in (-1,1):
                    pts=[shape_at(start+(.135 if shape!='lotus' else .19)*t,s*t) for t in (0,.5,.89)]
                    g.tube(pts,[r*.48,r*.34,r*.15],nerve,FIBRE,3,False,wind=.45)
    return shape_at(1,0)

def bloom(g,p,r,cc,kind,rng,coarse):
    if kind in ('plume','bamboo'):
        for j in range(6 if coarse else 12):
            d=radial(2.4*j)
            base=add(p,(j*.07*r,j*.23*r,0))
            tip=add(mad(base,d,r*(1-j*.04)),(r*.32,r*1.22,0))
            g.tube([base,mix(base,tip,.56),tip],[.045*r,.27*r,.012*r],cc,PETAL,4,False,wind=.78)
        return
    if kind=='bead':
        for j in range(5 if coarse else 11):
            a=j*2.41; q=polar(p,r*(.6+.14*sin(j)),j*.166*r,a)
            g.tube([p,q],.004,'c38a43',FIBRE,4,False)
            g.pod(q,(r*.4,r*.45,r*.4),cc,GLAZE,7,4)
        return
    if kind in ('strap','heart','saw'):
        for j in range(3 if coarse else 6):
            t=2.4*j; q=polar(p,r*(.96-.08*j),r*.6*j,t)
            g.tube([add(p,(0,r*.61*j,0)),add(q,(0,r*.15,0)),q],.003,'a4ac66',FIBRE,4,False)
            g.lathe(q,[(.51*r,-.65*r),(.35*r,-.4*r),(.4*r,-.18*r),(.11*r,.11*r)], [cc,between(cc,'fdf7e4'),cc,tint(cc,.66)],PETAL,8,.13,wind=.7)
            g.pod(add(q,(0,-.6*r,0)),.16*r,'ffbd47',GLOW,6,3)
        return
    petals={'spoon':6,'lotus':10,'trio':5,'maple':6,'star':15}.get(kind,6)
    for k in range(2 if kind in ('star','lotus','spoon') and not coarse else 1):
        for j in range(petals):
            a=tau*(j+k*.5)/petals
            size=r*rng.uniform(.9,1.08)*(1-k*.22)
            rows=[]
            for i in range(4 if coarse else 7):
                t=i/(3 if coarse else 6);row=[]
                for s in (-1,0,1):
                    q=polar(p,size*(.1+t),size*(.2*sin(pi*t)+t*(.32+k*.52)+.085*s*s),a)
                    w=size*(.32 if petals<10 else .19)*(.035+sin(pi*t)**.55)
                    q=mad(q,radial(a+pi/2),w*s)
                    n=unit(add(Y,mul(radial(a),-.3-.4*cos(pi*t))))
                    color=between(tint(cc,.7),between(cc,'fff6cc',.42),t)
                    row.append(g.vert(q,n,color,((s+1)*.5,t),PETAL,.72))
                rows.append(row)
            g.grid(rows)
    g.pod(add(p,(0,.24*r,0)),(.38*r,.29*r,.38*r),'a55424' if kind=='star' else 'feb72c',PETAL,9,5)
    if not coarse:
        for j in range(8):
            g.pod(polar(p,.29*r,.45*r,j*pi/4),r*.068,'ffe98e',GLOW,5,3)

def plant(index,stage):
    name,shape,H,R,c0,c1,flower,*_=PLANTS[index]
    rng=random.Random(index*103+353)
    dry,coarse=stage==3,stage==4
    st=2 if coarse or dry else stage
    if dry: c0,c1,flower="725135","cfaa64","c79450"
    H*=[.2,.61,1][st];R*=[.38,.77,1][st]
    if dry:H*=.8
    if st==0:c1=between(c1,'d9ee8a',.52)
    g=Mesh()
    main=between(c0,c1,.38)
    b=O
    if shape in ('fern','lotus','strap','trio','plume'):
        n=[3,5,9][st] if not coarse else 5
        for j in range(n):
            a=j*2.39996+.38
            d=radial(a); r=R*(.43+.39*j/n)
            h=H*(.83-.43*j/n)*rng.uniform(.87,1.08)
            if shape=='strap' or shape=='plume':
                blade(g,b,a,r*1.4,W=(.065 if shape=='strap' else .033)*(.55+.25*st),rise=h*.61,bend=h*.58,shape=shape,c0=c0,c1=c1,rng=rng,coarse=coarse,dry=dry)
            elif shape=='fern':
                pts=curve([O,polar(O,r*.16,h*.46,a),polar(O,r*.68,h,a),polar(O,r*1.19,h*.85,a)],4)
                g.tube(pts,[max(.001,.011*(1-i/13)) for i in range(13)],main,FIBRE,5,False,wind=.58)
                for k in range(3,12,2 if coarse else 1):
                    L=R*(.094+.27*sin(pi*k/12))
                    for s in (-1,1):
                        blade(g,pts[k],a+s*1.18,L,L*.22,L*.14,L*.12,shape,c0,c1,rng,True,dry)
            else:
                top=polar(b,r,h,a)
                g.tube(curve([b,polar(b,.33*r,h*.61,a),top],3),.006 if st!=2 else .009,main,FIBRE,5,False,wind=.35)
                if shape=='lotus':
                    blade(g,mad(top,d,-R*.35),a,R*.71,R*.35,.04,-R*.065,shape,c0,c1,rng,coarse,dry)
                    if st==2 and not coarse:g.pod(add(top,(0,.014,0)),(.021,.014,.021),'a2e7db',GLAZE,7,4)
                else:
                    for k in range(3):
                        blade(g,top,a+k*tau/3,R*.29,R*.167,h*.1,.004,shape,c0,c1,rng,coarse,dry)
        if shape=='fern':
            tip=polar(O,.16*R,.86*H,1.3)
            spiral=[(tip[0]+cos(pi-i*.28)*R*.135*(1-i/33),tip[1]-sin(pi-i*.28)*R*.135*(1-i/33),tip[2]) for i in range(29)]
            pts=curve([O,(0,H*.46,0),spiral[0]],3)+spiral[1:]
            g.tube(pts,[R*(.032-i*.00051) for i in range(len(pts))],c1,FIBRE,7,wind=.39)
    else:
        stalks=1 if st==0 else (2 if coarse or st==1 else (4 if shape in ('bamboo','bead') else 3))
        for k in range(stalks):
            a=k*2.4+.45
            h=H*(.9-.11*k)
            r=R*(.085 if k==0 else .54)
            pts=curve([O,polar(O,r*.47,h*.28,a-.43),polar(O,r*.75,h*.65,a+.21),polar(O,r,h,a)],4)
            thick=.018 if shape in ('bamboo','bead') else .011
            if st==0:thick*=.52
            g.tube(pts,[thick*(1-i*.043) for i in range(len(pts))],main,FIBRE,6,wind=.32)
            for j in range(2 if st==0 else 3,12,4 if st==0 or coarse else 2):
                pos=pts[j]; direction=a+j*1.2
                if shape=='bamboo':g.tube([add(pos,(0,-.012,0)),pos,add(pos,(0,.012,0))],[.015,.021,.016],c1,FIBRE,7)
                if shape=='heart' and j==7:
                    g.tube([add(pos,(.068*sin(t*.32)*(1-t/34),.093*t/26,.073*(1-cos(.32*t))*(1-t/35))) for t in range(28)],.002,c1,FIBRE,4,False)
                for side in range(2 if shape in ('spoon','bead','bamboo') and st>0 else 1):
                    d=direction+pi*side
                    L=R*rng.uniform(.83,1.10)*(1.01-.041*j)
                    width={'spoon':.34,'saw':.28,'maple':.53,'heart':.47,'bamboo':.125,'bead':.38,'star':.36}[shape]*L
                    leaf=polar(pos,.105*L,.12*L,d)
                    g.tube([pos,leaf],thick*.35,main,FIBRE,4,False)
                    blade(g,leaf,d,L,width,L*(.16+.19*j/10 if not dry else -.15),L*.18,shape,c0,c1,rng,coarse,dry)
            if st==2 and not dry and k>0 and shape in ('spoon','bead','saw','heart'):
                bloom(g,pts[-1],.061,flower,shape,rng,coarse)
    if st==2 and not dry and shape!='fern':
        n=5 if shape=='plume' else 1
        for j in range(n):
            p=polar(b,.22*R if j else .06,H*(.91-.05*j),2.39*j)
            stem=curve([O,(0,H*.53,0),p],4)
            r=.071 if shape in ('strap','plume','bamboo','saw','heart') else .123
            top=add(p,(0,.24*r*12 if shape in ('strap','saw','heart') else .04,0))
            g.tube(stem+[top],.0095,main,FIBRE,6,False,wind=.46)
            bloom(g,p,r,flower,shape,rng,coarse)
    # 莳入时让根颈最低点精确触土。每个顶点的摆幅只由株高决定，主脉与叶面同步。
    root_y=min(p[1] for p in g.p)
    g.p=[(p[0],p[1]-root_y,p[2]) for p in g.p]
    g.kind=[(m,(0 if dry else .68)*smooth((p[1]-.01)/max(.35,H))) for p,(m,w) in zip(g.p,g.kind)]
    return g

def main():
    data=[]
    for i,(name,shape,h,w,c0,c1,flower,shade,moist,soil,hint,voice) in enumerate(PLANTS):
        meshes=[plant(i,k).export('herb_%02d_%d'%(i,k)) for k in range(5)]
        data.append(dict(id=f'27_rootvault.herb.{i:02}',name=name,shape=shape,colors=[c0,c1,flower],shade=shade,moist=moist,soil=soil,hint=hint,voice=voice,meshes=meshes))
        print(name,'五份三角数',[s['f'] for s in meshes],'成株高',meshes[2]['max'][1])
    write_json(MODULE/'data'/'27_flora.json',data)
if __name__=='__main__':main()
