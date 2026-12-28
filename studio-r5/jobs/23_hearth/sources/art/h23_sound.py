"""原创单声道声场。音阶以整数周期闭合，短音在头尾回零。没有使用录音采样。"""
import math, sys, json, zlib, hashlib
from array import array
from pathlib import Path
from tempfile import NamedTemporaryFile
from random import Random
from math import sin,cos,pi,tau,exp
ROOT=Path(__file__).resolve().parents[2]
DEST=ROOT/'project/districts/glass_deep/23_hearth'
rate=22050
rng=Random(23109)

def note(samples,at,freq,length,level,fall=3.7,attack=.009,style=0,pitch=0):
    start=int(at*rate)
    n=int(length*rate)
    f=tau*freq
    for i in range(n):
        t=i/rate
        u=t/length
        env=min(1,t/attack,(1-u)*35)*exp(-u*fall)
        a=f*t*(1+pitch*u)
        if style==1:
            wave=sin(a+.025*sin(t*32))+.19*sin(a*2.01)+.088*sin(a*3.96)*exp(-t*14)
        elif style==2:
            wave=sin(a)+.51*sin(a*1.407)*exp(-t*9)+.34*sin(a*2.76)*exp(-t*12)
        elif style==3:
            wave=sin(a)+.24*sin(a*2)+.13*sin(a*3.02)+.11*sin(a*.498)
        else:
            wave=sin(a)+.31*sin(a*2.63)*exp(-t*21)
        samples[(start+i)%len(samples)] += level*env*wave

def fizz(v,at,length,amp,scale,grain=1):
    lead=lag=0.
    n=int(length*rate)
    start=int(at*rate)
    for i in range(n):
        lead+=(rng.uniform(-1,1)-lead)*scale
        lag+=(lead-lag)*scale*.19
        t=i/n
        v[(start+i)%len(v)] += amp*min(1,i/64)*((lead-lag)*grain+lag*.4)*(1-t)**2

def loop(name,t):
    v=array('d',[0.])*int(t*rate)
    if name=='market':
        for j in range(83):
            at=rng.random()*t
            fizz(v,at,.68+rng.random()*1.31,.25,.118)
            if j%5==1:
                note(v,at,360+rng.random()*410,.24,.064,6,.004,0,.43)
                note(v,at+.17,712+rng.random()*260,.19,.021,8,.005)
        for j in range(len(v)):
            u=tau*j/len(v)
            v[j]+=.034*sin(u*665+1.6*sin(u*3))+.011*sin(u*1104+1.1*cos(u*13))
    elif name=='fire':
        for j in range(110):
            at=t*rng.random()
            fizz(v,at,rng.uniform(.02,.17),.215,.67)
            if j%4:
                fizz(v,at,1.62,.33,.062)
            if j%7==0:
                note(v,at,232+rng.random()*260,.069,.095,8,.001,0,-.23)
    elif name=='strings':
        for step,pitch in [(0,293.665),(.62,369.994),(1.39,440.0),(2.99,554.365),(4.19,493.883),(5.18,440),(6.99,329.628),(7.54,369.994),(8.26,293.665),(11.2,220),(12.32,293.665),(13.41,329.628),(14.78,440),(15.53,493.883),(16.58,587.33),(18.27,493.883),(19.49,369.994),(20.82,293.665)]:
            note(v,step,pitch,2.56,.19,4.2,.012,1)
            note(v,step+.29,pitch*1.0008,2.33,.039,4.7,.025,1)
            note(v,step+.58,pitch*.9996,1.74,.018,5,.034,1)
        for j,f in enumerate([146.832,110,123.47,146.832,110,164.81,123.47,146.832]):
            note(v,j*3,f,4.34,.141,3.64,.103,3)
    return v

def cue(name):
    plan={
        'pick':[(.008,586,.35,.23,1),(.085,880,.43,.17,1)],
        'plate':[(0,330,.66,.155,2),(.07,440,.74,.17,1),(.19,660,.83,.135,2)],
        'sizzle':[(.03,122,.68,.16,3),(.48,330,.18,.064,2)],
        'feast':[(.01,293.66,1.23,.18,1),(.115,369.99,1.11,.19,1),(.24,440,1.3,.158,1),(.48,587.33,1.34,.149,1)],
        'move':[(0,157,.19,.12,3),(.081,249,.24,.105,3)],
        'pack':[(0,352,.22,.109,3),(.1,248,.33,.152,3)],
        'step':[(.018,109,.14,.14,0)],
        'bowl':[(0,492,.31,.17,2),(.05,754,.34,.083,2)]
    }[name]
    t=max(a+d for a,_,d,_,_ in plan)+.011
    if name=='sizzle': t=2.79
    v=array('d',[0.])*int(t*rate)
    for a,f,d,h,s in plan:
        note(v,a,f,d,h,5.3,.004,s)
    if name=='sizzle':
        for j in range(28):
            fizz(v,rng.random()*2.1,.68,.31,.69)
    elif name=='step':
        fizz(v,0,.12,.46,.16)
        fizz(v,.014,.085,.15,.51)
    else:
        fizz(v,0,.068,.19,.36)
    return v

def build():
    if (ROOT/'ready.json').is_file():
        raise RuntimeError('固定版不可原地重编，请在本组工作副本中执行。')
    assert sys.byteorder=='little' and array('h').itemsize==2
    output={}
    with NamedTemporaryFile('wb',dir=DEST,prefix='23_hearth_audio_',suffix='.next',delete=False) as f:
        staged=Path(f.name)
        f.write(b'H23A\x01\x00\x00\x00')
        for key,t in [('market',12),('fire',8),('strings',24)]+[(name,0) for name in ['pick','plate','sizzle','feast','move','pack','step','bowl']]:
            v=loop(key,t) if t else cue(key)
            peak=max(map(abs,v))
            gain=.71/peak
            result=array('h',[round(32766*gain*x) for x in v])
            if t:
                # 在连续循环中挑选过零且斜率低的自然截点，不截短混响尾部。
                cut=min(range(1,rate),key=lambda i:8*abs(result[i]-result[i-1])+abs(result[i])+abs(result[i-1]))
                result=result[cut:]+result[:cut]
            raw=result.tobytes()
            packed=zlib.compress(raw,6)
            output[key]=dict(rate=rate,bytes=len(raw),size=len(packed),offset=f.tell(),loop=bool(t),sha256=hashlib.sha256(raw).hexdigest())
            f.write(packed)
            print(key,'时长',round(len(v)/rate,4),'采样点',len(v),'峰值',max(map(abs,result)),'均方根',round(math.sqrt(sum(x*x for x in result)/len(result))),'边界差',abs(result[-1]-result[0]))
    with NamedTemporaryFile('w',dir=DEST,prefix='23_hearth_score_',suffix='.next',encoding='utf8',delete=False) as f:
        pending=Path(f.name)
        f.write(json.dumps(output,ensure_ascii=False,separators=(',',':')))
    staged.replace(DEST/'23_hearth.mix23')
    pending.replace(DEST/'23_hearth.score23')
if __name__=='__main__':
    build()
