"""原创单声道声源和双声道配乐。频域滤波用周期边界，落音的余响绕回循环开头。"""
from pathlib import Path
import wave, math, json, hashlib
import numpy as np
root=Path(__file__).resolve().parents[2]
out=Path(__file__).resolve().parent/"wav"
out.mkdir(exist_ok=True)
sr=24000
tau=math.tau
rng=np.random.default_rng(31045)
report={}
def noise(length,lo,hi,hue=.72):
    x=rng.normal(size=length)
    f=np.fft.rfftfreq(length,1/sr)
    a=np.fft.rfft(x)
    a*=1/(1+(lo/(f+.001))**5)
    a*=1/(1+(f/hi)**6)
    a*=1/(f+24)**hue
    y=np.fft.irfft(a,n=length)
    return y/max(.001,np.std(y))

def note(hz,duration,decay,kind="wood",offset=0.):
    t=np.arange(round(duration*sr))/sr
    y=t*0
    harmonics={"wood":[(1,1),(2.006,.293),(3.05,.175),(3.965,.078)],
               "clay":[(1,1),(1.534,.453),(2.19,.179),(3.184,.12),(4.11,.028)],
               "silk":[(1,1),(2.002,.483),(3.007,.173),(4.043,.253),(5.013,.141)],
               "bell":[(1,1),(2.516,.459),(2.645,.249),(4.12,.116)],
               "drop":[(1,1),(1.997,.117),(3.133,.043)]}[kind]
    for n,(ratio,amp) in enumerate(harmonics):
        phase=hz*t
        if kind=="drop": phase+=hz*(.224*t*t+.169*t)
        y+=amp*np.sin(tau*phase*ratio+offset)*np.exp(-t*decay*(1+n*.58))
    return y*np.minimum(1,t/.004)*np.clip((duration-t)/.086,0,1)

def mix(buf,small,at,gain,pan=.5,wrap=False):
    start=int(at*sr)
    if wrap:
        j=(np.arange(len(small))+start)%len(buf)
    else:
        small=small[:max(0,min(len(small),len(buf)-start))]
        j=slice(start,start+len(small))
    if buf.ndim==1:
        np.add.at(buf,j,small*gain)
    else:
        np.add.at(buf[:,0],j,small*gain*math.sqrt(1-pan))
        np.add.at(buf[:,1],j,small*gain*math.sqrt(pan))

def write(name,data,peak=.82):
    channels=1 if data.ndim==1 else 2
    data-=np.mean(data,axis=0)
    data*=peak/np.max(abs(data))
    if "loop" not in name:
        data[:24]*=np.linspace(0,1,24)
        data[-288:]*=np.linspace(1,0,288)
    encoded=np.int16(np.rint(data*32767))
    path=out/("31_"+name+".wav")
    with wave.open(str(path),"wb") as stream:
        stream.setnchannels(channels)
        stream.setsampwidth(2)
        stream.setframerate(sr)
        stream.writeframes(encoded.astype("<i2").tobytes())
    with wave.open(str(path),"rb") as f:
        assert f.getnchannels()==channels and f.getsampwidth()==2 and f.getframerate()==sr
        read=np.frombuffer(f.readframes(f.getnframes()),dtype="<i2").reshape(-1,channels)/32768.
    mono=read.mean(axis=1)
    rms=lambda a:np.sqrt(np.mean(a**2))
    freq=np.fft.rfftfreq(len(mono),1/sr)
    power=abs(np.fft.rfft(mono))**2
    mid=(freq>=310)&(freq<4100)
    delta=abs(mono[1:]-mono[:-1])
    report[name]=dict(samples=len(data),channels=channels,seconds=round(len(data)/sr,4),
        peak=float(np.max(abs(read))),mono_rms=round(float(rms(mono)),7),
        mono_db_change=round(float(20*np.log10(rms(mono)/rms(read))),3),
        energy_310_to_4100=round(float(sum(power[mid])/sum(power)),4),
        seam_delta=round(float(abs(mono[0]-mono[-1])),7),step_p99=round(float(np.percentile(delta,99)),7),
        sha256=hashlib.sha256(path.read_bytes()).hexdigest())
    assert rms(mono)>.012 and max(abs(mono))<.985 and len(data)>0
    if "loop" in name:
        assert abs(mono[0]-mono[-1])<np.percentile(delta,99)
    print(name,report[name]["seconds"],"s",report[name]["mono_db_change"],"dB", report[name]["energy_310_to_4100"])

def bed():
    n=sr*9
    t=np.arange(n)/sr
    y=np.zeros(n)
    for j,(low,high,intensity) in enumerate(((56,350,.72),(192,1390,.71),(895,3825,.503),(2501,8736,.242))):
        env=.8+.069*np.sin(tau*(j+1)*t/9)+.108*np.sin(tau*(j+3)*t/9+1.464*j)
        y+=noise(n,low,high,.21)*env*intensity
    for j in range(32):
        mix(y,note(rng.uniform(435,773),.203,17,"drop"),rng.uniform(0,9),rng.uniform(.044,.178),wrap=True)
    write("fall_loop",y,.785)
    n=sr*12
    t=np.arange(n)/sr
    y=noise(n,149,519,.91)*(.8+.15*np.sin(tau*t/12))+.194*noise(n,570,2760)
    for j in range(15):
        d=rng.uniform(0,12)
        h=rng.uniform(514,1260)
        for dt,g in ((0,.79),(.173,.216),(.381,.109)):
            mix(y,note(h,.348,14,"drop"),d+dt,g,wrap=True)
    write("cave_loop",y,.777)

def score():
    # 锦弦四句。五声骨干隔拍应答，刻意给水声留下静句。
    y=np.zeros((24*sr,2))
    line=[(0,50,1),(.8,57,.59),(1.27,62,.57),(2.11,64,.44),(2.6,69,.36),
          (4.4,66,.48),(4.93,62,.28),(6.02,45,.81),(6.8,57,.53),(7.02,59,.41),
          (7.45,66,.63),(8.28,64,.34),(9.16,59,.34),(10.78,57,.29),
          (12.05,47,.677),(12.75,54,.395),(13.66,62,.52),(14.12,66,.49),
          (15.25,69,.52),(15.72,71,.61),(16.61,66,.48),(18,50,.8),(18.91,57,.45),
          (19.53,64,.4),(20.08,62,.57),(21.6,54,.27)]
    for j,(at,key,g) in enumerate(line):
        hz=440*2**((key-69)/12)
        phrase=note(hz,3.55,1.669,"silk")
        for delay,vol in [(0.,1.),(.298,.22),(.676,.088),(1.05,.047)]:
            pan=.5+.176*math.sin(1.66*j+delay*8)
            mix(y,phrase,at+delay,g*vol,pan,True)
        if j%4==2:
            mix(y,note(hz*2,2.,2.119,"clay"),at+.018,.074,.79,True)
    for i in range(4):
        hz=(73.416,110.,123.47,73.416)[i]
        t=np.arange(7*sr)/sr
        swell=np.sin(tau*hz*t+.084*np.sin(tau*t*4.3))*np.sin(math.pi*t/7)**2
        mix(y,swell,i*6,.13,.53,True)
    write("string_loop",y)

def sounds():
    for name,notes in [
        ("hook",[(0,293,.5,"wood"),(.067,523,.43,"bell"),(.162,784,.26,"bell")]),
        ("rest",[(0,392,.48,"wood"),(.121,587,.39,"clay"),(.32,880,.22,"silk")]),
        ("porcelain",[(0,658,.469,"clay"),(.077,988,.263,"clay"),(.21,1318,.161,"drop")]),
        ("meal",[(0,293.66,.421,"silk"),(.107,440,.316,"silk"),(.344,587.33,.48,"wood"),
                 (.538,659,.336,"clay"),(.86,880,.213,"bell")]),
        ("chime",[(0,392,.44,"bell"),(.191,523,.24,"bell"),(.786,587,.24,"bell")])]:
        y=np.zeros(round((notes[-1][0]+1.65)*sr))
        for at,freq,volume,kind in notes:
            mix(y,note(freq,1.64,3.7,kind),at,volume)
        write(name,y)
    n=int(.351*sr)
    t=np.arange(n)/sr
    y=noise(n,140,2958)*np.exp(-t*18.)*np.minimum(1,t*339)*.197
    mix(y,note(161,.318,17),0,.52)
    mix(y,note(323,.18,27),.046,.158)
    write("step",y)
    n=int(1.49*sr)
    t=np.arange(n)/sr
    y=noise(n,141,4133)*.387*np.exp(-t*3.789)*np.minimum(1,t*32)
    for i in range(58):
        mix(y,note(rng.uniform(327,1303),.211,18,"drop"),rng.uniform(.05,1.02),.067)
    write("splash",y)
    n=sr*3
    t=np.arange(n)/sr
    y=noise(n,151,2666)*.067+.048*np.sin(tau*94*t+.221*np.sin(t*tau*4))
    for i in range(12):
        mix(y,note(183+13*math.sin(tau*i/12),.26,21,"wood"),i*.25,.48,wrap=True)
        mix(y,note(394,.21,29,"wood"),i*.25+.071,.137,wrap=True)
    write("winch_loop",y)
    y=noise(n,280,4540,.53)*(.36+.044*np.sin(tau*5*t/3))
    y+=.17*np.sin(tau*338*t+.45*np.sin(3*t*tau))
    write("glide_loop",y)

bed()
score()
sounds()
assert len({r["sha256"] for r in report.values()})==len(report)
(root/"proof"/"headless"/"31_audio.json").write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding="utf8")
