"""离线求值的周期性材质场。生成无接缝的本色、切线法线和线性粗糙度。
纹理先以 16 个分离材质保存供 Blender 使用，再加护边排成引擎阵列。
"""
import struct, zlib, math
import numpy as np
from paths37 import *

N=480
G=16
rng=np.random.default_rng(371178)
y,x=np.mgrid[0:N,0:N].astype(np.float32)/N
T=np.float32(math.tau)
cos=np.cos
sin=np.sin
clip=lambda a: np.clip(a,0,1)

def rgb(c):
    return np.array(list(bytes.fromhex(c)),np.float32)/255

def noise(nx,ny=None,u=x,v=y):
    ny=ny or nx
    grid=rng.uniform(-1,1,(ny,nx)).astype('f')
    a,b=(u*nx)%nx,(v*ny)%ny
    i,j=a.astype('i'),b.astype('i')
    a,b=a-i,b-j
    a,b=a*a*(3-2*a),b*b*(3-2*b)
    i%=nx
    j%=ny
    p,q=(i+1)%nx,(j+1)%ny
    return ((1-b)*((1-a)*grid[j,i]+a*grid[j,p])+b*((1-a)*grid[q,i]+a*grid[q,p])).astype('f')

def fbm(nx,ny=None,octaves=5,fall=.55,u=x,v=y):
    return sum(noise(nx<<k,(ny or nx)<<k,u,v)*fall**k for k in range(octaves))

def png(a):
    def chunk(key,s):
        return struct.pack('>I',len(s))+key+s+struct.pack('>I',zlib.crc32(key+s))
    h,w,c=a.shape
    hdr=struct.pack('>IIBBBBB',w,h,8,2 if c==3 else 6,0,0,0)
    rows=np.zeros((h,w*c+1),'B')
    rows[:,1:]=a.reshape(h,-1)
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',hdr)+chunk(b'IDAT',zlib.compress(rows.tobytes(),6))+chunk(b'IEND',b'')

def surface(m):
    # 暗端、过渡、亮端，均以 sRGB 指定。干湿变化在引擎内处理。
    table=[
        ('331817','8b4831','d49159',.55),('351513','9c3525','da6540',.41),
        ('1c1419','4c2b24','98613f',.47),('6d3720','bf7e42','f6ca7a',.53),
        ('232d35','566268','9b9b91',.76),('24161c','683832','ba6c47',.85),
        ('775238','bd8955','ebbf78',.81),('132029','254350','55818a',.41),
        ('663614','c18a3c','ffdc83',.35),('ba3215','ff9133','ffe2a1',.7),
        ('99713e','f1cf8e','fff3d0',.75),('1d494d','62988b','c2d7aa',.22),
        ('0c2928','3f6241','a3a649',.66),('102834','20595e','5d9793',.2),
        ('102629','296062','4e9890',.6),('621828','b83328','f98045',.58)]
    c0,c1,c2,rough=table[m]
    coarse=fbm(4,octaves=5)
    fine=fbm(34,octaves=4)
    dust=noise(203)
    grain=np.zeros_like(x)
    tint=np.zeros_like(x)
    power=.24
    if m in (CEDAR,RED,EBONY,NAN):
        # 沿 U 的早材晚材，微细导管，年轮绕节与金丝。
        phase=y+.013*fbm(3,6,4)+.036*sin(T*(x+coarse*.08))+.002*fine
        knots=0
        for k in range((2,1,3,2)[m]):
            u=(x-rng.random()+.5)%1-.5
            v=(y-rng.random()+.5)%1-.5
            s=(u**2*2.5+v**2*14)**.5
            phase+=.075*np.exp(-s*8)*np.sin(v*62)
            knots+=np.exp(-s*22)*(.82+.26*cos(220*s))
        lines=(.5+.5*cos(T*(phase*27+fbm(3,12,3)*.45)))**7
        pores=(.5+.5*sin(T*(phase*142+noise(10,80))))**4
        long=fbm(4,55,3,v=phase)
        scratch=clip((noise(9,174,v=phase)-.45)*3)
        grain=long*.32-lines*.38-pores*.085-scratch*.23-knots*.9+coarse*.14+dust*.04
        if m==RED:
            # 朱漆下隐见底木，开片边缘磨亮。
            grain=grain*.53+coarse*.12+clip(fine-1.0)*.65
        power=.23
        height=.28*grain+.07*pores
        tint=sin(phase*T*13)*.014
    elif m in (SLATE,ROCK,EARTH):
        warp=fbm(4,6,5)
        bands=y+warp*.026
        cracks=clip((.025-np.abs(fbm(4,5,4,u=x+warp*.02)))*35)
        grains=fbm(43,38,3)+dust*.41
        pits=clip((grains-.9)*2)
        if m==SLATE:
            strata=noise(6,20,v=bands)*.12
            grain=coarse*.21+grains*.20+strata-cracks*.22-pits*.32
            height=grain*.56+fine*.06
            power=.55
        elif m==ROCK:
            strata=fbm(4,18,4,v=bands)+sin(T*bands*12)*.21
            grain=coarse*.26+strata*.26+fine*.13-pits*.14-cracks*.23
            height=grain+strata*.16
            power=.68
            tint=fbm(3)*.03
        else:
            gold=clip((fine+dust*.65-1.3)*3)
            grain=coarse*.17+grains*.09+gold*.42-cracks*.12
            tint=gold*.06
            height=grain*.62+fine*.06
            power=.51
    elif m in (TILE,JADE):
        glaze=fbm(4,16,4)
        lines=clip((.026-abs(coarse+fine*.05))*42)
        grain=glaze*.19+fine*.10+dust*.045-lines*.23
        height=.17*grain+glaze*.24
        tint=glaze*.014
    elif m==BRASS:
        rust=clip((coarse+fine*.3-.67)*2)
        grain=noise(11,124)*.16+dust*.09+fine*.18-rust*.69
        tint=-rust*.11
        height=grain*.3
    elif m in (LAMP,SILK,MOSS):
        warp=sin(T*140*(x+.0007*coarse))
        weft=sin(T*135*(y+.0007*coarse))
        weave=warp*.054+weft*.061+weft*warp*.057
        wave=.5+.5*sin(T*(x*8+sin(T*y*6)*.48))
        grain=weave+fine*.058+coarse*.13+wave**9*.19
        height=grain*.47
        power=.65
    elif m==RICE:
        kernels=clip((fbm(37,67,2)+.6)*.8)
        grain=kernels*.51+coarse*.14-.21+fine*.09
        height=kernels*.5
        power=.73
    elif m==FERN:
        mid=abs((x+.5)%1-.5)
        grain=(.5+.5*sin(T*(y*16-mid*5+coarse*.06)))**7*.29+fine*.12+coarse*.17+np.exp(-mid*80)*.51
        height=grain*.60
        power=.43
    else:
        waves=fbm(6,13,5)+.36*sin(T*(y*9+coarse))
        grain=waves*.17+fine*.054
        height=waves*.57
        power=.72
    f=clip(grain)[...,None]
    d=clip(-grain)[...,None]
    col=rgb(c1)*(1-f-d)+rgb(c2)*f+rgb(c0)*d+tint[...,None]*np.array([1,.05,-.45])
    dx=(np.roll(height,1,1)-np.roll(height,-1,1))*power
    dy=(np.roll(height,-1,0)-np.roll(height,1,0))*power
    norm=1/np.sqrt(dx*dx+dy*dy+1)
    # RG 法线 XY，B 线性粗糙度，A 预留高度场。
    micro=np.stack([dx*norm*.5+.5,dy*norm*.5+.5,clip(rough-fine*.069-dust*.022),clip(height*.48+.5)],axis=2)
    as_byte=lambda a: np.uint8(np.rint(clip(a)*255))
    normal=np.stack([dx*norm*.5+.5,dy*norm*.5+.5,norm*.5+.5],axis=2)
    return as_byte(col),as_byte(micro),as_byte(normal)

if __name__=='__main__':
    size=4*(N+2*G)
    atlases=[np.empty((size,size,k),'B') for k in [3,4]]
    for m,name in enumerate(MATS):
        a,b,n=surface(m)
        print(f'{m+1:02} {name}  均值 {a.mean((0,1)).round(1)}  粗糙度 {b[:,:,2].mean()/255:.3f}',flush=True)
        for key,arr in [('color',a),('normal',n),('roughness',b[:,:,[2,2,2]])]:
            (TEX/f'37_{m:02}_{key}.png').write_bytes(png(arr))
        for atlas,arr in zip(atlases,(a,b)):
            i,j=(m//4)*(N+2*G),(m%4)*(N+2*G)
            atlas[i:i+N+G*2,j:j+N+G*2]=np.pad(arr,((G,G),(G,G),(0,0)),mode='wrap')
    for key,arr in zip(('color','micro'),atlases):
        (DATA/f'37_{key}.tex37').write_bytes(png(arr))
    write_json(SRC/'masters'/'37_materials.json',dict(side=N,guard=G,names=MATS,channels='sRGB / linear: XY roughness height'))
