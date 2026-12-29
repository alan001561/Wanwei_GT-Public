"""地形与演出布置的单一编辑源。所有坐标相对 Spawn，输出不含世界偏移。"""
from ww35_mesh import *
import ww35_craft as craft
import ww35_feast as feast
import ww35_grove as grove

def rounded(p):return [round(t,5) for t in p]

class Atlas:
    def __init__(self):
        self.models=[]
        self.d={k:[] for k in ('areas','props','solids','sites','notes','paths','gates','scenes','guides')}
        self.d['origin']=[8192,-228,8192]
    def model(self,m):
        self.models.append(m.save())
    def region(self,m,kind='walk',distance=460,detail=0):
        self.model(m)
        lo,hi=m.bounds()
        self.d['areas'].append([m.name,kind,rounded(lerp(lo,hi,.5)),round(length(sub(hi,lo))*.5,3),distance,detail])
    def put(self,name,p,yaw=0,scale=1,detail=0,group="base",reach=165):
        if isinstance(scale,(int,float)):scale=(scale,)*3
        self.d['props'].append(["35_"+name,rounded(p),round(yaw,5),rounded(scale),detail,group,reach])
    def solid(self,p,r,h,group='base',yaw=0):
        d=[r,0] if isinstance(r,(int,float)) else r
        self.d['solids'].append([rounded(p),list(d),round(h,5),group,round(yaw,5)])
    def site(self,key,title,p,hint,radius=2.84):
        self.d['sites'].append(dict(id="35_reunion/"+key,title=title,point=rounded(p),radius=radius,hint=hint))
    def note(self,key,title,body,p):
        self.d['notes'].append(dict(id='35_reunion/note_'+key,title=title,body=body,point=rounded(p)))
    def save(self):
        names=[m['name'] for m in self.models]
        assert len(set(names))==len(names)
        for row in self.d['props']:assert row[0] in names,row
        save_json(STAGE/'35_build.json',self.models)
        save_json(RUNTIME/'data'/'35_atlas.json',self.d)
        save_json(HERE/'35_mesh_index.json',self.models,True)
        print('35 图册',len(names),'件，',sum(x['triangles'] for x in self.models),'三角，',[(k,len(v)) for k,v in self.d.items()])

def amph(a,r,h=0):return (sin(a)*r,h,-20-cos(a)*r)

def tread(r,a):
    # 每排四级浅阶，朝两翼和外圈自然过渡。台心整块低平。
    f=min(1.,max(0.,(1.727-abs(a))/.436))
    y=sum(.136*min(1,max(0,(r-18.1-4.21*i-.423*j)/.217)) for i in range(4) for j in range(4))
    return y*f*max(0.,min(1.,(47.-r)/10.))

def dais(A):
    floor_mesh=Mesh('35_court')
    carving=Mesh('35_court_inlay')
    N=144
    rs=[0.,3.5,7.,12.,15.7,17.65]
    for i in range(4):
        for j in range(4):
            x=18.1+4.21*i+.423*j
            rs.extend([x,x+.217])
        rs.append(x+1.45)
    rs += [35.7,37.,40.5,47.,55.5,63.,70.]
    for j in range(N):
        a=tau*(j/N-.5);b=a+tau/N
        for k in range(len(rs)-1):
            r,s=rs[k:k+2]
            b0=b
            verts=[amph(t,u,tread(u,t)) for t,u in ((a,r),(a,s),(b0,s),(b0,r))]
            c=tint(SLATE,.993+.016*sin(.61*j+k) if r>17 else 1.03)
            if 17.65<r<35.6 and abs(a)<1.48:
                c=tint(LIME,.913+.061*sin(j*.147+k))
            if r>=47:c=tint(SLATE,.883+.071*sin(j*.255+k))
            if s-r<.29 and abs(a)<1.65:c=tint(PALE,.842)
            if r==0:verts=verts[:3]
            floor_mesh.face(verts,c,Y,[(p[0],p[2]) for p in verts])
    A.region(floor_mesh)
    # 细窄箍铜与桂花纹。首席前方保留一条光洁行走线。
    for r in [3.94,4.18,7.71,13.9,14.17,17.94,20.,24.21,28.42,32.63,36.04,36.27]:
        for j in range(N):
            a=tau*(j/N-.5);b=a+tau/N
            if 18.<r<36 and abs(a)>1.22:continue
            w=.065 if r>18 else .041
            verts=[amph(t,u,tread(u,t)+.011) for t,u in [(a,r),(a,r+w),(b,r+w),(b,r)]]
            carving.face(verts,BRONZE if r>18 else GOLD,Y)
    for j in range(16):
        a=j*pi/8
        feast.star(carving,amph(a,6.036,.009),.44 if j%2==0 else .215,GOLD,a,.013)
    for z in (-2.78,-4.16,-6.93,-9.22,-11.03):
        for s in (-1,1):
            p=(1.37*s,.014,z)
            feast.star(carving,p,.16,GOLD,z,.008)
    for c,r in [((0,.008,-15),2.97),((0,.006,7),1.239),((0,.007,18.2),1.91)]:
        for k in (1.,.978):
            carving.torus(c,r*k,.014,GOLD,60,5)
    feast.ring_mark(carving,(0,.018,7),.89)
    feast.ring_mark(carving,(0,.017,18.2),.752)
    A.region(carving,'trim',145)

def house(A,p,k,yaw=0.):
    A.put(['tea_hall','ochre_hall','ferry_hall'][k],p,yaw,reach=236)
    for x in (-craft.POST_X,craft.POST_X):
        for z in (-craft.POST_Z,craft.POST_Z):
            q=add(p,rotate((x,0,z),yaw))
            A.solid(q,.305,3.46)
    for x in (-1.77,1.77):
        A.put(['ribbed_lamp','marrow_lamp','tall_lamp'][k],add(p,rotate((x,2.276+k*.116,1.83),yaw)),yaw,.91,0,'warm',127)
    A.solid(add(p,(0,3.428+k*.21,0)),(6.32,5.01),.61,'base',yaw)

def kitchen(A):
    for p,k,y in [((-6.71,0,-6.81),0,-.124),((6.72,0,-8.21),2,.113),
                  ((7.66,0,-16.13),1,-.146),((-7.61,0,-16.27),0,.24),
                  ((21.41,0,-5.75),2,-.976),((-21.91,0,-6.29),1,1.123)]:
        house(A,p,k,y)
    # 采集点不以图标代替目标，桂花、米斗、灶、井、糖作各自有实体。
    A.put('picking_branch',(-6.28,0,-6.855),-.57)
    A.solid((-6.28,0,-6.855),.336,2.365)
    A.put('blossom_trug',(-5.265,0,-6.416),-.272,1,0,'base',74)
    A.solid((-5.265,0,-6.416),.459,1.222)
    A.site('pick','闻桂亭',(-5.265,0,-6.416),'摘下低枝上的金桂',3.08)
    for p,s in [((5.43,0,-8.103),1.),((6.88,0,-8.73),.87),((7.67,0,-8.05),.735)]:
        A.put('woven_rice',p,.56,s,0,'base',83)
        A.solid(p,.456*s,1.094*s)
    A.site('rice','拣米廊',(5.736,0,-8.103),'舀一竹斗新糯米',3.18)
    A.put('moon_stove',(6.69,0,-16.46),-.573)
    A.solid((6.69,0,-16.46),.818,1.188)
    A.site('stove','月牙灶',(6.69,0,-16.46),'选食谱，起锅装进食盒',3.04)
    A.put('lotus_well',(21.044,0,-5.72))
    A.solid((21.044,0,-5.72),.841,1.381)
    A.site('spring','叠莲井',(21.044,0,-5.72),'汲取一瓢叶上清露')
    A.put('sugar_works',(-21.41,0,-6.153),.683)
    A.solid((-21.41,0,-6.153),.713,2.158)
    A.site('malt','牵丝坊',(-21.41,0,-6.153),'卷起熬好的麦芽糖')
    A.put('guest_letter',(-6.646,0,-16.14),.952,1.16)
    A.solid((-6.646,0,-16.14),.455,1.538)
    A.site('letter','留笺驿',(-6.646,0,-16.14),'添一双碗筷，听食灵读回笺',3.17)
    A.put('inlaid_table',(0,0,-15),0,1,0,'table',149)
    A.solid((0,0,-15),(3.593,1.724),.868,'table')
    chairs=[]
    for i,(x,z) in enumerate([(-.814,-13.516),(.814,-13.516),(-.814,-16.484),(.814,-16.484)]):
        p=(x,0,z)
        A.put('brocade_stool',p,0,1.,0,'table',139)
        A.solid(p,.32,.519,'table')
        chairs.append(p)
    A.d['chairs']=chairs
    for m in range(3):
        for j in range(3):
            A.put(f'course_{m}{j}',((j-1)*.748,.853,-14.981),j*.63,1.,0,'dish'+str(m*3+j),67)
    A.site('table','团圆案',(0,0,-15),'铺席、留座、把食盒里的菜端上桌',3.82)
    A.site('return','归程灯',(0,0,7),'保存并结束本次本地旅程',2.14)
    for s in (-1,1):
        p=(s*2.38,0,7.)
        A.put('path_light',p,0,1.18,0,'warm')
        A.solid(p,.366,2.175)
    A.site('photo','照影台',(0,0,18.2),'面向古桂，在本机留一幅席间合照',3.)
    for s in (-1,1):
        A.put('path_light',(2.528*s,0,18.213),0,.86,0,'warm')
        A.solid((2.528*s,0,18.213),.269,1.617)
    p=amph(0,33.95,tread(33.95,0))
    A.put('echo_bell',p)
    A.solid(p,(2.965,1.469),3.268)
    A.site('bell','四时钟',p,'让风把回笺送到山的另一面',3.25)

def gallery(A):
    # 留出正中及两条斜向通道，远拱与近座分批点亮。
    for row in range(4):
        r=20.9+4.21*row
        for j in range(-6-row,7+row):
            a=j*1.223/(6+row)
            if j==0 or abs(abs(a)-.71)<.117:continue
            p=amph(a,r,tread(r,a))
            A.put('gallery_bench',p,-a)
            A.solid(p,(2.256,.509),.51,'base',-a)
            if (j+row)%2==0:
                q=amph(a,r+.721,tread(r+.721,a))
                A.put('path_light',q,-a,.811,0,'row'+str(row+1))
                A.solid(q,.251,1.528)
    for j in range(-9,10):
        r=36.187;a=j*.1424
        p=amph(a,r,tread(r,a))
        A.put('vault',p,-a,1.121,0,'base',324)
        for s in (-1,1):
            A.solid(add(p,rotate((2.478*s,0,0),-a)),.473,3.995)
        A.solid(add(p,(0,4.615,0)),(5.34,.766),1.911,'base',-a)
        A.put('tall_lamp',add(p,(0,4.501,0)),-a,1.166,0,'row5',263)
    tree,leaves,lamps=grove.great_tree()
    origin=(-8.59,0,-30.57)
    A.model(tree)
    A.put('ancestral_osmanthus',origin,0,1.,0,'base',413)
    A.solid(add(origin,(-.48,0,0)),3.177,8.019)
    for j in range(15):
        a=j*2.39996
        A.solid(polar(origin,a,3.409),.813,1.341)
    for j,(p,k,yaw) in enumerate(leaves):
        A.put('gui_plume',add(origin,p),yaw,k,2,'base',150)
        A.put('gui_cloud',add(origin,p),yaw,k,3,'base',390)
    for p in lamps:A.put('marrow_lamp',add(origin,p),0,1.,0,'row3',217)
    # 上方双弧灯索把前景与树冠接在一起。
    wires=Mesh('35_silk_bridge')
    for k,z in enumerate([-21.7,-27.85]):
        path=curve([(-13.58,8.9,z-.917),(-4.77,3.71+k*2,z+1.49),(4.96,3.85+k*2,z+.48),(13.98,9.77,z-1.73)],32)
        wires.sweep(path,.029,ROPE,6)
        for j in range(2,32,3):
            p=add(path[j],(0,-.804,0))
            A.put('marrow_lamp' if j%2 else 'ribbed_lamp',p,j*.732,1.,0,'row'+str(k+1),197)
        for p in (path[0],path[-1]):
            wires.sweep([(p[0],0,p[2]),p,add(p,(0,.31,0))],[.194,.104,.087],LACQUER,9)
            wires.sphere(add(p,(0,.397,0)),.158,.196,.158,GOLD,9,6)
            A.solid((p[0],0,p[2]),.213,p[1])
    # 透空桂轮在拱廊后上方，内外两条刻纹，中央保留负形。
    center=(0,21.4,-65.)
    for r,w,c in [(15.6,.56,BRONZE),(15.78,.076,GOLD),(14.808,.124,GLOW),(13.971,.112,JADE)]:
        wires.sweep([add(center,(sin(i*tau/80)*r,cos(i*tau/80)*r,0)) for i in range(81)],w,c,10,False)
    for j in range(24):
        a=tau*j/24
        p=add(center,(sin(a)*14.45,cos(a)*14.45,0))
        wires.sphere(p,.19,.19,.129,PETAL,6,4)
    for s in (-1,1):
        p=(s*9.14,0,-65.)
        wires.lathe(p,[(1.672,0),(1.717,.313),(1.413,.5),(.609,9.05),(.943,9.23),(.879,10.29)],SLATE,12)
        A.solid(p,1.726,9.964)
    A.region(wires,'trim',406)

def tales(A):
    entries=[
        ("dew","晾花的旧簸箕","边沿缝了两次。桂花落满一斗，还得留三朵夹在给外婆的信里。",(-7.639,0,-5.95),'blossom_trug',.72),
        ("measure","小斗还米","把欠的一斗米盛得尖尖的，是这条巷里不写在纸上的利息。",(7.354,0,-7.04),'woven_rice',.673),
        ("spoon","夜值人的食盒","铜扣朝着井口。守泉人总把第一碗，留给赶最后一班筏的人。",(23.225,0,-6.586),'carry_basket',1.4),
        ("char","熄灶前的分糖纸","纸角有五个油点。学徒先替几个弟弟数好，再把自己的那份分开。",(-23.05,0,-5.519),'guest_letter',.812),
        ("ribbon","压在灯下的红线","远行那日剪下半截。余下的一半，等两头重新绾在一起。",(-11.981,0,-23.08),'ribbed_lamp',.863),
        ("crock","给雷雨留的碗","岩缝响起第一声春雷，窑匠就翻正这只碗，等它接满新水。",(12.3,0,-26.92),'lotus_well',.694),
        ("braid","走样的盘扣","做扣子的人视力日渐模糊，最后一粒盘成了一朵桂花。",(-5.36,0,8.74),'brocade_stool',1.),
        ("salt","船户的粗米","盐船不常靠岸。有人把年年攒下的舱底米，装在同一个有补丁的篓子里。",(10.106,0,6.874),'woven_rice',.81),
        ("lamp","不点正中的灯","那晚孩子们认错了回家的灯。自此，一高一低的两盏总是并排。",(4.246,0,19.267),'path_light',1.24),
        ("heron","白鹭歇脚处","石上留下两排浅印。送信的筏子经过时，它们才想起飞。",(-16.146,0,12.832),'fern',1.646),
        ("lullaby","靠背上的小划痕","一家人看戏坐在末排。每年添一道刻痕，终于比檐下的风铃还高。",(21.864,0,-19.884),'gallery_bench',1.),
        ("mist","潮纸灯笺","最末一行被水洇开，只看得清最后四个字。记得回来。",(-25.854,0,-17.906),'guest_letter',1.14)]
    for j,(name,title,body,p,mesh,k) in enumerate(entries):
        A.note(name,title,body,p)
        if mesh=='ribbed_lamp':
            A.put('path_light',p,0,.81,0,'warm')
            A.put(mesh,add(p,(0,1.516,0)),j*.4,k,0,'warm')
        else:A.put(mesh,p,j*.4,k,0,'warm' if mesh=='path_light' else 'base',103)
        if mesh=='gallery_bench':A.solid(p,(2.25,.5),.51,'base',j*.4)
        elif mesh!='fern':A.solid(p,{'path_light':.323,'lotus_well':.832,'carry_basket':.298}.get(mesh,.425)*k,1.163*k)
        if name=='lamp':
            A.put('path_light',add(p,(.963,0,.046)),0,.631,0,'warm')
            A.solid(add(p,(.963,0,.046)),.206,1.182)
    # 从不同方位进场仍能辨识井、糖坊和钟廊。
    for s in (-1,1):
        for i in range(4):
            p=((13.533+i*2.183)*s,0,-2.443+.196*i)
            A.put('lumen_reed',p,i*.624,.721+i*.089,1)
    A.d['scenes']=[
        ['arrival',[.82,2.756,4.413],[-.96,2.45,-16.45],62.],
        ['blossom',[-3.683,1.542,-4.683],[-5.986,1.18,-6.68],52.],
        ['meal',[2.907,1.984,-12.567],[.25,.866,-15.19],48.],
        ['steam',[4.647,1.735,-14.776],[6.694,1.129,-16.336],54.],
        ['arcade',[.279,4.038,-48.31],[0.,2.836,-15.],64.],
        ['corner',[4.588,1.833,-10.567],[1.643,2.517,-18.137],69.],
        ['wide',[24.89,14.655,17.14],[-2.981,6.48,-23.351],69.],
        ['bridge',[-522.,-39.,-203.],[-530.,-24.,-235.],64.]]

def court(A):
    for builder in (feast.all_models,craft.all_models,grove.all_models):
        for m in builder():A.model(m)
    dais(A);kitchen(A);gallery(A);tales(A)
