"""北庭的周期材质场。手写频率和剖面，只计算数值，无外部照片、光照烘焙或网络依赖。"""
import json
from pathlib import Path
import struct
import zlib
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
MOD = ROOT / "project/districts/glass_deep/44_mirrorcourt"
OUT = MOD / "library"
SRC = Path(__file__).resolve().parent / "maps"
def require_working_files(*paths):
    if ROOT.parent.name == "handoff" or (ROOT/"ready.json").exists():
        raise RuntimeError("固定版本只读，请在独立工作副本内生成")
    for p in paths:
        if not p.resolve().is_relative_to(ROOT) or p.is_symlink() or (p.exists() and p.stat().st_nlink != 1):
            raise RuntimeError("目标已交付或不是独立工作文件 "+p.name)
# 索引，名称，单元米制宽高，粗糙度，金属度，细纹幅度
FIELDS = [
    ("slate", "水磨黛石", 1.4, 1.4, .77, 0, 1.2),
    ("wood", "梓木顺纹", 1.8, .68, .49, 0, .65),
    ("wall", "稻灰粉墙", 2.4, 2.4, .86, 0, .48),
    ("tile", "小青瓦", .8, .8, .47, 0, .8),
    ("brass", "錾铜鎏金", .42, .42, .34, .67, .26),
    ("silk", "绢灯织纹", .5, .5, .69, 0, .45),
    ("celadon", "影青开片", .54, .54, .246, .06, .36),
    ("leaf", "叶脉", .72, .72, .59, 0, .64),
    ("pastry", "米糕细屑", .22, .22, .83, 0, .8),
    ("basalt", "凝灰层岩", 5.2, 3.2, .86, 0, 2.55),
    ("road", "错缝青石板", 2.88, 1.72, .78, 0, 1.62),
    ("moss", "石衣碎苔", .62, .62, .89, 0, 1.1),
    ("earth", "溪砂砾滩", 1.25, 1.25, .84, 0, 1.34),
    ("shell", "螺钿花丝", .32, .32, .31, .22, .32),
    ("shade", "暖灯纱芯", .7, .7, .63, 0, .34),
    ("bark", "斜生老梅皮", 1.1, 1.7, .89, 0, 1.25),
]
S, B = 256, 8
T = S + B * 2
y, x = (np.indices((S, S)) + .5) / S
tau = np.pi * 2
def png(data):
    h, w, c = data.shape
    def chunk(k, v):
        return struct.pack(">I",len(v)) + k + v + struct.pack(">I",zlib.crc32(k+v))
    return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w,h,8,{3:2,4:6}[c],0,0,0)) +
            chunk(b'IDAT', zlib.compress(b''.join(b'\x00'+r.tobytes() for r in data), 6)) + chunk(b'IEND',b''))
def mix(a,b,f):
    return a+(b-a)*f
def sat(t):
    return np.clip(t,0,1)
def smooth(t):
    return t*t*(3-2*t)
def ridge(t):
    return 1-np.abs(t)
def line(t,w):
    return sat(1-np.abs(t)/w)**2
def cell(t):
    return np.abs((t+.5)%1-.5)
def build(i):
    rng = np.random.default_rng(440412+i*19)
    def noise(n, m=None, u=x, v=y):
        if m is None: m=n
        p = rng.uniform(-1,1,(m,n))
        a, b = (u*n)%n,(v*m)%m
        l,r = np.floor(a).astype(int), np.floor(b).astype(int)
        fx,fy = smooth(a-l), smooth(b-r)
        return mix(mix(p[r,l],p[r,(l+1)%n],fx),mix(p[(r+1)%m,l],p[(r+1)%m,(l+1)%n],fx),fy)
    def vor(n, u=x,v=y):
        pts = rng.uniform(.15,.85,(n,n,2))
        ax, ay = np.floor(u*n).astype(int),np.floor(v*n).astype(int)
        d1,d2 = 9+0*x,9+0*x
        for ox in (-1,0,1):
            for oy in (-1,0,1):
                e,f = pts[(ay+oy)%n,(ax+ox)%n].transpose(2,0,1)
                d = (ox+ax+e-u*n)**2 + (oy+ay+f-v*n)**2
                d2 = np.minimum(d2,np.maximum(d1,d))
                d1 = np.minimum(d1,d)
        return np.sqrt(d1),np.sqrt(d2)-np.sqrt(d1)
    slow = noise(3)*.55+noise(7)*.28+noise(14)*.17
    mid = noise(18)*.55+noise(33)*.3+noise(75)*.15
    grit = rng.normal(0,.32,(S,S))
    a=slow*.22 + mid*.14 + grit*.08
    h=slow*.25+mid*.13+grit*.06
    color=np.dstack((1+slow*.044,1+mid*.024,1-slow*.044))
    if i in (0,3):
        stripe=y*4+x*3+slow*1.4+mid*.16
        vein=line(cell(stripe),.093)*sat(.45+noise(8))
        a+=vein*.12-(grit>.53)*.094
        h+=vein*.11
        if i==3:
            a+=noise(16,3)*.18
    elif i==1:
        knot=np.exp(-((x-.46)**2*94+(y-.54)**2*540))
        f=y+.024*slow+.08*knot
        rings=np.sin(tau*(f*14+.3*noise(5,22,x,f)))
        whiskers=noise(5,116,x,f)+.4*noise(16,71,x,f)
        a=slow*.126+rings*.06+whiskers*.15-.28*knot+grit*.04
        h=rings*.034+whiskers*.12+grit*.03
        color[:,:,2]-=sat(-whiskers)*.115
    elif i==2:
        fleck=noise(25,78)
        h=mid*.18+grit*.065+fleck*.036
        a=a*.5+line(fleck-.82,.1)*.12
    elif i==4:
        a=a*.54+noise(3,121)*.054+noise(86,7)*.04
        h=h*.38
    elif i in (5,14):
        weft = np.sin(tau*x*52)*np.sin(tau*y*42)
        damask = np.cos(tau*x*2)+np.cos(tau*y*2)+.37*np.cos(tau*4*(x+y))
        a=a*.42+weft*.1+line(damask,.25)*.11
        h=h*.3+weft*.2
    elif i==6:
        d,g=vor(9,x+.009*mid,y+.009*slow)
        a=a*.43-line(g,.063)*.26
        h=h*.3-line(g,.076)*.14
    elif i==7:
        v=cell(x)
        veins=line(v,.024)+.53*line(cell(8*(y-v*.65+.03*np.sin(x*tau)+slow*.022)),.128)
        a=a*.62+veins*.22-v*.12
        h=h*.53+veins*.27
    elif i==8:
        d,g=vor(24)
        a=.36*a+.14*grit-line(d,.26)*.18
        h=grit*.19-line(d,.36)*.38
    elif i==9:
        f = y*7+x+slow*.78+noise(14,25)*.063
        d,g=vor(4,x+mid*.035,y+slow*.08)
        s=np.sin(f*tau)
        a+=s*.08-line(g,.107)*.29-line(cell(f),.14)*.18
        h=s*.13+h-line(g,.16)*.47-line(cell(f),.22)*.15
    elif i==10:
        v = 4*y+mid*.023+grit*.004
        u = 3*x+np.floor(v)*.5+mid*.017
        joint=np.minimum(cell(u)*.96,cell(v)*.43)
        l=sat((.017-joint)/.014)
        wear=sat((.058-joint)/.047)*sat(mid+slow+.23)
        tone=rng.uniform(-.09,.09,(4,3))[np.floor(v).astype(int)%4,np.floor(u).astype(int)%3]
        a=a*.84 + tone-.55*l-wear*.215+line(joint-.019,.007)*.07
        h=h*.72 - l*.65-wear*.23
        color[:,:,0]-=wear*.11
    elif i==11:
        a+=grit*.14
        h+=noise(59)*.24+grit*.13
        color[:,:,2]-=slow*.22
    elif i==12:
        d,g=vor(21)
        a+=noise(57)*.13-line(g,.23)*.11
        h+=.17*(1-d)-line(g,.32)*.22
    elif i==13:
        shell=np.sin(tau*(y*9+slow*4+x*2))
        h=h*.33
        a=a*.41
        color[:,:,1]+=shell*.12
        color[:,:,2]-=shell*.13
    elif i==15:
        linework=noise(21,4,x+slow*.105,y)
        h+=linework*.34
        a+=linework*.23
    r,m,k=FIELDS[i][4:]
    dx=(np.roll(h,1,1)-np.roll(h,-1,1))*k
    dy=(np.roll(h,1,0)-np.roll(h,-1,0))*k
    div=1/np.sqrt(dx**2+dy**2+1)
    base=sat(color*(.79+.71*a)[:,:,None])
    # 色场按中性 0.79 调制，法线图绿轴采用 Blender/Godot 正 Y。
    detail=np.dstack((.5+.5*dx*div,.5+.5*dy*div,sat(r+mid*.088-h*.072),0*x+m))
    norm=np.dstack((.5+.5*dx*div,.5+.5*dy*div,.5+.5*div))
    return [(sat(v)*255+.5).astype('uint8') for v in (base,detail,norm)]
def main():
    require_working_files(OUT/'44_fields.m44', SRC/'44_fields.json',
                          *(SRC/f'44_{field[0]}_{k}.png' for field in FIELDS for k in ('base','nrm','rm')))
    OUT.mkdir(parents=True,exist_ok=True)
    SRC.mkdir(exist_ok=True)
    atlases=[np.zeros((T*4,T*4,n),dtype='uint8') for n in (3,4)]
    for i,f in enumerate(FIELDS):
        base,detail,norm=build(i)
        for j,img in enumerate((base,detail)):
            atlases[j][(i//4)*T:(i//4+1)*T,(i%4)*T:(i%4+1)*T]=np.pad(img,((B,B),(B,B),(0,0)),mode="wrap")
        for name,img in zip(('base','nrm','rm'),(base,norm,detail)):
            (SRC/f"44_{f[0]}_{name}.png").write_bytes(png(img))
    # 原始 PNG 帧放在同一二进制中，不需要编辑器纹理导入器。
    with (OUT / '44_fields.m44').open('wb') as f:
        f.write(b'M44F')
        for a in atlases:
            data=png(a)
            f.write(struct.pack('<I',len(data)))
            f.write(data)
    (SRC/'44_fields.json').write_text(json.dumps(FIELDS,ensure_ascii=False,indent=2),encoding='utf8')
    print("周期材质场",len(FIELDS),"组，单元",S,"像素，环边",B,"像素。")
if __name__=='__main__':
    main()
