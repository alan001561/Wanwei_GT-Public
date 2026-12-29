"""竹、水、石。以谐振、经带通的缓变噪声与脉冲合成原创单声道声源。无外采。"""
from quay36_geometry import DATA,ROOT,json_write
import numpy as np

R=np.random.default_rng(360421)
RATE=24000
TAU=2*np.pi
index={}
bank=bytearray()
def time(s):return np.arange(int(s*RATE))/RATE
def bump(t,p,d,a=.0017):
    x=np.maximum(0,t-p)
    return (1-np.exp(-x/a))*np.exp(-x/d)
def noise(t,grain):
    step=int(max(1,RATE/grain))
    k=np.arange(0,len(t)+step,step)
    return np.interp(np.arange(len(t)),k,R.normal(0,.53,len(k)))
def band(t,a,b):return noise(t,a)-noise(t,b)*.25
def tone(t,hz,phase=0):return np.sin(t*TAU*hz+phase)
def save(name,v,peak,group,loop=False):
    if loop:
        # 交错衔接，两端相邻采样保持流动，避免往复起伏。
        n=int(RATE*.31)
        blend=(1-np.cos(np.linspace(0,np.pi,n)))*.5
        v[-n:]=v[-n:]*(1-blend)+v[:n]*blend
        v=v[n:]
    else:
        v[-384:]*=np.linspace(1,0,384)
        v[:36]*=np.linspace(0,1,36)
    v-=v.mean()
    v*=peak/np.max(np.abs(v))
    pcm=np.rint(v*32767).astype('<i2')
    b=pcm.tobytes()
    index[name]=dict(bytes=len(b),offset=len(bank),rate=RATE,loop=loop,route=group,seconds=round(len(pcm)/RATE,6),
                     peak=round(float(np.max(np.abs(pcm))/32767),5),rms=round(float(np.sqrt((v*v).mean())),6),
                     join_delta=int(pcm[0])-int(pcm[-1]),p99_delta=round(float(np.percentile(np.abs(np.diff(pcm.astype(np.int32))),99)),3))
    assert np.all(np.isfinite(v)) and .005<index[name]["rms"]<.33
    assert abs(index[name]["join_delta"])<index[name]["p99_delta"]*1.33+5
    bank.extend(b)

def note(t,hz,decay=.17):
    v=0
    for k,a in [(1,1.),(2.013,.364),(3.53,.184),(5.09,.072)]:
        v+=tone(t,hz*k)*a*bump(t,0,decay/k**.42,.003)
    return v

def river():
    t=time(8.31)
    v=(noise(t,530)*.52+noise(t,3400)*.174+noise(t,134)*.312)*(.92+.067*tone(t,.38))
    for p in R.uniform(0,8.19,269):
        u=np.arange(int(.13*RATE))/RATE
        k=int(p*RATE);j=min(len(u),len(t)-k)
        hz=R.uniform(275,1197)
        v[k:k+j]+=(.39*bump(u,.006,.027)*np.sin(TAU*hz*(u+u*u*.833)))[:j]
    save("river",v,.427,"air",True)
    t=time(6.31)
    high=noise(t,12500)
    v=high*.295+noise(t,713)*.213
    v+=(high-np.roll(high,1))*.163
    for p in R.uniform(0,6.23,161):
        u=time(.067);k=int(p*RATE)
        v[k:k+len(u)]+=.66*tone(u,R.uniform(1300,2307))*bump(u,.003,.018)
    save("drizzle",v,.347,"air",True)
    t=time(9.31)
    v=noise(t,180)*.134+noise(t,721)*.071
    for p in np.arange(.02,9.3,.76):
        v+=bump(t,p,.076)*(.56*tone(t,177)+.291*tone(t,322)+.23*noise(t,410))
        v+=bump(t,p+.216,.135)*noise(t,811)*.674
    save("wheel",v,.387,"air",True)
    t=time(4.31)
    v=(1+.11*tone(t,.55))*(.34*noise(t,9373)+.71*noise(t,3106)+.12*tone(t,952))
    save("steam",v,.24,"air",True)

def action():
    for surface,f,roughness in [("slate",215,.57),("wood",151,.19),("wet",293,.39)]:
        for i in range(2):
            t=time(.323)
            freq=f*(.93+.116*i)
            v=.773*note(t,freq,.035)+.522*note(t,freq*1.45,.032)
            v+=roughness*band(t,5974,150)*bump(t,0,.034)
            v+=noise(t,2467)*bump(t,.064,.046)*.354
            if surface=="wet":
                for k in range(4):
                    v+=.154*tone(t,700+126*k)*bump(t,.038+.009*k,.021)
            if surface=="wood":
                v+=.453*note(t,588,.068)
            save(surface+str(i),v,.513,"touch")
    for name,f,g in [("creel",392,586),("lid",261,523),("dish",914,1164),("home",493,739),("note",587,880)]:
        t=time(.843)
        v=note(t,f,.157)+.57*note(np.maximum(0,t-.073),g,.162)
        v+=noise(t,1231)*bump(t,0,.044)*.47
        save(name,v,.604,"touch")

def workshops():
    # 压低窑火低频，留出水轮轴敲击的频带。高频用随节拍衰落的轻裂声。
    t=time(6.31)
    v=(noise(t,170)*.38+noise(t,1101)*.195+noise(t,3529)*.07)*(.87+.14*tone(t,.4))
    for p in R.uniform(.046,6.06,67):
        u=time(.176)
        i=int(p*RATE)
        v[i:i+len(u)]+=bump(u,.006,R.uniform(.017,.063),.00048)*noise(u,9162)*R.uniform(.28,.81)
    save("fire",v,.322,"air",True)
    t=time(.965)
    for name,pulses,freq,decay in [
        ("beads",[.023,.087,.154,.312,.372,.497],963,.023),
        ("bamboo",[.036,.163,.259,.426],604,.069),
        ("rowlock",[.014,.19,.456],243,.097)]:
        v=np.zeros_like(t)
        for j,p in enumerate(pulses):
            q=np.maximum(0,t-p)
            v+=note(q,freq*(1.+.072*np.cos(j*1.47)),decay)
            v+=noise(t,2518)*bump(t,p,decay*.86)*.524
        save(name,v,.472,"touch")
    t=time(1.462)
    v=(noise(t,3887)*.14+noise(t,598)*.077)*np.maximum(0,np.sin(t*2.42))
    for p in R.uniform(.13,1.172,49):
        u=time(.116)
        i=int(p*RATE)
        hz=(673+p*367)*R.uniform(.86,1.4)
        v[i:i+len(u)]+=bump(u,.003,.021)*np.sin(TAU*hz*u*(1+u*.934))*.2
    v+=note(np.maximum(0,t-1.177),1283,.073)*.29
    save("pour",v,.439,"touch")

def tune():
    # 洞里的一句五声短调。留出水轮与脚步的听觉空间。
    t=time(24.31)
    v=np.zeros_like(t)
    score=[(.73,293.66), (1.13,440.),(1.93,493.88),(3.01,587.33),(4.24,440.),
           (6.92,369.99),(7.61,440.),(8.82,329.63),(10.41,293.66),(12.47,220.),
           (14.33,329.63),(15.28,440.),(16.47,587.33),(17.12,659.26),(19.85,493.88),
           (20.62,440.),(21.71,293.66)]
    for i,(p,hz) in enumerate(score):
        start=int(p*RATE)
        u=time(min(2.438,24.307-p))
        part=note(u,hz,.42+.12*(i%4))
        part+=.112*note(np.maximum(u-.151,0),hz*.997,.63)
        if i%4==0:part+=.49*note(u,hz*.5,1.12)
        v[start:start+len(u)]+=part*(.073+R.random()*.022)
    v+=tone(t,146.833)*.0018*(1+tone(t,.193))
    save("quay",v,.423,"tune",True)

if __name__=="__main__":
    river();action();tune();workshops()
    (DATA/"36_sound.w36").write_bytes(bank)
    json_write(DATA/"36_sound.json",index,2)
    print("原创建模声源",len(index),"采样率",RATE,"单声道 16 位 字节",len(bank))
