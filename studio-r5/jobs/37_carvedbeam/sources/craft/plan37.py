"""街坊局部坐标以 Spawn 为原点。唯一的岛内换算在模块与 Marker3D 处。"""
from garden37 import *

ORIGIN=(-4096,-228,-12288)
GATES={
    'D36_37':((-2048,-72,736),(-1,0,0),'西 · 照岩驿'),
    'D37_38':((2048,-36,224),(1,0,0),'东 · 青瓦驿'),
    'D37_42':((-352,-84,2048),(0,0,1),'南 · 沉香驿')}
PROFILE=[(-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0)]
HOUSES=[
    ('听泉前坊',-10.4,-8.6,10.4,8.2,1),
    ('分茶屋',10.4,-8.6,10.4,8.2,1),
    ('如合工坊',0,-25,16,12,1),
    ('叠梁楼',0,-52,18,18,3),
    ('团圆堂',0,-86,20,18,3),
    ('守钟楼',23,-52,18,18,3),
    ('染绦院',-21,-26,12,10,1),
    ('照纸阁',22,-26,12,10,1),
    ('酿梅坊',-21,-52,12,14,1),
    ('记工斋',-21,-86,12,12,1),
    ('拾芳阁',22,-86,12,12,1),
    ('寄饭驿',18,7,12,10,1)]
TALES=[
    ('余下半尺','师傅每量一匣便多留半尺，攒够了给楼顶的长桌添条凳。'),
    ('第三盏','两盏盛茶，第三盏接屋檐的滴水。满到青线，米该下锅了。'),
    ('断齿','梳齿断在第九格。徒弟照着缺口，做出第一枚咬得住的榫。'),
    ('静铃','把中间一枚铃的舌头收了，夜里送饭的人就不会吵醒楼下。'),
    ('半幅锦','剩下半幅没裁，等新来的客人选好木色，再配一条提绳。'),
    ('空灯胎','守钟人把灯纱借给了纸坊。灯芯还在，回来就能补好。'),
    ('纸渡','两个孩子各折一只小船，约好从不同的水道回到同一口灶。'),
    ('旧辘轳','这只辘轳吊过天轮的第一根楔子。铜轴被手心磨成了亮金。'),
    ('两封酒','一坛等梅子红，一坛等远人归。去年的封泥上有同一个指印。'),
    ('红筹','工钱都已结清，正中这一枚红筹，记着大家欠彼此的一顿饭。'),
    ('岭上花','岩缝里的花只认水声。窗台留了条缝，把听泉坊的湿风请进来。'),
    ('家书卷','谁出门谁捎一卷。最短的那封只写着一句，锅里还温着呢。')]

def xyz(p):
    return [round(a,5) for a in p]

def world(p): return add(ORIGIN,p)
def pos(o,x,y,z,a=0): return add(o,ry((x,y,z),a))
def along(a,b):
    d=sub(b,a)
    return -atan2(d[2],d[0])
def flat(d): return (d[0],0,d[2])
def move_y(p,h): return (p[0],p[1]+h,p[2])
def qr(x1,x2,z1,z2,h=0):
    return [(x1,h,z1),(x1,h,z2),(x2,h,z2),(x2,h,z1)]

class Plan:
    def __init__(self):
        self.objects=[]
        self.floor=[]
        self.ceiling=[]
        self.walls=[]
        self.arts=[]
        self.doors=[]
        self.marks=[]
        self.paths={}
        self.signs=[]
        self.joins={}
        self.points=[]
        self.catalog=json.loads((SRC/'masters'/'37_catalog.json').read_text('utf-8'))
        self.shape_index={}
        self.rng=random.Random(371111)
        self.lights=[]
        self.family=[]
        self.workshops=[]
        self.landings=[]
        self.chime=[]
        self.street=[]
        self.views=[]
        self.roof_lines=[]
    def put(self,key,p,yaw=0,scale=(1,1,1),kind=0):
        # 0 建物，1 近景，2 可拆装饰，3 轮廓，4 洞壳，5 远路，6 近身细节
        self.objects.append([key,xyz(p),round(yaw,7),xyz(scale),kind])
    def handmade(self,key,gs,at=O,yaw=0,kind=0):
        assert key not in self.shape_index
        self.shape_index[key]=[g.save(key) for g in gs]
        self.put(key,at,yaw,kind=kind)
    def block(self,p,size,yaw=0,tag='wall'):
        assert min(size)>.001,tag
        self.walls.append([xyz(p),xyz(size),round(yaw,7),tag])
    def barrier(self,a,b,w,h,tag='rail'):
        d=sub(b,a)
        self.block(move_y(lerp(a,b,.5),h*.5),(length(flat(d))+.018,h+abs(d[1]),w),along(a,b),tag)
    def walk(self,p,mat='wood'):
        for t in [(0,1,2),(0,2,3)]:
            a,b,c=[p[j] for j in t]
            n=cross(sub(b,a),sub(c,a))
            assert abs(n[1])>.000005,(mat,p)
            if n[1]<0: b,c=c,b
            self.floor.append([xyz(a),xyz(b),xyz(c),mat])
    def overhead(self,p):
        # 只负责镜头收缩。厚楼板底部与屋顶背面不能被当地坪。
        self.ceiling.extend([[xyz(p[j]) for j in face] for face in ((0,1,2),(0,2,3))])
    def mark(self,key,p,kind,title,body='',reach=2.65):
        self.marks.append(dict(id='37_carvedbeam_'+key,p=xyz(p),kind=kind,title=title,body=body,reach=reach))
    def door(self,key,p,a,i):
        self.doors.append(dict(id='37_carvedbeam_'+key,p=xyz(p),angle=round(a,7),style=i))
    def lamp(self,p,scale=1.,light=False):
        self.put('lamp',p,0,(scale,)*3,1)
        if light: self.lights.append(xyz(move_y(p,.36*scale)))
    def family_lamp(self,gs,p,h,origin=O):
        """开席时点亮。由灯顶铜钩实际连到檩木，灯身与吊件共用安装点。"""
        self.family.append(xyz(add(p,origin)))
        top=move_y(p,self.catalog['lamp']['lods'][0]['anchors']['hook'][0][1])
        assert h>top[1]
        for g in gs:
            g.tube(move_y(top,-.011),(p[0],h,p[2]),.021,BRASS,7)
            if g.lod<2:
                g.lathe(move_y(top,-.017),[(0,.055),(.032,.049),(.086,.021)],EBONY,8)
    def road_lamp(self,p,a,scale=1,light=False,solid=True):
        self.put('stand',p,a,(scale,)*3,1)
        self.lamp(pos(p,.839*scale,2.05*scale,0,a),scale,light)
        if solid: self.block(move_y(p,1.36*scale),(.42*scale,2.73*scale,.42*scale),a,'post')
    def rails(self,a,b,thick=.16):
        d=sub(b,a)
        assert abs(d[1])<.001
        n=max(1,round(length(d)/2.4))
        for j in range(n):
            self.put('rail',lerp(a,b,j/n),along(a,b),(length(d)/(n*2.4),1,1))
        self.barrier(a,b,thick,1.18)
    def fixture(self,key,p,size,a=0,kind=1):
        self.put(key,p,a,kind=kind)
        self.block(move_y(p,size[1]/2),size,a,'furniture')
    def save(self):
        core={'version':1,'houses':HOUSES,'doors':self.doors,'marks':self.marks,'paths':self.paths,
              'signs':self.signs,'joints':self.joins,'lights':self.lights,'family':self.family,'views':self.views,
              'street':self.street,'roof_lines':self.roof_lines,'survey':self.points,'workshops':self.workshops,
              'landings':self.landings,'chime':self.chime}
        write_json(DATA/'37_district.json',core,True)
        write_json(DATA/'37_layout.json',{'objects':self.objects,
            'parts':{k:[int(Path(r['file']).stem.rsplit('_',1)[1]) for r in q] for k,q in self.shape_index.items()}},True)
        write_json(DATA/'37_walk.json',{'triangles':self.floor,'walls':self.walls,'overhead':self.ceiling},True)
        write_json(SRC/'masters'/'37_district_meshes.json',self.shape_index)
        print('分区网格',len(self.shape_index),'布置',len(self.objects),'地面三角形',len(self.floor),
              '实碰撞',len(self.walls),'活动门',len(self.doors),'交互点',len(self.marks))
