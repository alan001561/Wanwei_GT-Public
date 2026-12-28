"""本组原创单声道声部。只写本项目演示目录。米制关卡的衰减和混合由 21_audio.gd 接管。"""
from pathlib import Path
import hashlib
import json
import numpy as np
from math import pi

OUT=Path(__file__).resolve().parents[1]/"project/demo/audio"
RATE=24000
RNG=np.random.default_rng(210258)
TAU=2*pi
RECORDS=[]

def time(seconds):
    return np.arange(round(seconds*RATE),dtype=float)/RATE

def noise(t,f1,f2):
    freq=np.fft.rfftfreq(len(t),1/RATE)
    spectrum=np.fft.rfft(RNG.standard_normal(len(t)))
    mask=1/(1+(freq/f2)**4)
    mask*=1/(1+(f1/np.maximum(.01,freq))**4)
    band=np.fft.irfft(spectrum*mask,n=len(t))
    return band/np.std(band)

def ping(t,f,seconds,attack=.004,detune=1.,air=.0):
    u=np.maximum(0.,t)
    env=(1-np.exp(-u/attack))*np.exp(-u/seconds)
    phase=TAU*f*u+air*np.sin(TAU*4.5*u)
    return env*(np.sin(phase)+.36*np.sin(phase*detune*2.01)+.21*np.sin(phase*3.82)+.12*np.sin(phase*5.83))

def droplet(t,f,length=.037):
    a=np.maximum(t,0)
    u=TAU*a*f*(.53+.46*np.exp(-a/.017))
    return (np.sin(u)+.25*np.sin(1.41*u))*(1.-np.exp(-a/.0009))*np.exp(-a/length)

def record(name,a,peak,group,loop=False):
    a=a-a.mean()
    if loop:
        # 两端以等功率重叠，留一个连续相位周期。最后再消除量化前的端点跳差。
        n=RATE//5
        phase=np.linspace(0.,pi*.5,n)
        a[:n]=a[-n:]*np.cos(phase)+a[:n]*np.sin(phase)
        a=a[:-n]
        a[-128:]+=(a[0]-a[-1])*np.linspace(0.,1.,128)**2
    else:
        a[:65]*=np.linspace(0.,1.,65)
        a[-780:]*=np.linspace(1.,0.,780)**2
    a=peak*a/max(abs(a))
    pcm=(np.clip(a,-1.,1.)*32767).round().astype("<i2")
    fp=OUT/("21_"+name+".pcm21")
    b=pcm.tobytes()
    assert max(abs(pcm))<32300 and abs(int(pcm[-1])-int(pcm[0]))<5
    fp.write_bytes(b)
    rec=dict(name=name,group=group,rate=RATE,channels=1,loop=loop,seconds=len(a)/RATE,
        rms=float(np.sqrt(np.mean(a*a))),peak=float(max(abs(a))),edge_delta=int(pcm[-1])-int(pcm[0]),sha256=hashlib.sha256(b).hexdigest())
    RECORDS.append(rec)
    print("%-8s %6.3fs  峰 %.3f  均方根 %.3f  端点差 %d  %s"%(name,rec["seconds"],peak,rec["rms"],rec["edge_delta"],group))

def render():
    t=time(6.2)
    current=.4*noise(t,97,850)+.095*noise(t,1650,5000)
    current*=.69+.12*np.sin(.72*TAU*t)+.1*np.cos(.36*TAU*t)
    for k in range(87):
        current+=droplet(t-RNG.uniform(0,6.06),RNG.uniform(570,3070),RNG.uniform(.014,.045))*RNG.uniform(.044,.36)
    record("water",current,.55,"环境",True)
    t=time(5.2)
    foam=noise(t,86,680)*.64+noise(t,850,4560)*.32+noise(t,4670,8600)*.042
    foam*=1+.096*np.sin(2.71*t)+.068*np.cos(3.72*t)
    record("falls",foam,.59,"环境",True)
    t=time(4.2)
    cavern=.49*noise(t,110,462)+.26*noise(t,548,980)+np.sin(t*TAU*165)*.17+.057*np.cos(t*TAU*247.5)
    record("stone",cavern,.35,"环境",True)
    t=time(18.2)
    music=np.zeros_like(t)
    for offset,freq,gain,decay in [(.49,220,.54,1.36),(1.42,329.628,.26,1.5),(2.75,369.994,.33,1.17),
            (3.14,440,.2,2.13),(6.86,246.942,.49,1.24),(7.29,293.665,.38,1.52),(8.77,329.628,.31,2.01),
            (11.72,146.832,.63,1.93),(12.26,293.665,.19,1.86),(13.16,440,.18,1.04),(14.25,220,.27,1.68)]:
        music+=gain*ping(t-offset,freq,decay,.022,1.00082,.044)
        music+=gain*.15*ping(t-offset-.39,freq*.998,decay,.094,1.0014,.04)
    record("song",music,.55,"乐音",True)
    for name,hz,dur in [("click",812,.24),("plank",173,.31),("sand",236,.29),("lift",398,.59)]:
        t=time(dur)
        pick=noise(t,278,2456)*.23*np.exp(-t/.024)+ping(t,hz,.046)
        if name=="lift":
            for ix in range(5):pick+=.29*ping(t-.08*ix-.03,159+ix*38,.054)+.26*droplet(t-.05*ix-.23,1873-ix*167)
        if name=="sand":pick=pick*.12+noise(t,320,5400)*np.exp(-t/.048)*.58
        if name=="plank":pick+=.45*ping(t-.049,118,.05)
        record(name,pick,.49,"动作")
    for name,secs in [("splash",.44),("drop",.89)]:
        t=time(secs)
        a=noise(t,447,5620)*(.19 if name=="splash" else .36)*np.exp(-t/.10)
        a+=droplet(t-.017,420 if name=="splash" else 246,.069)
        for i in range(16):
            a+=droplet(t-RNG.uniform(.035,secs*.67),RNG.uniform(620,2410),.026)*.263
        record(name,a,.69,"动作")
    t=time(3.61)
    hiss=noise(t,2300,7200)*(.06+.036*np.sin(t*13.)**2)*np.minimum(t*1.8,1.)
    hiss+=.77*ping(t-.003,275,.064)+.49*ping(t-.172,184,.07)+.13*noise(t,240,1475)
    for i in range(33):hiss+=droplet(t-RNG.uniform(.23,3.47),RNG.uniform(412,1199),.022)*.102
    record("steam",hiss,.49,"动作")
    for name,notes,secs in [("chime",[554.365,830.609],1.48),("ready",[440.,659.255,880.],1.74),
                            ("meal",[329.628,440.,493.883,659.255,880.],2.31),("echo",[164.814,220.,293.665],2.69)]:
        t=time(secs)
        a=np.zeros_like(t)
        for j,freq in enumerate(notes):
            when=(.16 if name!="echo" else .41)*j
            a+=ping(t-when,freq,.37+.08*j,.006,.999,.016)/(1+j*.32)
            a+=ping(t-when-.16,freq*1.003,.413,.063,1.003,.023)*.21
        record(name,a,.56,"动作")

if __name__=="__main__":
    OUT.mkdir(parents=True,exist_ok=True)
    render()
    (OUT.parents[2]/"sources/21_audio.json").write_text(json.dumps(RECORDS,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
