"""原创配乐《分一半给明天》、溪洞底声和短反馈。所有声音直接由波形生成。"""
import numpy as np
from h30_mesh import ART, writejson
import math

SR=24000
TAU=2*math.pi
rng=np.random.default_rng(3017)

def timeline(sec): return np.arange(round(sec*SR),dtype=float)/SR

def noise(n,lo,hi):
    freqs=np.fft.rfftfreq(n,1/SR)
    window=np.exp(-.5*((freqs-(lo+hi)*.5)/((hi-lo)*.35))**2)
    window[0]=0
    v=np.fft.irfft((rng.standard_normal(len(freqs))+1j*rng.standard_normal(len(freqs)))*window,n=n)
    return v/max(.001,np.std(v))

def ads(t,a,r):
    return (1.-np.exp(-t/a))*np.exp(-t/r)

def note(midi,duration,kind,drift=0.):
    t=timeline(duration)
    f=440.*2**((midi-69.)/12.)
    x=t*f+drift*np.sin(TAU*t*4.94)
    if kind=="silk":
        # 拨弦初始稍亮，四个泛音分别衰减，尾音留在洞中。
        v=sum(w*np.sin(TAU*x*h*(1.+.000197*(h-1)**2))*ads(t,.0028,.79/(.56+.53*h)) for h,w in enumerate((0,1.,.42,.21,.16,.062)) if w)
        v+=noise(len(t),1081,3891)*.049*ads(t,.0007,.019)
    elif kind=="air":
        v=(np.sin(TAU*x+.034*np.sin(t*TAU*5.1))+.109*np.sin(TAU*x*2)+.073*np.sin(TAU*x*3)+noise(len(t),590,1902)*.038)
        v*=np.sin(np.pi*t/duration)**1.927
    elif kind=="clay":
        v=sum(w*np.sin(TAU*x*h)*ads(t,.0011,.71/h) for h,w in ((1.,1.),(2.69,.283),(4.18,.217),(6.16,.093)))
    else:
        v=(np.sin(TAU*x)+.21*np.sin(TAU*x*2.007)+.16*np.sin(TAU*x*1.498))*np.sin(np.pi*t/duration)**1.78
    return v*np.minimum(1,(duration-t)/.056)

def put(buf,at,signal,level):
    start=int(round(at*SR))%len(buf)
    n=min(len(buf)-start,len(signal))
    buf[start:start+n]+=signal[:n]*level
    if len(signal)>n: buf[:len(signal)-n]+=signal[n:]*level

def echo(v,taps):
    out=v.copy()
    for sec,vol in taps: out+=np.roll(v,round(SR*sec))*vol
    return out

def song():
    beat=.67875
    v=np.zeros(round(beat*64*SR))
    # 十六小节，收尾留两拍空白，长呼吸向回环内穿过。
    chords=[(45,52,59),(41,48,57),(48,55,62),(43,50,57),(45,52,60),(41,48,55),(43,50,59),(45,52,59),
            (48,55,64),(43,50,59),(41,48,57),(45,52,59),(41,48,55),(48,55,62),(43,50,57),(45,52,60)]
    for bar,(root,fifth,upper) in enumerate(chords):
        at=bar*4*beat
        put(v,at-.24,note(root,4.79,"pad"),.177)
        put(v,at,note(fifth,2.302,"silk"),.32)
        if bar%4!=3: put(v,at+beat*1.47,note(upper,2.392,"silk",.004),.245)
        if bar%2==0: put(v,at+beat*3.05,note(fifth+12,2.032,"silk"),.164)
    phrase=[(0,69),(1.52,72),(2,76),(4.84,74),(6.01,72),(6.79,69),(9,64),(10.57,67),(11,69),
            (16.27,72),(18,76),(19.56,79),(20,81),(22.01,79),(23.54,76),(26.04,74),(29.14,67),
            (32,76),(33.51,79),(34.,81),(36.,83),(37.14,79),(39,76),(40,74),(42.51,72),
            (48,69),(49.51,72),(50,76),(53.1,74),(54.4,67),(56.,69),(59.67,64),(60.,69)]
    for i,(pos,pitch) in enumerate(phrase):
        put(v,beat*pos,note(pitch,2.406,"silk",.009),.41+(.058 if i%4==0 else -.079))
    for pos,pitch,duration in ((11.41,76,2.73),(14.1,74,2.11),(25.,72,3.39),(29.1,69,2.47),(41.1,76,2.8),(44.,74,3.8),(55.7,67,2.18),(58.1,69,3.01)):
        put(v,beat*pos,note(pitch,beat*duration,"air",.011),.213)
    return echo(v,[(.063,.102),(.214,.176),(.367,.116),(.563,.097),(.841,.056),(1.31,.047)])

def cave():
    t=timeline(19.)
    v=noise(len(t),120,468)*.17+noise(len(t),653,1576)*.063+noise(len(t),2240,4731)*.021
    v*=.87+.106*np.cos(TAU*t/19*3)+.147*np.cos(TAU*t/19*5)
    for i in range(103):
        x=timeline(.213)
        f=rng.uniform(400,1321)
        put(v,rng.uniform(0,19.),np.sin(TAU*f*(x+.83*x*x))*ads(x,.004,.031),rng.uniform(.023,.097))
    for p in (2.37,7.81,13.3,17.1):
        x=timeline(.773)
        put(v,p,np.sin(TAU*(493*x+206*x*x))*ads(x,.0034,.091),.267)
    return echo(v,[(.091,.171),(.265,.098)])

def swarm():
    t=timeline(5)
    mod=.65+.18*np.sin(TAU*t*2/5.)+.069*np.sin(TAU*t*6/5.)
    v=sum(np.sin(TAU*(t*f+.581*np.sin(TAU*t*r/5.))) for f,r in [(187,6),(197,7),(383,8),(573,9)])
    return (v*.113+noise(len(t),295,681)*.076)*mod

def action(key):
    dur={"step":.273,"wood":.299,"cook":1.213,"share":1.688,"season":1.69,"seal":.938,"soothe":.76,"return":.657}.get(key,.538)
    t=timeline(dur)
    v=np.zeros_like(t)
    base=97 if key=="step" else 137
    if key in ("step","wood","place","lift"):
        v+=noise(len(t),151,731)*.257*ads(t,.001,.043)
        v+=noise(len(t),1693,3112)*.124*ads(t,.005,.037)
        v+=np.sin(TAU*t*base)*ads(t,.002,.046)*.67
        if key!="step": v+=np.sin(TAU*t*411)*.314*ads(t,.0008,.057)
    elif key=="return":
        v=np.sin(TAU*(217*t+92*t*t))*.55*np.sin(np.pi*t/dur)**2+noise(len(t),350,612)*.071
    elif key=="cook":
        v+=noise(len(t),831,2241)*.088*np.sin(np.pi*t/dur)**1.341
        for p in (.042,.178,.261,.379,.467,.62,.711,.802,.853):
            x=timeline(.164)
            put(v,p,np.sin(TAU*(rng.uniform(238,611)*x+807*x*x))*ads(x,.005,.044),.53)
    elif key=="plant":
        v+=noise(len(t),417,3151)*.234*ads(t,.027,.153)
    elif key=="soothe":
        v+=np.sin(TAU*(217.*t-51.*t*t+.36*np.sin(37*t)))*ads(t,.067,.31)*.373
    tones={"tap":[69],"soft":[59],"plant":[72,76],"seed":[74],"gather":[69,76,81],
           "seal":[76,79],"cook":[72,76],"share":[64,69,72,76],"season":[60,67,72,79],
           "read":[64],"soothe":[67,64],"split":[72,79,76],"save":[69,72,81],"near":[79]}
    for k,pitch in enumerate(tones.get(key,[])):
        start=(.82 if key=="cook" else .015)+(.184 if key in ("share","season") else .098)*k
        put(v,start,note(pitch,max(.05,dur-start-.004),"clay" if key in ["season","seal","cook","gather"] else "silk"),.513/(1+k*.223))
    return v* np.minimum(1,t/.002)*np.minimum(1,(dur-t)/.04)

def make():
    meta={}
    with (ART/"30_tones.h30").open("wb") as stream:
        stream.write(b"SONG30\x00\x01")
        for key in ("cave","song","swarm","step","wood","place","lift","plant","tap","soft","seed","gather","seal","cook","share","season","read","soothe","return","split","save","near"):
            signal={"cave":cave,"song":song,"swarm":swarm}.get(key,lambda:action(key))()
            loop=key in ("cave","song","swarm")
            signal-=np.mean(signal)
            if loop:
                x=(np.arange(96)+1.)/97.
                seam=(signal[0]+signal[-1])*.5
                signal[:96]=signal[:96]*x+seam*(1.-x)
                signal[-96:]=signal[-96:]*(1.-x)+seam*x
            signal=signal/max(np.max(np.abs(signal)),.001)*.815
            data=(signal*32767).round().astype("<i2")
            meta[key]=[stream.tell(),len(data),SR,loop]
            data.tofile(stream)
    writejson(ART/"30_tones.json",meta)
    print(f"原创声音 {len(meta)} 条 · 单声道 · {SR} Hz · 16 位")
