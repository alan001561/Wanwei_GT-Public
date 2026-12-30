"""蓝沿碗上的两记木筷和隔水的回答。由衰减谐振和短暂的木击声合成。"""
from pathlib import Path
import numpy as np,wave
root=Path(__file__).resolve().parents[1]/'jobs/01_assembly/project/voyage/liuhuo'
rng=np.random.default_rng(52)
rate=44100
def sound(key,counts):
    seq=np.zeros(int((counts[-1][0]+1.3)*rate))
    for moment,hz,v in counts:
        for at,amp in [(0,1),(.092,.11),(.197,.043),(.399,.023)]:
            t=np.arange(0,.85,1/rate)
            pulse=(1-np.exp(-t*2778))*sum(a*np.sin(t*np.pi*2*hz*f)*np.exp(-t/d) for a,f,d in [(1,1,.138),(.35,1.41,.095),(.285,2.515,.191),(.221,3.66,.093),(.124,.48,.041)])
            pulse+=.36*rng.normal(0,.78,len(t))*np.exp(-t*280)+.44*np.sin(2*np.pi*411*t)*np.exp(-t*97)
            index=round((moment+at)*rate)
            seq[index:index+len(pulse)]+=pulse*v*amp
    with wave.open(str(root/(key+'.wav')),'w') as w:
        w.setparams((1,2,rate,0,'NONE','not compressed'))
        w.writeframes(np.asarray(seq/np.max(np.abs(seq))*21700,dtype='<i2').tobytes())
sound('answer',[(.26,1104,.98),(.536,1113,.86),(1.94,892,.84)])

def short_fx(kind):
    # 固定种子的短音，不依赖录音或网络素材。
    t=np.arange(0,.305,1/rate);dry=rng.normal(0.,1.,len(t));v=0.*t
    if kind=='plop':
        for at,vol,f in [(0,1.,346),(.045,.31,716),(.088,.198,568)]:
            x=np.maximum(0.,t-at);v+=vol*(1-np.exp(-x*723))*np.exp(-x*31.)*(np.sin(2*np.pi*(f*x+882*x**2))+.36*np.sin(2*np.pi*(1.37*f*x+1540*x**2))+.19*dry)
    else:
        for hz,w,d in [(327,1.,33),(728,.72,49),(1261,.59,72),(1711,.2,108)]:
            v+=w*np.exp(-t*d)*np.sin(2*np.pi*hz*t)
        v=(v+.73*dry*np.exp(-t*105))*(1-np.exp(-t*3200))
    with wave.open(str(root/(kind+'.wav')),'w') as w:
        w.setparams((1,2,rate,0,'NONE','not compressed'))
        w.writeframes(np.asarray(v/np.max(np.abs(v))*15500,dtype='<i2').tobytes())
short_fx('plop');short_fx('mould')
