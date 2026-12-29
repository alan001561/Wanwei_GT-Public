"""靛雨灯街原声。单声道相位连续的雨棚底噪、陶罐泛音、竹木手感和自写短乐句。"""
from pathlib import Path
import numpy as np
import wave,json

base=Path(__file__).resolve().parents[2]
audio=base/"project"/"demo"/"40_audio"
audio.mkdir(parents=True,exist_ok=True)
sr=24000
rng=np.random.default_rng(404871)
ledger={}
def t(sec):return np.arange(round(sr*sec))/sr
def env(x,attack,release):return (1.-np.exp(-x/attack))*np.exp(-x/release)
def bell(x,f,decay):
    result=x*0.
    for a,k,r in ((1.,1.,1.),(.33,2.041,.7),(.235,2.946,.4),(.17,4.316,.19),(.052,6.91,.13)):
        result+=a*np.sin(np.pi*2.*(x*f*k+.008*np.sin(x*23.)))*env(x,.003+.001*k,r*decay)
    return result
def noise(x,center,spread):
    freq=np.fft.rfftfreq(len(x),1./sr)
    power=np.exp(-.5*((freq-center)/spread)**2)
    power[0]=0.
    out=np.fft.irfft(np.fft.rfft(rng.standard_normal(len(x)))*power,n=len(x))
    return out/max(1.e-8,np.std(out))
def loop_add(track,clip,start):
    ind=(round(sr*start)+np.arange(len(clip)))%len(track)
    track[ind]+=clip
def write(name,description,signal,peak,loop=False):
    signal=signal-np.mean(signal)
    if not loop:
        n=int(sr*.026)
        signal[-n:]*=np.linspace(1.,0.,n)**2
        signal[:64]*=np.linspace(0.,1.,64)**2
    signal=signal*peak/np.max(np.abs(signal))
    data=(signal*32760).astype('<i2')
    path=audio/("40_"+name+".wav")
    with wave.open(str(path),'wb') as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(sr)
        f.writeframes(data.tobytes())
    with wave.open(str(path),'rb') as f:
        y=np.frombuffer(f.readframes(f.getnframes()),'<i2').astype(np.float64)/32768.
        assert f.getnchannels()==1 and f.getframerate()==sr and np.max(np.abs(y))<.92
    spec=np.abs(np.fft.rfft(y))**2
    hz=np.fft.rfftfreq(len(y),1./sr)
    midband=np.sum(spec[(hz>280.)&(hz<6500.)])/np.sum(spec)
    ledger[name]={"内容":description,"秒":round(len(y)/sr,4),"单声道":True,"Hz":sr,"循环":loop,
        "峰值dBFS":round(float(20*np.log10(max(1.e-6,np.max(abs(y))))),2),
        "RMS_dBFS":round(float(20*np.log10(np.mean(y*y)**.5)),2),
        "中频能量占比":round(float(midband),4),"边界差":round(float(abs(y[0]-y[-1])),6)}
    print(name,ledger[name])

x=t(7.2)
shower=.082*noise(x,4880.,1680.)+.119*noise(x,1418.,621.)+.097*noise(x,461.,232.)
shower*=.84+.128*np.sin(2*np.pi*x/7.2)+.039*np.cos(2*np.pi*4*x/7.2)
for n in range(375):
    drop=t(rng.uniform(.043,.122))
    z=bell(drop,rng.uniform(370.,1680.),.014)*.21 + .31*noise(drop,2711.,1178.)*env(drop,.0009,.0095)
    loop_add(shower,z*rng.uniform(.11,.69),rng.uniform(0.,7.2))
write("rain","棚面细雨与不齐的竹檐滴",shower,.39,True)
x=t(6.)
stream=noise(x,604.,303.)*.129+noise(x,2101.,901.)*.056+noise(x,176.,65.)*.054
for n in range(52):
    z=t(.28)
    p=np.sin(2.*np.pi*(z*rng.uniform(334.,884.)+z*z*1226.))*env(z,.012,.024)
    loop_add(stream,p*rng.uniform(.026,.206),rng.uniform(.02,6.))
write("canal","暗沟水腔与汲水轮水花",stream,.28,True)
x=t(2.68)
write("bell","灯罩铜钮清响",bell(x,784.,.573)+.29*bell(x,1168.,.354),.49)
x=t(.78)
write("chime","竹签互击",bell(x,587.33,.137)+.18*bell(x,880.,.167),.35)
x=t(.94)
silk=(.37*noise(x,2812.,1353.)+.33*noise(x,774.,274.))*(np.exp(-((x-.176)/.108)**2)+.47*np.exp(-((x-.401)/.082)**2))
loop_add(silk,bell(t(.32),458.,.059)*.72,.474)
write("silk","绢面起风与收骨卡榫",silk,.42)
x=t(.572)
lid=bell(x,362.,.068)+.15*noise(x,831.,513.)*env(x,.003,.059)
loop_add(lid,.68*bell(t(.34),561.,.09),.121)
write("lid","食盖落榫",lid,.454)
x=t(1.92)
tea=bell(x,659.25,.32)
loop_add(tea,bell(t(1.29),987.76,.322)*.787,.213)
loop_add(tea,bell(t(1.32),1318.51,.256)*.46,.443)
write("tea","两盏碰杯与归程回应",tea,.48)
for name,desc,f in (("step","干地软底",302.),("board","木桥与木地板",216.),("wet","湿石脚步与碎水",358.)):
    x=t(.389)
    pat=.371*noise(x,461.,276.)*env(x,.009,.039)+.248*noise(x,2781.,1332.)*env(x,.002,.017)
    pat+=np.sin(np.pi*2.*(x*f-x*x*412.))*env(x,.006,.036)
    if name=="wet":
        for k in range(12):
            loop_add(pat,.18*bell(t(.16),rng.uniform(832.,2262.),.019),rng.uniform(.024,.129))
    if name=="board":pat+=.469*bell(x,434.,.081)
    write(name,desc,pat,.36)
x=t(16.)
song=x*0.
# 四句留白。每小节的落点与雨檐循环故意不同步。
for start,midi,amp in [(0.,62,.43),(.75,69,.23),(1.5,74,.46),(2.,76,.29),(3.5,71,.35),(4.75,69,.21),
        (6.,66,.36),(6.5,62,.34),(8.,59,.37),(8.75,66,.2),(9.5,69,.39),(10.,74,.33),(11.75,71,.22),
        (12.5,66,.37),(13.5,64,.29),(14.,62,.33)]:
    z=t(2.83)
    f=440.*2.**((midi-69)/12.)
    sound=(np.sin(2*np.pi*(z*f+.006*np.sin(z*35.)))+.211*np.sin(2*np.pi*z*f*2.001)+.079*np.sin(2*np.pi*z*f*4.003))*env(z,.018,.43)
    loop_add(song,sound*amp,start)
write("music","原创十六秒短曲《一盏留座》",song,.272,True)
(base/'proof'/'40_audio.json').write_text(json.dumps(ledger,ensure_ascii=False,indent=2),encoding='utf8')
