"""局部坐标的材质函数，RGB 为漫反射调制，A 为线性粗糙度，独立法线供近景。"""
from kiln import *

# 材质编号、名称、基准粗糙度、金属度、自发光倍率、透射近似、凹凸强度
TABLE=[
 ('celadon','雨青积釉',.21,0,0,1,.35),
 ('cloud','青花如意卷草',.23,0,0,1,.2),
 ('gold','描金磨口',.28,.78,0,1,.35),
 ('clay','火照露胎',.81,0,0,1,.8),
 ('grain','蒸谷与麦心',.47,0,0,1,.45),
 ('skin','果皮星斑',.37,0,0,1,.6),
 ('leaf','菜脉与苇叶',.44,0,0,1,.3),
 ('broth','澄清汤体',.13,0,0,.77,.08),
 ('syrup','糖与油膜',.14,.05,0,1,.15),
 ('sear','煎痕焦边',.51,0,0,1,.8),
 ('meat','鱼腹层理',.36,0,0,1,.55),
 ('wood','樟木细榫',.57,0,0,1,1.15),
 ('iron','黑铁锤印',.49,.57,0,1,1.1),
 ('slate','deep_slate_01',.74,0,0,1,1.5),
 ('stone','岩层方解石脉',.85,0,0,1,1.7),
 ('plaster','麻灰墙与雨蚀',.86,0,0,1,.85),
 ('tile','窑变瓦',.39,0,0,1,.5),
 ('silk','竹经织物',.68,0,0,1,.35),
 ('paper','透灯茧纸',.62,0,.72,1,.22),
 ('ember','炉窑炭火',.53,0,1.8,1,.55),
 ('moss','水边细苔',.89,0,0,1,.65),
 ('water','暗河微鳞',.21,.08,0,1,.25),
 ('wet','檐下水痕',.19,0,0,1,.28),
 ('ink','松烟墨与髹漆',.33,0,0,1,.27),
 ('mist','蒸气细流',.8,0,.10,.19,.0),
 ('toast','细孔焙壳',.59,0,0,1,.78)
]
MAT={v[0]:v for v in TABLE}
def fields(key,size=256):
    rng=np.random.default_rng(45860+list(MAT).index(key)*193)
    y,x=np.mgrid[0:size,0:size].astype(np.float32)/size
    def fb(m,n=None):
        # 周期性双三次值域，各八度经 Hermite 插值。
        n=n or m
        t=rng.normal(size=(n,m)).astype(np.float32)
        u=x*m;v=y*n
        i,j=u.astype(int),v.astype(int)
        a,b=u-i,v-j
        a*=a*(3-2*a);b*=b*(3-2*b)
        i1,j1=(i+1)%m,(j+1)%n
        return (t[j,i]*(1-a)+t[j,i1]*a)*(1-b)+(t[j1,i]*(1-a)+t[j1,i1]*a)*b
    def dist(u): return abs((u+.5)%1-.5)
    def line(u,w): return np.exp(-(dist(u)/w)**2)
    f=fb(5)+fb(13)*.55+fb(26)*.28+fb(61)*.22
    g=fb(76)*.45+rng.standard_normal(x.shape)*.38
    h=.2*f+.12*g
    val=.949+.02*f+.02*g
    metal=MAT[key][3]
    rough=MAT[key][2]+.04*f+.035*g
    dye=np.ones((size,size,3))
    def tint(color,mask):
        a=np.asarray(color)
        dye[:]*=1-np.clip(mask[...,None],0,1)*(1-a)
    if key in ('celadon','cloud','tile'):
        # 拉坯线、冰裂、积釉暗带。青花纹样只投在独立束口带的 UV。
        cr=np.exp(-(f/.025)**2)
        wave=np.sin(tau*(y*31+.12*f))
        h=.14*f+.017*wave-.055*cr
        val=.969+.009*wave-.049*cr+.022*f+.01*g
        tint((.77,.92,.98),np.maximum(0,-f*.18))
        if key=='cloud':
            w=tau*x
            stem=.5+.23*np.sin(w)
            vein=line(y-stem,.029)
            for k in (1,-1):
                cx=.25+.25*k
                r=np.hypot(dist(x-cx),dist(y-.5-.185*k))
                vein=np.maximum(vein,np.exp(-((r-.126)/.026)**2))
                vein+=.78*np.exp(-((dist(x-cx-.05*k)/.069)**2+(dist(y-.5-.162*k)/.045)**2))
            vein+=line(y-.07,.02)+line(y+.07,.02)
            tint((.10,.305,.46),vein*(.96+.14*f))
    elif key in ('gold','iron'):
        pat=fb(16,62) if metal>.7 else fb(21)+.2*fb(94)
        h=.31*pat+.099*g
        val=.91+.05*f+.04*pat+.028*g
        rough+=.11*pat
    elif key in ('grain','skin','toast','sear','clay'):
        p=fb(48)
        cells=np.clip((p-.9)*.89,0,1)
        h=.14*g+.24*f+.25*p
        val=.94+.028*f+.023*g
        if key=='toast':
            val-=cells*.26
            tint((.81,.47,.21),np.clip((f+.7)*.33,0,.77))
            h-=.6*cells
        if key=='sear':
            marks=line(5*y+2*x+.038*f,.064)
            tint((.46,.23,.14),marks*.53+np.maximum(0,f+.3)*.29)
            h-=marks*.24
        if key=='skin':
            tint((1,.85,.58),np.clip(f*.23,0,.52))
            val+=.033*np.sin(tau*(7*x+.25*f))+.055*cells
        if key=='clay': val+=.047*g-.12*cells
    elif key in ('leaf','meat'):
        vein=line(x-.5,.018)+line(11*y+dist(x-.5)*5+f*.04,.054)*.5
        if key=='meat':
            vein=line(5*y+dist(x-.5)*2+f*.074,.068)
            tint((1,.83,.77),.55-.5*vein)
        h=.35*vein+.067*f
        val=.86+.135*vein+.064*f+.026*g
    elif key in ('broth','syrup','water','wet'):
        rip=fb(5,29)+.44*fb(10,63)+.27*fb(23,81)
        h=.34*rip+.08*f
        val=.929+.021*rip+.022*f
        rough=.97*MAT[key][2]+.025*rip
        if key=='water':
            edge=np.exp(-((rip+f*.33)/.18)**2)
            val=.80+.068*f+.076*rip+.101*edge
            tint((.42,.80,.80),np.maximum(0,f*.3))
    elif key=='wood':
        rays=fb(5,24)
        knot=np.hypot(dist(x-.58),dist(y-.38)*2)
        a=32*y+f*.37+.25*rays+2.6*np.exp(-knot*17)
        ann=np.cos(tau*a)*.5+.5
        ann=ann**3
        h=.24*ann+.21*rays+.093*g
        val=.9-.111*ann+.056*rays+.051*f+.027*g-.35*np.exp(-knot*19)
        tint((.97,.86,.7),ann*.71)
    elif key in ('slate','stone','plaster','moss'):
        vein=np.exp(-((fb(6)+.162*fb(16)+f*.46)/.055)**2)
        grain=fb(12,59)+.62*g
        v=fb(15)
        h=.216*f+.078*grain+.074*g-.14*vein
        if key=='stone':
            h+=.36*fb(6,18)
            val=.87+.111*f+.06*grain+.072*v+.105*vein
        if key=='slate':
            val=.902+.062*f+.055*grain+.031*v+.064*vein
            rough+=f*.057
        if key=='plaster':
            tint((.86,.74,.64),np.maximum(0,f*.31))
            val=.9+.035*f+.04*grain
        if key=='moss': val=.76+.117*f+.102*g
    elif key in ('silk','paper'):
        strands=.65*np.cos(tau*x*64)*np.sin(tau*y*64)+.35*fb(12,104)
        h=.13*strands
        val=.943+.034*strands+.026*f+.015*g
        if key=='paper': val-=.13*line(4*x,.017)
    elif key=='ember':
        val=.8+.26*f+.047*g
        tint((1,.29,.13),np.maximum(0,-f))
    nx,ny=(np.roll(h,1,axis=ax)-np.roll(h,-1,axis=ax) for ax in (1,0))
    nz=np.ones_like(nx)
    vec=np.stack([nx,ny,nz],axis=-1)
    vec/=np.linalg.norm(vec,axis=2)[...,None]
    normal=np.uint8(np.clip(vec*.5+.5,0,1)*255+.5)
    rgba=np.uint8(np.clip(np.dstack([val[...,None]*dye,rough]),.046,1)*255+.5)
    return rgba,normal

def make_maps():
    directory=SRC/'masters'/'textures'
    directory.mkdir(parents=True,exist_ok=True)
    catalog={}
    with new_source(ART/'45_glaze.bin') as file:
        file.write(b'BW45MAP\n')
        for name,title,rough,metal,emit,alpha,bump in TABLE:
            res=512 if name in ('cloud','wood','slate','stone','celadon') else 256
            rgba,normal=fields(name,res)
            # 两个连续数组。引擎不用导入贴图，Blender 母件里另存无损图层。
            start=file.tell()
            raw=rgba.tobytes()+normal.tobytes()
            file.write(zlib.compress(raw,4))
            catalog[name]=[start,file.tell()-start,res,title,rough,metal,emit,alpha,bump]
    out_json(ART/'45_glaze.json',catalog,2)
    print('原创材质',len(catalog))
