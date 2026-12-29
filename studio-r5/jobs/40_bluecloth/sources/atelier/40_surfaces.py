"""可重算的无缝材质场。四通道依次是漫反射强度、U/V 坡度、局部着色权重。
这些是着色器数据，不含灯光。数值噪声各层首尾循环，不需要烘焙。
"""
from pathlib import Path
import json
import numpy as np

BASE = Path(__file__).resolve().parents[2]
OUTPUT = BASE / ".local" / "40_matdata"
OUTPUT.mkdir(parents=True, exist_ok=True)
PI = np.pi
def clip(q): return np.clip(q, 0., 1.)
def crown(q):
    v = clip(q)
    return v*v*(3.-2.*v)
def cells(a): return np.minimum(a%1., 1.-a%1.)
def field(nx,ny):
    s = rng.normal(0,.53,(ny,nx))
    x,y = u*nx,v*ny
    X,Y = x.astype(int)%nx,y.astype(int)%ny
    tx,ty = crown(x%1.),crown(y%1.)
    top = s[Y,X]*(1.-tx)+s[Y,(X+1)%nx]*tx
    bottom = s[(Y+1)%ny,X]*(1.-tx)+s[(Y+1)%ny,(X+1)%nx]*tx
    return top*(1.-ty)+bottom*ty

def emit(tag,albedo,height,mask,strength=1.):
    hx=(np.roll(height,1,1)-np.roll(height,-1,1))*strength
    hy=(np.roll(height,1,0)-np.roll(height,-1,0))*strength
    norm=1./np.sqrt(1.+hx*hx+hy*hy)
    packed=np.stack((clip(albedo),.5+.5*hx*norm,.5+.5*hy*norm,clip(mask+0.*u)),axis=2)
    block=(packed*255.+.5).astype('uint8').tobytes()
    filename='40_'+tag+'.field'
    (OUTPUT/filename).write_bytes(block)
    manifest[tag]=dict(width=size,height=size,file=filename,bytes=len(block),
                       range=[int(np.min(packed[:,:,0])*255),int(np.max(packed[:,:,0])*255)])
    print('材质场',tag,size,len(block),manifest[tag]['range'])

manifest={}
def start(n,seed):
    global u,v,size,rng,grit,thin,pit,stain
    size=n
    rng=np.random.default_rng(seed)
    v,u=(np.mgrid[:n,:n]+.5)/n
    grit=rng.standard_normal((n,n))
    thin=field(n//6,n//6)
    pit=field(n//15,n//15)
    stain=field(5,5)

def pavement(kind,n,ncol,nrow,seed):
    start(n,seed)
    a,b=field(38,35),field(40,32)
    x=u+(.0044*a+.0028*thin+.002*stain+.0011*grit)
    y=v+(.0035*b+.0021*thin+.002*pit+.0008*grit)
    yy=y*nrow
    row=np.floor(yy).astype(int)%nrow
    offsets=rng.uniform(.07,.32,nrow)+np.arange(nrow)%2*.5
    xx=x*ncol+offsets[row]
    col=np.floor(xx).astype(int)%ncol
    tint=rng.uniform(-.102,.095,(nrow,ncol))[row,col]
    seam=np.minimum(cells(xx)/ncol,cells(yy)/nrow)
    chips=clip(pit*.3+thin*.17+.065*grit)
    w=.0028+chips*.005
    bevel=crown((seam-w)/.0078)
    joint=crown((seam-w*.5)/.0043)
    scratches=clip(.8-abs(np.sin((u*3+v*5+.26*stain+.03*thin)*PI)) * 21.) * clip(pit+stain)
    core=.764+.053*thin+.096*pit+.086*stain+.038*grit+tint
    face=core*(.74+.26*bevel)+.14*(joint-bevel)
    albedo=(.24+.07*grit+.07*pit)*(1.-joint)+joint*face-scratches*.22
    height=bevel*.78+.045*thin+.06*pit+.014*grit+.21*tint-.25*scratches
    lichen=clip(stain*.55+pit*.34+thin*.27+.05*grit+.55*(1.-bevel)-.16)
    emit(kind,albedo,height,lichen,.86)

pavement("slate",512,4,8,403)
pavement("rockwork",384,3,5,412)
start(384,442)
warp=field(9,8)*.045+field(19,4)*.023+pit*.007
planks=(u*6+warp*.18)
dy=field(66,4)+.54*field(43,2)
ring=np.sin((u+warp*.27)*PI*92+.8*dy)
grain=np.sin(PI*222*(u+warp*.21)+dy)
knot=0
for xx,yy in ((.24,.14),(.65,.26),(.9,.72),(.39,.67)):
    radius=np.sqrt(((u-xx)*1.15)**2+((v-yy)*.48)**2)
    knot=knot+np.exp(-(radius/.046)**2)*np.cos(radius*342.)
lath=crown((cells(planks)-.007)/.034)
fibre=.083*ring+.042*grain+.097*dy+.035*thin+.026*grit+.11*knot
emit("timber",.758+fibre,.26*fibre+.04*ring+.045*grain+.07*knot,clip(stain*.53+dy*.38+.21))
emit("boards",(.797+fibre)*(.38+.62*lath),.45*fibre+.67*lath+.027*grain,clip(.27+.4*dy+.3*stain+.49*(1.-lath)))
start(384,447)
warp=field(5,6)*.084+pit*.036+.005*thin
streak=np.cos(PI*(6*u+12*v+warp*8.))
strata=np.abs(np.sin(PI*(8*v+u*3.+.61*stain+.13*pit+.034*thin)))
cleft=crown((strata-.024)/.105)
grain=field(87,57)
vein=clip(1.-np.abs(.91*stain+.33*pit+.083*thin)*21.)
rock=.70+.08*streak+.135*stain+.102*pit+.052*thin+.049*grain+.034*grit
emit("gneiss",rock*(.79+.21*cleft)+vein*.1,.23*cleft+.34*stain+.25*pit+.09*thin+.04*grain+.025*grit,clip(.11+.7*stain-.13*streak+.2*thin),1.3)
start(256,476)
warp=np.sin(2*PI*(u*64.+.063*field(5,10)))
weft=np.sin(2*PI*(v*64.+.065*field(9,5)))
stitch=np.cos(PI*(np.floor(u*64)+np.floor(v*64)))
silk=np.where(stitch>0,warp,weft)*.071+.037*weft+.026*warp+.014*grit
damask=clip(1.-abs(np.sin(4*PI*u)+np.cos(6*PI*v)) * 5.)*.4
emit("weave",.84+silk+.03*stain+.015*thin+.055*damask,.83*silk+.08*damask,.25*damask+clip(.2*stain+.09),1.04)
# 错行水纹与六瓣染花，印染掩码按器物本身的 UV 走向铺开。
yy=v*3.
t=2*PI*u*4
lobes=0.
for shift in (0.,.5):
    phase=yy-shift
    xx=(u*4.+shift+.5)%1.-.5
    zz=(phase+.5)%1.-.5
    angle=np.arctan2(zz,xx)
    r=np.hypot(xx,zz)
    edge=.175+.052*np.cos(6.*angle)
    petals=clip(1.-np.abs(r-edge)*44.)
    seeds=clip(1.-np.abs(r-.058)*51.)
    lobes=np.maximum(lobes,petals+seeds+.27*clip(1.-np.abs(r-.32)*55.))
frieze=clip(1.-np.abs(np.sin(v*PI*6.+.57*np.cos(t)))*14.)*.35
emit("batik",.82+silk+.04*stain+.04*lobes,.59*silk+.084*lobes,clip(lobes+frieze+.07*thin))
start(256,481)
surface=field(73,71)
sand=.035*grit+.056*thin+.043*pit+.07*stain
filaments=clip(1.-np.abs(stain+.25*pit+.035*thin)*44.)
glaze=.017*np.sin(2*PI*37*v+pit*.5)+.04*pit
emit("clay",.85+.55*sand+glaze-.047*filaments,.22*sand+.21*glaze-.021*filaments,clip(.42*stain+.3*pit+.24*surface))
emit("lime",.812+sand+.03*surface,.54*sand+.08*surface,clip(.17+stain*.42+.3*thin))
patina=clip(stain*.53+pit*.31+surface*.23+.11*grit)
emit("metal",.835+sand-.15*patina,.12*sand+.05*patina,patina)
start(256,484)
curl=np.cos(PI*2*(u*8+.008*pit))
row=crown(cells(v*6)*24.)
emit("tiles",(.77+.115*curl+.05*stain+.043*pit+.034*grit)*(.47+.53*row),.51*curl+.33*row+.036*thin,clip(.24*stain+.2*pit+.03*grit+.4*(1.-row)))
flow=np.sin(2*PI*(v*12+u*2+.61*stain+.21*pit))
emit("ripple",.76+.133*flow+.042*thin,.24*flow+.19*pit+.064*thin,clip(.22+.21*stain+.32*flow))
midrib=clip(1.-abs(u-.5)*78)
branch=clip(1.-np.abs(np.sin((v*17.-abs(u-.5)*5.8)*PI))*6.)
emit("leaf",.72+.12*stain+.067*thin+.037*grit+.12*branch,.02*thin+.12*midrib+.05*branch,clip(.23+midrib+.27*branch+.18*stain))
emit("paper",.862+.04*thin+.019*grit+.029*field(45,3),.021*thin+.008*grit,clip(.21*pit+.15*stain))
(OUTPUT/'40_fields.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf8')
