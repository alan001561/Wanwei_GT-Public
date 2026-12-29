# -*- coding: utf-8 -*-
"""原创单声道器鸣、脚步、泉流与水边弦音。原始 24 kHz PCM，循环以同一组相位跨界。"""
from pathlib import Path
import numpy as np
import math, json, zlib, struct
JOB=Path(__file__).resolve().parents[2]
ART=JOB/'project/districts/glass_deep/39_bronzespring/art'
SR=24000
rg=np.random.default_rng(390177)
tau=np.pi*2
def axis(span):return np.arange(round(span*SR))/SR
def grain(sec,high,low):
    n=round(sec*SR)
    f=np.fft.rfftfreq(n,1./SR)
    white=np.fft.rfft(rg.normal(size=n))
    shape=(1-np.exp(-np.square(f/low)))*np.exp(-np.square(f/high))
    v=np.fft.irfft(white*shape,n)
    return v/np.std(v)
def decay(t,rate,rise=.006):
    return (1-np.exp(-t/rise))*np.exp(-t*rate)
def modal(t,freq,slow=3.5,wood=False):
    over=[(1.,1.),(1.993,.44),(3.103,.19),(4.08,.072),(5.861,.048)] if wood else [(1.,1.),(1.008,.19),(2.171,.524),(3.369,.277),(4.736,.107)]
    s=t*0
    for k,a in over:
        if freq*k>8800:continue
        s+=np.sin(tau*freq*k*t)*a*decay(t,slow*(.814+.186*k),.013 if wood else .0026)
    return s
def sprinkle(t,f):
    return np.sin(tau*f*(t+2.14*t*t))*decay(t,47.,.0015)
def add(buf,sound,at,vol=1.):
    i=int(round(at*SR))
    j=min(len(buf)-i,len(sound))
    buf[i:i+j]+=sound[:j]*vol
    if j<len(sound):buf[:len(sound)-j]+=sound[j:]*vol
def constant(t,f,span):
    return np.sin(tau*round(f*span)/span*t)
def pool(sec,small=False):
    t=axis(sec)
    sound=grain(sec,1840 if small else 930,268)*.22
    sound+=grain(sec,6290 if small else 3800,1540)*.028
    sound*=.85+.116*constant(t,.492,sec)+.064*constant(t,1.212,sec)
    for j in range(int(sec*(87 if small else 43))):
        f=rg.uniform(562,2610) if small else rg.uniform(319,1640)
        add(sound,sprinkle(axis(.154),f),rg.uniform(.001,sec),rg.uniform(.053,.486))
    return sound
def pluck(sec):
    s=axis(sec)*.0
    # 三个应答短句，以五度空弦衬底，最后一个泛音延入起始的留白。
    for i,(start,pitch,volume) in enumerate([(0,0,.34),(.62,7,.47),(1.017,9,.23),(2.24,12,.413),(3.357,14,.274),
        (4.32,19,.329),(6.833,9,.303),(7.44,7,.219),(8.01,4,.377),(9.796,2,.19),
        (11.174,0,.39),(12.33,7,.238),(13.216,12,.418),(14.41,16,.267),
        (15.76,14,.21),(16.334,9,.253),(17.33,7,.346),(18.813,2,.271),(19.417,0,.339)]):
        f=196*2**(pitch/12)
        t=axis(3.86)
        note=modal(t,f,2.628 if i%4 else 1.997,True)
        note+=.204*modal(t,f*1.994,4.116,True)
        add(s,note,start,volume)
        add(s,note,(start+.328)%sec,volume*.172)
        if i%5==0:add(s,modal(t,f*.5,1.911,True),start,.196)
    return s
def action(w):
    t=axis(w)
    return np.zeros_like(t),t
def export(key,data,peak,loop=False):
    if not loop:
        ramp=min(480,len(data)//4)
        data[-ramp:]*=np.linspace(1,0,ramp)
        data[:29]*=np.linspace(0,1,29)
    data=np.nan_to_num(data)
    centered=data-np.mean(data) if loop else data
    normal=centered*peak/max(abs(centered))
    pcm=np.rint(normal*32767).astype('<i2')
    assert max(abs(pcm))<32766 and np.isfinite(data).all()
    rms=float(np.mean(normal**2)**.5)
    delta=abs(float(normal[0]-normal[-1]))
    q99=float(np.percentile(abs(np.diff(normal)),99.99))
    assert rms>.002 and (not loop or delta<q99+.001)
    blob=struct.pack('<4sIII',b'S39A',SR,len(pcm),int(loop))+zlib.compress(pcm.tobytes(),7)
    path=ART/('39_'+key+'.39snd')
    path.write_bytes(blob)
    actual=zlib.decompress(path.read_bytes()[16:])
    assert pcm.tobytes()==actual
    print('%-9s %7.3f 秒  峰值 %.3f  有效值 %.5f  首尾差 %.6f  相邻差 P99.99 %.6f  循环 %s'%(key,len(pcm)/SR,peak,rms,delta,q99,'是' if loop else '否'))
def build():
    export('spring',pool(6.4),.67,True)
    export('cascade',pool(3.72,True),.72,True)
    export('string',pluck(21.6),.624,True)
    for name,tone,f,span in [('turn',6.94,327,.76),('select',8.31,979,.401),('lift',5.13,659,.914),('note',5.19,735,.913),('deny',7.94,246,.528),('read',6.33,587,.771)]:
        arr,t=action(span)
        arr+=modal(t,f,tone,name in ['deny','read'])*.41
        if name=='turn':
            arr+=grain(span,3402,508)*decay(t,27.4)*.37
            add(arr,modal(axis(.402),f*1.32,14.),.132,.336)
        export(name,arr,.65)
    for key,dur,k in [('pour',1.37,1.),('simmer',.733,.81),('fire',.593,.663),('bath',1.413,.883)]:
        arr,t=action(dur)
        if key!='fire':
            for j in range(72):
                start=rg.uniform(.0,dur*.771)
                add(arr,sprinkle(axis(.12),rg.uniform(412,1431)*(1+start*.465)),start,.44)
        arr+=grain(dur,2430*k,358*k)*(.27+np.sin(t/dur*np.pi*1.33)*.182)
        arr*=np.minimum(1,t*18)*np.minimum(1,(dur-t)*4.6)
        export(key,arr,.613)
    arr,t=action(3.019)
    for at,f in [(0.,392.),(.158,587.33),(.389,783.99),(.782,987.7)]:
        note=modal(axis(3.014-at),f,3.11)
        add(arr,note,at,.368)
    export('serve',arr,.744)
    for key,wet in [('step',False),('splash',True)]:
        t=axis(.285)
        arr=decay(t,28.,.0041)*(grain(.285,935,158)+np.sin(tau*(146*t-65*t*t))*.631)
        arr+=grain(.285,7148,1012)*decay(t,36.,.006)*.19
        if wet:
            for i in range(9):add(arr,sprinkle(axis(.126),rg.uniform(718,1869)),rg.uniform(0,.086),.323)
        export(key,arr,.572)
if __name__=='__main__':build()
