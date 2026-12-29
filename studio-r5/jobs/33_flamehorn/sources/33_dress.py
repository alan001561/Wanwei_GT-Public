"""按水道、等高与路肩分配石庭群落。避开所有接缝、桥、铺舍及路中线。"""
import math, random, json
from pathlib import Path
import numpy as np
here=Path(__file__).resolve().parent
exec((here/'33_grade.py').read_text(encoding='utf8').split("for k,pts in meta")[0])
rng=random.Random(311933)
choice=rng.choice;uniform=rng.uniform
cells={}; solids=[]; stats={};unique=set()
tracks=np.concatenate([np.array(p)[:,[0,2]] for p in meta['routes'].values()])
def dist(x,z):return math.sqrt(float(np.min((tracks[:,0]-x)**2+(tracks[:,1]-z)**2)))
def step(x,z,r):
    h=floor(x,z);a=np.array([0,1,0,-1]);b=np.array([1,0,-1,0]);points=floor(x+a*r,z+b*r)
    return float(h),float(np.min(points)),float(np.max(points))
def add(key,x,z,r=1,h=1,s=1,yaw=None,force_y=None):
    if abs(x)>2023 or z<6172 or z>10205:return
    y=float(floor(x,z)) if force_y is None else float(force_y)
    if yaw is None:yaw=uniform(-math.pi,math.pi)
    addr=f'{math.floor(x/256)}_{math.floor(z/256)}'
    rec=[key]+[round(a,4) for a in [x,y,z,yaw,r,h,s]]
    cells.setdefault(addr,[]).append(rec);stats[key]=stats.get(key,0)+1;unique.add(key)
def eligible(x,z,r):
    if abs(x)>2019-r or z<6178+r or z>10209-r:return False
    if abs(x)<99+r and 7971-r<z<8245+r:return False
    if dist(x,z)<(6.2+r*1.68):return False
    return all((x-a)**2+(z-b)**2>(.78*r+.85*c+1.8)**2 for a,b,c in solids)
def pillar(x,z,r,h,key=None):
    if not eligible(x,z,r):return
    y,lo,hi=step(x,z,r*.68)
    y=min(y-1,lo+.1)
    h=min(-108-y,h+max(0.,hi-y))
    if h<6:return
    if not key:key=choice(['stack','butte','tower','spur'])
    add(key,x,z,r,h,r*uniform(.72,1.13),force_y=y);solids.append((x,z,r))
# 弯曲的岩肩，导向通口。不是按格填充的房间。
for name,pts in meta['routes'].items():
    if name in ['shade','bell']:continue
    p=np.array(pts)[:,[0,2]];along=6
    while along<len(p)-3:
        j=along;along+=rng.randint(3,9)
        dx,dz=p[j+2]-p[j-2];length=math.hypot(dx,dz);dx/=length;dz/=length
        for side in [-1,1]:
            if rng.random()>.68:continue
            x,z=p[j]+np.array([-dz,dx])*side*uniform(20,63)
            pillar(x,z,uniform(4,15),uniform(15,87))
        x,z=p[j]+np.array([-dz,dx])*choice([-1,1])*uniform(5.41,8.63)
        if abs(x)<94 and 7977<z<8258: continue
        if abs(x)>2017 or z<6174 or z>10207: continue
        y,lo,hi=step(x,z,.66)
        if hi-lo>.76 or dist(x,z)<5.7:continue
        if j%7==0:
            yaw=math.atan2(-dz,dx)
            add('lamp_post',x,z,yaw=yaw)
            add('lantern' if j%3 else 'teal_lamp',x+.727*math.cos(yaw),z-.727*math.sin(yaw),yaw=yaw,force_y=y+1.604)
        elif j%4==0:
            scale=uniform(.86,1.58);add('tree',x,z,scale,scale,scale)
        else:
            r=uniform(.33,1.853);add(choice(['talus_0','talus_1','talus_2']),x,z,r,uniform(.4,1.37)*r,r*1.11)
        for k in range(rng.randint(3,7)):
            a=x+uniform(-2.57,2.57);b=z+uniform(-2.57,2.57)
            scale=uniform(.57,1.27)
            if dist(a,b)>3.1:add('reed' if (int(a/33)+int(b/40))%4 else 'fungus',a,b,scale,scale*uniform(.82,1.18),scale)
# 高脊与熔蚀台地。保留闷透和跨层远望。
for i in range(1340):
    x=uniform(-2000,2000);z=uniform(6192,10192)
    if math.sin(.011*x+.004*z)+math.sin(.022*z-.007*x)<-.476: continue
    pillar(x,z,uniform(8,35),uniform(21,132))
# 入口近景是真正按视线排过的成组岩体。近小远大，留出桥下与升火台。
for x,z,r,h,k in [(-37,8,8,43,'stack'),(-48,-19,8,32,'butte'),(37,7,10,42,'tower'),(45,-13,9,39,'stack'),(-41,-43,8,53,'butte'),(48,-49,12,65,'stack'),(-51,-75,9,41,'tower'),(61,-79,12,60,'stack'),(-30,-87,7,35,'butte'),(28,-86,8,42,'tower'),(-49,-142,12,58,'butte'),(-65,-153,9,78,'tower'),(-45,-184,12,72,'stack'),(-26,-204,11,45,'butte'),(12,-219,13,69,'stack'),(44,-216,12,65,'tower'),(73,47,13,85,'stack'),(-87,29,11,69,'tower'),(25,58,10,61,'tower'),(-31,71,19,57,'butte')]:
    y,lo,hi=step(x,8192+z,r*.7)
    if dist(x,8192+z)>r*1.4+3:add(k,x,8192+z,r,h,r*.86,force_y=lo-1.)
for x,z,size in [(-11.7,6.2,.89),(-15,-19,1.12),(10,3,1.22),(19,-31,1.21),(-24,-35,1.42),(-17,-72,1.16),(19,-72,1.25),(10,-154,1.07),(-12,-155,1.26),(-7,-185,1.17),(15,-188,1.04)]:
    add('tree',x,8192+z,size,size,size)
for i in range(290):
    x=uniform(16,46)*choice([-1,1]);z=uniform(7990,8204)
    if min(math.hypot(x-a,z-b) for a,b,*_ in meta['halls'])<7.84:continue
    if dist(x,z)<3.43 or 8066<z<8086:continue
    scale=uniform(.43,1.36);add(choice(['reed','reed','fungus']),x,z,scale,scale,scale)
for i in range(64):
    x=uniform(-59,60);z=8076+choice([-1,1])*uniform(6.4,8.44)
    if abs(x)<4.3: continue
    scale=uniform(.57,1.68);add('reed' if i%3 else 'fungus',x,z,scale,scale,scale)
(root/'33_gardens.json').write_text(json.dumps(cells,ensure_ascii=False,separators=(',',':')),encoding='utf8')
print('33_COMPOSITION',len(cells),sum(stats.values()),stats)


