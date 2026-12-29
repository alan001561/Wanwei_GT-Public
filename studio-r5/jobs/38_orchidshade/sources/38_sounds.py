"""只含原创声谱和音序。使用周期相位噪声做山间水气，打击声由多模态阻尼共振合成。"""
import numpy as np
import wave, json
from pathlib import Path
root=Path(__file__).resolve().parents[1]
out=root/"project/demo/audio"
out.mkdir(exist_ok=True)
rng=np.random.default_rng(38820)
sr=22050
ta=2.*np.pi
report={}

def sound(label,dur):
    buf=np.zeros(round(sr*dur))
    return buf,np.arange(len(buf))/sr

def bed(t,bands):
    freqs=np.fft.rfftfreq(len(t),1./sr)
    weight=sum(level*np.exp(-.5*((freqs-center)/width)**2) for center,width,level in bands)
    wavelets=np.fft.irfft(np.exp(1j*rng.uniform(0.,ta,len(freqs)))*weight,n=len(t))
    return wavelets/np.std(wavelets)

def mode(buf,start,dur,f,amp=.22,damp=5.,sweep=0.,harm=(1.,.42,.14,.054),attack=.004):
    pre=round(sr*start)
    t=np.arange(round(sr*dur))/sr
    env=(1-np.exp(-t/attack))*np.exp(-t*damp)*np.minimum(1.,(dur-t)*62.)
    phase=ta*(t*f+.5*sweep*t*t)
    wavelet=env*amp*sum(r*np.sin((j+1)*phase+.26*j+np.sin(ta*3.9*t)*.02) for j,r in enumerate(harm) if (j+1)*f<sr*.43)
    np.add.at(buf,(pre+np.arange(len(t)))%len(buf),wavelet)

def rustle(buf,t0,dur,freq,band,amp):
    n=round(sr*dur);t=np.arange(n)/sr
    w=bed(t,[(freq,band,1.),(freq*1.71,band,.31)])
    env=np.maximum(0.,np.sin(np.pi*t/dur))**1.6*np.exp(-t*1.3/dur)
    np.add.at(buf,(round(sr*t0)+np.arange(n))%len(buf),w*amp*env)

def save(key,a,gain,loop=False):
    a=a-np.mean(a)
    if not loop:
        a[:110]*=np.linspace(0,1,110)
        a[-442:]*=np.linspace(1,0,442)
    a=gain*a/max(abs(a))
    pcm=np.rint(a*32766).astype("<i2")
    with wave.open(str(out/("38_"+key+".wav")),"wb") as wf:
        wf.setparams((1,2,sr,len(a),"NONE","NONE"))
        wf.writeframes(pcm.tobytes())
    report[key]={"单声道采样":len(a),"赫兹":sr,"峰值":round(float(max(abs(a))),5),"均方根":round(float(np.sqrt(np.mean(a*a))),6),
        "循环":loop,"首尾差":abs(int(pcm[0])-int(pcm[-1])),"相邻差99分位":round(float(np.percentile(abs(np.diff(pcm)),99)))}

for k in ("brook","rain","grove"):
    a,t=sound(k,8.)
    if k=="brook":
        a+=bed(t,[(330,127,.19),(1450,389,.18),(3700,1380,.09)])*.029
        for j in range(114):
            mode(a,rng.uniform(0.,8.),.13,rng.uniform(410,1540),rng.uniform(.018,.11),31.,rng.uniform(1900,5581),(1.,.09))
    elif k=="rain":
        a+=bed(t,[(1022,648,.3),(4310,2100,.19)])*.024
        for j in range(94):
            mode(a,rng.uniform(0.,8.),.092,rng.uniform(680,2088),rng.uniform(.015,.071),43.,-918.,(1.,.21,.04))
    else:
        a+=bed(t,[(260,107,.27),(810,338,.13),(4300,1660,.099)])*(.026+.008*np.sin(ta*t/4.))
        for start in (1.1,4.7):
            for j in range(3):
                mode(a,start+.135*j,.167,2710+j*258,.081,8.,(-1)**j*2650.,(1.,.18),.026)
        rustle(a,2.19,1.31,3944,1147,.074)
    save(k,a,.34,True)

a,t=sound("song",21.)
for j,(start,degree) in enumerate([(0.24,0),(.76,7),(1.27,12),(2.3,14),(3.27,16),(4.07,14),(5.03,12),(7.86,9),(8.43,7),(9.43,4),(10.94,2),(12.68,7),(13.16,12),(14.57,9),(15.78,4),(16.2,2),(16.96,0)]):
    pitch=195.998*2.**(degree/12.)
    mode(a,start,2.49,pitch,.38+.05*np.cos(j),2.42,0.,(1.,.36,.24,.19,.049),.007)
    mode(a,start+.097,2.2,pitch*2.007,.076,3.64,0.,(1.,.19,.06),.009)
    if j%4==0:
        mode(a,start,3.4,pitch*.5,.27,1.32,0.,(1.,.39,.18),.055)
save("song",a,.43,True)
for key in ("pluck","wash","cut","tray","give","turn","touch","step","wood","save","bell"):
    a,t=sound(key,1.24 if key in ("give","bell","save") else .73)
    if key=="pluck":
        rustle(a,.0,.145,4150,1280,.44)
        mode(a,.055,.36,462,.71,18.,-182.)
        mode(a,.098,.37,972,.24,12.,270.)
    if key=="wash":
        rustle(a,0.,.6,1510,940,.112)
        for j in range(26):
            mode(a,rng.uniform(.03,.5),.18,rng.uniform(502.,1730.),.135,26.,1701.)
    if key=="cut":
        for start in (.053,.229,.416):
            mode(a,start,.197,318,.54,31.,-285.)
            rustle(a,start-.029,.106,2670,1080,.59)
    if key in ("tray","turn","step","wood","touch"):
        rustle(a,.013,.318 if key in ("turn","tray") else .147,1881,1320,.31)
        mode(a,.027,.32,{"tray":284,"step":117,"wood":209,"touch":469,"turn":672}[key],.44,22.,-122.)
        if key=="wood":mode(a,.066,.34,479,.22,12.,0.)
    if key in ("give","bell","save"):
        for j,freq in enumerate([392.,587.33,783.99,880.]):
            mode(a,.101*j,.79,freq*(1. if key=="give" else .75),.29,5.,0.,(1.,.25,.08))
    save(key,a,.56 if key not in ("step","wood") else .34)
(root/"proof/38_audio.json").write_text(json.dumps(report,ensure_ascii=False,indent=1),encoding="utf8")
print("已生成",len(report),"段原创单声道音频")
