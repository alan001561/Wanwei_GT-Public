"""按米制工艺参数采样循环的基色、切线法线和粗糙度，运行时保留边缘护带。"""
from cedar_mesh import *
N=320;PAD=8
Y,U=np.mgrid[:N,:N]/N
rng=np.random.default_rng(4141)

def png(data):
    h,w,n=data.shape
    def packet(k,v):return struct.pack('>I',len(v))+k+v+struct.pack('>I',zlib.crc32(k+v)&0xffffffff)
    return b'\x89PNG\r\n\x1a\n'+packet(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2 if n==3 else 6,0,0,0))+packet(b'IDAT',zlib.compress(b''.join(b'\0'+r.tobytes() for r in data),6))+packet(b'IEND',b'')

def noise(w,h=None):
    h=h or w;f=rng.normal(size=(h,w));a=U*w;b=Y*h;x=a.astype(int);y=b.astype(int);a-=x;b-=y;a=a*a*(3-2*a);b=b*b*(3-2*b)
    return (f[y,x]*(1-a)+f[y,(x+1)%w]*a)*(1-b)+(f[(y+1)%h,x]*(1-a)+f[(y+1)%h,(x+1)%w]*a)*b

def clip(x):return np.clip(x,0,1)
def byte(x):return np.round(clip(x)*255).astype('uint8')
def sample(i,mat):
    name,title,srgb,rough,density,kind=mat
    base=np.array([int(srgb[k:k+2],16) for k in (0,2,4)])/255.
    col=np.ones((N,N,3))*base; low=noise(5);mid=noise(18);fine=noise(79);dust=noise(N);wear=noise(4,7)*.4+noise(20)*.35+fine*.25
    v=1+low*.045+mid*.043+fine*.032+dust*.027; height=fine*.17+dust*.065+mid*.32
    veins=np.sin(tau*(Y*7+U*2)+noise(4)*1.8+mid*.35+fine*.11)
    pit=clip((noise(95)-1.42)*2.0)*clip((low+mid)*.7+.6);v-=pit*.21;height-=pit*.96
    if kind in ('stone','slate','strata','moss','gravel','bricks','paving'):
        seam=clip((veins-.87)*9);v+=seam*.055; height+=.13*seam
        iron=clip((low*.56+wear-.55)*1.3);col[:,:,2]*=1-.08*iron
        if kind in ('paving','bricks'):
            rows=6 if kind=='paving' else 8;cx=4 if kind=='paving' else 3
            t=(Y+.0025*mid+.001*fine)*rows;iy=np.floor(t);s=(U+.004*mid+.0014*fine)*cx+iy*.5;ix=np.floor(s)
            line=np.minimum((.5-abs(s%1-.5))/cx,(.5-abs(t%1-.5))/rows);edge=clip((line-.0028)*170)
            tone=rng.uniform(.82,1.05,(rows,cx))[iy.astype(int)%rows,ix.astype(int)%cx]
            v*=tone*(.47+.53*edge);height+=edge*2.65
            rind=clip(1-abs(line-.012)*235);v+=rind*.075
            if kind=='paving':
                polish=clip((wear+.45)*.65);rough=rough-.12*polish;v+=polish*.048
        if kind in ('slate','strata'):
            r=noise(4,36)+noise(5,75)*.34;v+=r*.075;height+=.55*r
            if kind=='strata':
                cracks=clip((abs(noise(4,17)+mid*.14+fine*.09)-1.22)*1.65);height-=cracks*2.5;v-=cracks*.16
        if kind in ('moss','gravel'):
            gravel=clip((noise(53)+.03)*1.4);height+=gravel*.91;v+=gravel*.11+wear*.07
    elif kind=='tiles':
        s=U*7+fine*.006;t=Y*4+mid*.007
        ridge=(.5+.5*np.cos(s*tau))**4;edge=clip((t%1)*24)*clip((1-t%1)*52)
        height+=ridge*3.35+edge*2.7-(t%1)*1.1;v*=.77+.17*ridge+.2*edge-.15*clip((.15-t%1)*7)
    elif kind in ('cloth','inlay'):
        x=U*tau*85;y=Y*tau*72;weave=(np.cos(x)*np.sin(y*.5)+np.cos(y)*np.sin(x*.5));height=height*.23+.26*weave;v=1+.33*(v-1)+weave*.066
        if kind=='inlay':
            s=(U*3)%1;t=Y%1
            shape=np.minimum(abs(t-.24-.066*np.cos(s*tau)),abs(t-.76+.066*np.cos(s*tau)))
            motif=(abs(t-.5)<.095)|(shape<.038)|(abs(t-.5)>.432)
            rhomb=(abs(s-.5)+abs(t-.5)*1.7<.34)&(abs(s-.5)+abs(t-.5)*1.7>.21)
            col[motif]=[.12,.32,.30];col[rhomb]=[.91,.78,.54];height+=np.where(motif,.6,0)
    elif kind in ('grain','bark'):
        x=U*tau*18+low*3+noise(15,3)*1.6+mid*.42
        grain=np.cos(x)+.55*np.cos(x*2)+.36*np.cos(x*4)+noise(90,7)*.7
        v+=grain*.078;height+=grain*(.24 if kind=='grain' else .72)
    elif kind in ('ceramic','metal','light','water'):
        v=1+(v-1)*.53;height*=.15
        if kind=='water':height=np.sin(tau*(Y*8+U*3)+low+mid*.16)*.87+noise(17,51)*.45;v+=height*.08
        if kind=='metal':col-=clip(wear-.6)[:,:,None]*[.21,.1,.09]
        if kind=='ceramic':height+=noise(3,87)*.05;v+=.024*veins
    elif kind=='leaf':
        t=np.abs(U-.5);vein=clip(1-t*76)+clip((np.cos((Y*12-t*6)*tau)-.88)*8)*.47;v+=vein*.19+(Y-.5)*.19;height=vein*.36+noise(24)*.05
    elif kind=='bread':
        toast=clip((wear-.13)*1.35);v+=.09*low-toast*.18;col[:,:,2]*=1-.39*toast;height+=noise(37)*.52
    grad=lambda ax:(np.roll(height,1,ax)-np.roll(height,-1,ax))*.5
    n=np.stack((grad(1),-grad(0),np.ones_like(U)*1.65),2);n/=np.linalg.norm(n,axis=2,keepdims=True)
    return byte(col*v[:,:,None]),byte(np.dstack((n*.5+.5,rough+mid*.038+fine*.03)))

def main():
    w=(N+PAD*2)*5;atlas=[np.zeros((w,w,n),'uint8') for n in (3,4)]
    for i,m in enumerate(MATS):
        tiles=sample(i,m); x=i%5*(N+2*PAD);y=i//5*(N+2*PAD)
        for a,t,kind in zip(atlas,tiles,['base','nrm']):
            write_asset(SRC/'surfaces'/f'41_{m[0]}_{kind}.png',png(t)); a[y:y+N+2*PAD,x:x+N+2*PAD]=np.pad(t,((PAD,PAD),(PAD,PAD),(0,0)),mode='wrap')
    for a,slot in zip(atlas,['earth','relief']):
        write_asset(LIB/f'41_{slot}.p41',png(a))
    dump(SRC/'surfaces/41_工艺.json',dict(tile=N,padding=PAD,names=MATS,notes='base 使用 sRGB。nrm 使用线性数据，RGB 为切线空间法线，Alpha 为粗糙度。运行图库为保留循环边的 PNG 字节流。'))
    print('已采样',len(MATS),'种表面，每种',N,'×',N,'运行图集边长',w)
if __name__=='__main__':main()
