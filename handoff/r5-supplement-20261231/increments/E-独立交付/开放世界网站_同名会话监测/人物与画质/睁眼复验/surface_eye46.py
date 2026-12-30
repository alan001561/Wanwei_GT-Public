from open_eye46 import *
from watch46 import threading,time
import sys
OUTDIR=BASE/'睁眼复验'
OFFSET=.47

def offset(x,y,z,w,dx,dy):return x+dx*w,y+dy*w,z-(1 if x>0 else -1)*dx*w*OFFSET

def turn(theta):
    cs=math.cos(math.radians(theta));sn=math.sin(math.radians(theta))
    def on(x,y,z):return x*cs-z*sn,y,x*sn+z*cs
    return on

def one(key):
    s,pt,white=open_layer(key);slopes=[];result=[]
    for name,x,y,z,w in pt:
        try:slope=(s.depth(x-1.9*w,y)-s.depth(x+1.9*w,y))/(3.8*w)
        except ValueError:continue
        slopes.append(slope*(1 if x>0 else -1))
    assert len(slopes)==5248 and round(st.mean(slopes),2)==round(st.median(slopes),2)==OFFSET
    for theta in (0,-30,30):
        rotate=turn(theta);surf=Face()
        for triangle in white:surf.add([rotate(*p) for p in triangle])
        for dx in [-1.9,-.95,0,.95,1.9]:
            for dy in [-1.2,0.,1.2]:
                pair=dict(angle=theta,dx=dx,dy=dy)
                for label,func in [('before',baseline),('after',offset)]:
                    obs=compare(surf,pt,dx,dy,lambda *args:rotate(*func(*args)))
                    pair[label]={kind+('_L' if sign==1 else '_R'):dict(count=len(z),unmapped=outside,under=len(low),lowest=min(z),mean=st.mean(z),highest=max(z)) for (kind,sign),(z,outside,low) in obs.items()}
                    assert sum(r['count']+r['unmapped'] for r in pair[label].values())==len(pt)
                if dx==0:assert pair['before']==pair['after']
                result.append(pair)
        print(key,theta,[(k,sum(q['under'] for r in result if r['angle']==theta for q in r[k].values()),sum(q['unmapped'] for r in result if r['angle']==theta for q in r[k].values()),round(min(q['lowest'] for r in result if r['angle']==theta for q in r[k].values()),4)) for k in ['before','after']],flush=True)
    return dict(key=key,glb=read(ROOM/(key+'-局部动作.json'))['model']['model'],points=len(pt),white=len(white),slope=dict(n=len(slopes),mean=st.mean(slopes),median=st.median(slopes),applied=OFFSET),cases=result,source={q:checksum(TMP/q) for q in ['open_eye46.py','eye_depth_check.py','surface_eye46.py']})

def run(duration):
    until=time.monotonic()+duration
    for key in KEYS:
        dest=TMP/('睁眼遮挡-'+key+'.json')
        if dest.exists():
            prev=read(dest);assert all(checksum(TMP/k)==v for k,v in prev['source'].items());print(key,'复用同版记录');continue
        while not ready() and time.monotonic()<until:threading.Event().wait(4)
        if not ready():print('待内存或存储余量');break
        guard();a=one(key);assert len(a['cases'])==45
        assert dest.resolve().parent==TMP
        with dest.open('x',encoding='utf8',newline='\n') as f:json.dump(a,f,ensure_ascii=False,indent=1)
    print(now())
if __name__=='__main__':run(int(sys.argv[1]))
