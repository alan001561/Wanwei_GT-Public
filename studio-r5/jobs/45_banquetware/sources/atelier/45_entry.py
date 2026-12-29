"""只编译听汤灶小院和两个断面。不会打开整区制作库。"""
import importlib
from street import *
v=importlib.import_module('45_valley')
vec=v.vec

def landing():
    site=v.Town('45_entry')
    site.plaza('landing',(0,0,-5),30,36,True)
    site.kitchen(0,(-5.7,0,-7.45),0,0)
    # 原量斗压在直行进灶线上。两件旧物移到廊柱外，仍与物件的碰撞、读点相符。
    for j in range(2):
        story=site.stories[j]
        old=story['site']
        q=[-11.09 if not j else -.35,0,-6.97]
        story.update(site=q,stand=vec(shift(q,z=1.071)))
        desc=next(a for a in site.instances if a[0]=='45_story'+str(j))
        desc[1]=q
        desc=next(b for b in site.blocks if b[3]=='story' and abs(b[0][0]-old[0])<.01)
        desc[0]=vec(shift(q,y=.399))
        desc[1]=[.69,.798,.62] if not j else [.96,1.096,.68]
    site.banquet_tables()
    # 砧板上的面团，切过的葱圈和盛面的汤勺分别挂在操作点。
    m=Mesh()
    for j in range(3):
        m.tube([(-.089,.011,.013*j),(.007,.008,.013*j),(.098,.014,.013*j),(.153,.016,.013*j)],
               [.0059,.0054,.0049,.0034],'leaf',['6b9f38','93b94f','4b8d33'][j],8)
    site.asset('scallions',m,ORIGIN)
    site.pieces.pop()
    m=Mesh()
    for j in range(23):
        ringlet(m,((j%6-3)*.013,.003+.0005*(j%3),(j//6)*.012),j,False,LEAF[j%5])
    site.asset('slices',m,ORIGIN)
    site.pieces.pop()
    # 桌上改亮的莲芯小灯，灯托落在红绸面而非半空。
    m=Mesh()
    m.lathe(ORIGIN,[(0,0),(.045,0),(.049,.004),(.043,.012),(.034,.019),(.056,.052),
                    (.049,.056),(.042,.045),(.022,.027),(0,.027)],'celadon','528a82',32,8,.095)
    m.hoop((0,.051,0),.056,.0026,'gold',GOLD,32,5,petals=8,wave=.095)
    m.tube([(0,.027,0),(0,.063,0)],.004,'wood','442620',7)
    site.asset('cup',m,ORIGIN)
    site.pieces.pop()
    m=Mesh()
    m.tube([(0,.054,0),(0,.082,0),(.002,.109,0),(.009,.141,0)],[.006,.015,.009,.0003],'ember','ffbd50',9)
    site.asset('wick',m,ORIGIN)
    site.pieces.pop()
    m=Mesh()
    m.lathe(ORIGIN,[(0,-.012),(.147,-.012),(.163,-.009),(.18,.008),(.18,.014),
            (.171,.014),(.156,.002),(.135,0),(0,0)],'wood','986043',36,8,.021,.91)
    m.hoop((0,.014,0),.176,.0021,'gold',GOLD,36,5,.91,8,.021)
    m.socket('45_porcelain',ORIGIN)
    m.socket('45_hold',(.152,-.008,.014))
    site.asset('tray',m,ORIGIN)
    site.pieces.pop()
    # 每段木栏的脚点与阻挡共用端点，近景能回望水岸。
    m=Mesh()
    for a,b in [((-14.7,0,-22.7),(14.7,0,-22.7)),((14.7,0,-22.7),(14.7,0,12.7)),
                ((14.7,0,12.7),(-14.7,0,12.7)),((-14.7,0,12.7),(-14.7,0,-22.7))]:
        length0=length(diff(a,b))
        count=round(length0/2.4)
        site.block(shift(mix(a,b,.5),y=.51),(length0,1.02,.19),atan2(a[2]-b[2],b[0]-a[0]),'rim')
        for y,r in [(.21,.051),(.72,.039),(.934,.066)]:
            m.tube([shift(a,y=y),shift(b,y=y)],r,'wood',WOOD,7,repeat=length0/2)
        for j in range(count):
            p=mix(a,b,j/count)
            m.lathe(p,[(.133,0),(.125,.134),(.075,.154),(.073,.968),(.097,1.015),(.06,1.08),(0,1.12)],
                    'wood',EDGE,8)
            m.hoop(shift(p,y=.972),.079,.011,'gold',BRASS,8,5)
    site.asset('rail',m,(0,0,-5),126)
    # 靠路磨损的薄水痕与瓦当下三股滴水。大雨时另见檐下落水。
    m=Mesh()
    for j in range(12):
        a=2.4*j
        m.lathe((-9.54+j*.692,.0018,-4.15+.158*sin(a)),
                [(0,0),(.158,.0003),(.136,.0007),(0,.00081)],'wet','74786a',14,3,.139,.33+.12*cos(a))
    site.asset('rainline',m,(-5.7,0,-4.15),43,True,False)
    # 谷底和环楼是本院可见的远景，不生成远处可走面。只取已有檐脊母线与挑楼。
    m=Mesh()
    for j in range(6):
        r=72+j*81
        ring=[]
        for k in range(49):
            a=tau*k/48
            h=-19-.016*r+.39*sin(8*a+.31*j)
            ring.append((r*cos(a),h,r*sin(a)-156))
        if j:
            m.grid([prev,ring],'water','548989',lambda u,v:(u*2,v*6),wrap=True)
        else:
            m.grid([[(0,-20,-156)]*49,ring],'water','60958d',lambda u,v:(u,v*4),wrap=True)
        prev=ring
    site.asset('water',m,(0,-20,-156),700,False,False)
    m=Mesh()
    def spot(a,r,y):return (r*cos(a),y,-211+r*sin(a))
    for s in [-1,1]:
        row=[]
        for off,y in [(0,31.7),(5,29.1),(9.8,28.55),(10.1,28.88)]:
            row.append([spot(k*tau/128,76+s*off,y+.57*cos(k*pi/8)**6) for k in range(129)])
        m.grid(row,'tile','376367',lambda u,v:(u*.66,v),flip=s<0,wrap=True)
        m.grid([[shift(q,y=-.37) for q in rr] for rr in row],'wood','72442f',flip=s>0,wrap=True)
        m.tube(row[-1],.29,'tile','598c85',7,repeat=41)
        m.tube([shift(p,y=-.44) for p in row[-1]],.24,'wood','b36336',6,repeat=41)
        for j in range(64):
            a=j*tau/64
            p=spot(a,76+s*6.52,22)
            m.tube([p,shift(p,y=6.363)],.233,'wood','8e4025',7,repeat=3)
            if s==1:
                site.add('lamp',spot(a+.048,85,28.37),-a,2.41,372,0,'vista')
            if j%8==0 and s==1:
                site.add('tower',spot(a,76,29),pi*.5-a,.78 if j%16 else 1.16,372,0,'vista')
        m.grid([[spot(k*tau/128,r,y) for k in range(129)] for r,y in
                  [(76+s*8.86,22),(76+s*8.86,21),(76+s*8.49,20),(76+s*8.11,19.76)]],
               'slate','ae916f',lambda u,v:(u,v*.45),flip=s<0,wrap=True)
    m.grid([[spot(k*tau/128,r,22) for k in range(129)] for r in [67.14,84.86]],'wood','9e704c',wrap=True)
    for j in range(24):
        a=j*tau/24
        site.add('pier',spot(a,76,20),-a,(2.986,51,2.986),379,0,'vista')
        for r in [69,83]:
            m.tube([spot(a+k*tau/288,r,9.9+10.12*sin(k*pi/12)**.55) for k in range(13)],
                   1.27,'stone','a48969',8,repeat=7)
    site.asset('ring_silhouette',m,(0,22,-211),624)
    g=site.seed
    for j in range(34):
        a=j*tau/34
        radius=g.uniform(52,111)
        h=g.uniform(37,83)
        x=cos(a)*radius
        z=sin(a)*radius
        if z<0 and abs(x)<39:continue
        site.add('reef',(x,-46,z),a,(radius*.29,h,radius*.397),276,0,'vista')
    for j in range(21):
        a=pi+j*pi/20
        site.add('reef',(281*cos(a),-67,-164+250*sin(a)),a,(71,g.uniform(91,164),76),681,0,'vista')
    for j in range(15):
        a=j*2.417
        site.add('reef',(84*cos(a),104,-82+98*sin(a)),a,(104,26,100),539,0,'ceiling')
    site.gate('D44_45',(-2048,-84,480),(1,0,0),(0,0,1))
    site.gate('D40_45',(-608,-36,-2048),(0,0,1),(1,0,0))
    # 生成器中 gate() 的 16 米接应路面及拱壁是夹具，不加入试玩步数。
    site.bank.close()
    info=dict(origin=HOME_LOCAL,assets=site.pieces,props=site.instances,walk=site.ground,
              collision=site.blocks,lights=site.lights,gates=site.gates,vault=site.solids,
              kitchen=site.kitchens[0],stories=site.stories,tables=site.tables,
              scope='听汤灶独立首席；环楼仅远景；西口与北口只验收端面')
    out_json(ART/'45_landing.json',info)
    print('小院场景',len(site.instances),'项，地面三角',len(site.ground),'个，夹具',len(site.gates),'处')
HOME_LOCAL=[8192,-228,-8192]
if __name__=='__main__':landing()
