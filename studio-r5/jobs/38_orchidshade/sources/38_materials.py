"""生成材质的周期场和形态遮罩。原件可改规律、样本点和随机种子再算。
RGB 为 sRGB 底色，法线以切线空间编码。没有把示意画面或拍屏图烘进材质。
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/"project/districts/glass_deep/38_orchidshade/tile"
OUT.mkdir(exist_ok=True)
N=512
rng=np.random.default_rng(380117)
y,x=np.mgrid[:N,:N].astype('f')/N
tau=np.pi*2

def field(nx,ny=None,dx=0.,dy=0.):
    ny=ny or nx
    node=rng.normal(0,1,(ny,nx)).astype('f')
    u=(x+dx)*nx
    v=(y+dy)*ny
    a,b=np.floor(u).astype('i'),np.floor(v).astype('i')
    u-=a;v-=b
    u*=u*(3-2*u);v*=v*(3-2*v)
    return ((1-v)*((1-u)*node[b%ny,a%nx]+u*node[b%ny,(a+1)%nx])
            +v*((1-u)*node[(b+1)%ny,a%nx]+u*node[(b+1)%ny,(a+1)%nx]))

def noise(n,l=5,ratio=.55,aspect=1):
    return sum(field(n<<i,max(1,int(aspect*(n<<i))))*ratio**i for i in range(l))

def paint(v,low,high):
    return np.asarray(low)+np.clip(v[...,None],0,1)*(np.asarray(high)-np.asarray(low))

def save(label,base,height,strength=1.0):
    def encode(name,arr):
        Image.fromarray(np.clip(arr,0,255).astype('uint8')).save(OUT/("38_"+name+".png"),compress_level=6)
    encode(label,base)
    cx=(np.roll(height,1,1)-np.roll(height,-1,1))*strength
    cy=(np.roll(height,-1,0)-np.roll(height,1,0))*strength
    vec=np.stack((cx,cy,np.ones_like(cx)),axis=-1)
    encode(label+"_n",127.5+127.5*vec/np.linalg.norm(vec,axis=2)[...,None])

grit=rng.normal(0,1,(N,N)).astype('f')
def timber():
    warp=field(5,2)*.02+field(23,4)*.004
    knots=np.zeros_like(x)
    for u,v,a,b in [(.28,.47,.04,.078),(.81,.68,.025,.05),(.55,.13,.021,.048)]:
        d=np.hypot((x-u)/a,(y-v)/b)
        warp+=(x-u)*np.exp(-.47*d)*1.6
        knots+=np.exp(-.65*d)*np.cos(19*d)*.21-np.exp(-2*d)*.44
    grain=np.sin(tau*(x+warp)*23+field(21,2))
    grain2=field(148,6,warp)*.085+field(91,19,warp)*.06
    line=np.maximum(0,grain-.61)**2
    timber=.63+field(17,1,warp)*.065+grain2+knots-line+grit*.021
    save("cedar",paint(timber,(56,24,18),(223,156,86)),timber,.64)
    warp=.042*field(3,3)+.011*field(12,9)+.003*field(26,21)
    rip=field(25,5,warp)+field(53,14,warp)*.52
    split=np.clip(1.98*(.3-abs(rip)),0,.48)
    h=.53+.18*noise(9,4,.59,.29)+.14*field(80,14,warp)-split+.047*grit
    moss=np.maximum(noise(6,5)*.36-.4,0)
    save("bark",paint(h,(37,22,23),(179,133,89))+moss[...,None]*[-20,35,11],h,.97)

def masonry():
    cloud=noise(4,6)
    veins=noise(11,5,.6,.33)
    fracture=np.clip((.091-abs(veins))*1.8,0,1)
    mica=field(131,101)*.059+grit*.047
    h=.55+cloud*.134+veins*.072-fracture+mica
    save("gneiss",paint(h,(36,46,55),(188,185,157))+np.maximum(0,noise(4,5)-.6)[...,None]*[15,1,-8],h,.85)
    h=.54+.097*noise(2,7)+.045*field(59,62)+.05*grit
    wash=np.maximum(.0,field(36,3)-.9)*.036
    save("lime",paint(h-wash,(127,100,77),(241,225,179)),h,.83)
    h=.5+.09*noise(6,5,.57,1.8)+.02*grit
    save("glaze",paint(h,(22,42,57),(114,157,152)),h,.47)
    root=noise(3,6)
    pebble=field(58,78,.008*field(18))+.58*field(116)
    h=.48+.17*root+.094*pebble+.052*grit
    save("loam",paint(h,(46,34,31),(158,128,83))+np.maximum(0,noise(5,4))[...,None]*[-13,10,-3],h,1.18)
    fine=noise(32,4,.72)
    h=.59+root*.14+fine*.12+grit*.06
    save("moss",paint(h,(21,48,39),(151,168,79)),h,1.05)
    # 条石有偏移灰缝、凿痕和四角损耗，路面按弧长展开。
    v=y*6+.018*field(10,9)+.009*field(42)
    row=np.floor(v).astype('i')
    u=x*4+np.take([.08,.55,.23,.83,.36,.73],row%6)+.023*noise(7,4)
    j=np.floor(u).astype('i')
    d=np.minimum(np.abs(u-j-.5)*-1+.5,(.5-abs(v-row-.5))*.71)
    blend=np.clip((d-.011+mica*.058)*24,0,1)
    lightness=rng.uniform(-.09,.09,(6,4))[row%6,j%4]
    h=.43*blend+.054*cloud+.48*mica+.021*veins
    grout=paint(.34+noise(8,4)*.16,(31,45,37),(128,119,73))
    base=paint(.41+lightness+mica+cloud*.11+veins*.028,(87,82,73),(216,204,168))
    save("flagstone",grout+(base-grout)*blend[...,None],h,.82)

def veins():
    # 参照 CC0 小树叶簇漫反射图里的椭圆叶，中脉以 9 个手调控制点表示，成对侧脉按叶长归一化。
    # 自行重绘网脉和细胞层，纹理顺叶片横向收缩，由网格给出真实边沿。
    mid=np.interp(y,[0,.14,.28,.39,.50,.63,.76,.88,1],[.50,.495,.491,.50,.512,.519,.517,.502,.50])
    r=x-mid
    ridge=np.exp(-np.square(r/(.004+.008*(1-y))))
    branches=np.zeros_like(y)
    for sign,pairs in [(-1,[(.061,.217),(.138,.313),(.226,.413),(.32,.504),(.427,.606),(.518,.689),(.606,.769),(.715,.833),(.811,.912),(.901,.961)]),
                       (1,[(.075,.204),(.166,.302),(.251,.425),(.350,.533),(.406,.598),(.504,.704),(.633,.786),(.746,.875),(.844,.919),(.902,.968)])]:
        t=np.clip(sign*r*2,0,1)
        for start,end in pairs:
            line=start+(end-start)*(t*.78+.22*t*t)+.004*np.sin(t*10+13*start)
            s=(y-line+.0015*field(12)) / (.0017+.0021*(1-t))
            branches+=(sign*r>0)*np.exp(-np.square(s))*(1-t*.53)
    lattice=(.045-np.minimum(abs(field(27,42,.002*field(32))),.045))*1.25
    stipple=noise(20,4,.61)
    speck=np.clip(field(43,58)-1.8,0,1)*np.clip(noise(4,5),0,1)
    color=.57+.07*noise(3,5)+.06*stipple+.024*grit-.17*abs(r)+.3*ridge+.18*branches+lattice
    base=paint(color,(27,67,45),(189,212,90))+speck[...,None]*[40,-47,-14]
    h=.09*stipple+.035*grit+.32*ridge+.22*branches+lattice
    save("leaf",base,h,.86)
    v=noise(5,5)*.048+grit*.026
    lenticels=np.clip((field(88,105)-1.95)*1.5,0,1)
    bloom=np.maximum(0,noise(5,5)*.13)
    save("skin",paint(.65+v+.2*lenticels,(169,120,84),(255,254,237))+bloom[...,None]*[5,25,35],.06*lenticels+v,.75)
    silk=np.cos(tau*(x*9+.015*field(9,5)))
    save("petal",paint(.48+.41*y+.067*silk+v,(247,122,121),(255,255,246)),silk*.17+v,.42)

def craft():
    weave=np.sin(tau*x*81)*np.cos(tau*y*81)+np.cos(tau*x*15)*.14
    h=.51+.16*weave+.045*grit+.068*noise(3)
    save("linen",paint(h,(137,126,100),(255,244,194)),h,.51)
    pit=noise(6,5,.7)
    h=.46+pit*.13+grit*.03
    save("alloy",paint(h,(77,47,36),(250,206,117))+np.maximum(0,-pit-.28)[...,None]*[-14,18,20],h,.62)
    ripple=.31*field(7,19)+.09*field(11,47)+.04*field(8,106)
    save("brook",paint(.48+ripple*.55,(49,111,109),(154,218,176)),ripple,1.02)

if __name__=='__main__':
    timber();masonry();veins();craft()
    print("已写入周期材质",len(list(OUT.glob("38_*.png")))//2,"组，每组含颜色与法线")
