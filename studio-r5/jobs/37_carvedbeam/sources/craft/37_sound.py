"""百榫悬廊原创单声道音频。模态木敲、铜枢、拨弦与岩腹水声，完全离线合成。"""
import numpy as np
from paths37 import *
import math

SR=24000
AUDIO=AREA/'37_sound'
AUDIO.mkdir(exist_ok=True)
rng=np.random.default_rng(374521)
def seconds(t):
    return np.arange(round(SR*t))/SR
def wind(t,mid,spread,wall=.9):
    n=rng.standard_normal(t.size)
    f=np.fft.rfftfreq(len(n),1/SR)
    spec=np.exp(-((f-mid)/spread)**2)*np.clip(f/56,0,1)
    out=np.fft.irfft(np.fft.rfft(n)*spec,n=t.size)
    return out/np.std(out)*wall
def impact(f,life,partials,texture=1.0):
    t=seconds(life)
    excite=(1-np.exp(-t*3700))*np.exp(-t*43)
    y=wind(t,1200,1460)*.147*excite*texture
    for i,(r,amp,decay) in enumerate(partials):
        y+=np.sin(2*np.pi*(f*r*t+.007*np.sin(t*41)))*amp*np.exp(-t*decay)*(1-np.exp(-t*(740+i*51)))
    return y
wood=[(1,.869,17),(1.59,.59,28),(2.712,.21,19),(3.92,.243,42),(6.71,.081,56)]
metal=[(1,.8,4.6),(1.021,.33,7),(2.758,.427,5.41),(4.22,.22,12),(5.31,.053,8)]
stone=[(1,.319,22),(1.41,.21,34),(1.76,.192,41),(2.71,.13,61)]
def add(y,x,t,gain=1):
    start=round(SR*t)
    ids=(np.arange(len(x))+start)%len(y)
    y[ids]+=x*gain
def pluck(f):
    t=seconds(3.28)
    y=wind(t,2301,1322)*np.exp(-t*76)*.129
    for h in range(1,12):
        pitch=f*h*(1+.000208*h*h)
        a=np.sin(h*.673)*.827/(h**1.17)
        env=np.exp(-t*(1.8+.271*h))*(1-np.exp(-t*136))
        y+=np.sin(2*np.pi*pitch*t+.108*np.sin(t*24)+np.exp(-t*37)*.42)*a*env
    return y
def repeat_guard(y):
    # 所有循环的微分和首尾幅度必须连续。每端 4 毫秒窗消除音频设备拼接差。
    n=int(SR*.004)
    y[:n]*=np.linspace(0,1,n)
    y[-n:]*=np.linspace(1,0,n)
    return y
def build():
    pack={}
    t=seconds(15)
    y=wind(t,172,221)*(.19+.033*np.sin(t*2*np.pi/5))+.038*wind(t,1108,816)
    y+=wind(t,3121,1260)*.027
    for k in range(31):
        sec=rng.random()*15
        f=rng.uniform(496,1347)
        a=seconds(.314)
        v=np.sin(2*np.pi*f*(a-.00132*np.exp(-a*93)))*np.exp(-29*a)*(1-np.exp(-520*a))
        add(y,v,sec,.14+rng.random()*.32)
        add(y,v,sec+.099,.132)
    pack['spring']=(y,True,.46)
    y=wind(t,986,1920)*.042+wind(t,311,445)*.044
    for j in range(270):
        add(y,impact(rng.uniform(341,1944),.123,stone,1.7),rng.uniform(0,15),rng.uniform(.024,.194))
    pack['rain']=(y,True,.51)
    y=np.zeros_like(seconds(26))
    for beat,note,vol in [(0,0,1),(1.16,7,.7),(1.48,9,.53),(2.92,14,.81),(4.16,9,.44),
          (6.91,-5,.89),(7.33,2,.51),(9.12,7,.66),(9.61,4,.62),(11.28,2,.41),
          (13.44,-3,.86),(14.42,4,.69),(15.22,9,.78),(16.79,12,.64),(17.11,14,.56),
          (18.42,16,.448),(20.168,7,.67),(21.33,4,.41),(22.844,0,.91)]:
        a=pluck(220*2**(note/12))
        for j,(delay,gain) in enumerate(((0,.87),(.158,.14),(.318,.082),(.497,.036))):
            add(y,a,beat+delay,gain*vol)
    pack['song']=(y,True,.68)
    for k,notes in {
        'wood':[(0,345,wood,.7),(.088,495,wood,.531)],
        'foot':[(0,128,wood,.525),(.042,166,wood,.382)],
        'slate':[(0,164,stone,.695),(.032,254,stone,.57)],
        'join':[(0,311,wood,.81),(.128,463,wood,1),(.16,949,metal,.17)],
        'door':[(0,239,wood,.81),(.04,684,metal,.083),(.241,162,wood,.41)],
        'dinner':[(0,659,metal,.342),(.148,987,metal,.23),(.36,1318,metal,.177)],
        'turn':[(0,533,wood,.59),(.023,764,metal,.086)],
        'stop':[(0,287,metal,.595),(.218,430,metal,.274)]
    }.items():
        life=1.6 if k in ('dinner','stop') else .82
        y=np.zeros_like(seconds(life))
        for at,f,partial,v in notes:
            add(y,impact(f,life-at,partial,1.14 if k=='slate' else .78),at,v)
        pack[k]=(y,False,.63)
    # 分茶、饭钟、木梭、纸卷、揭封与落印按各台架行程配声。
    bell=[(1,.73,1.58),(1.012,.425,1.721),(2.43,.351,1.87),(3.902,.22,2.1),
          (5.229,.148,4.871),(6.813,.071,5.782),(8.071,.031,7.832)]
    y=impact(223,3.21,bell,.748)
    for at,hz,v in ((.724,895,.158),(1.129,1331,.068)):
        add(y,impact(hz,1.22,metal,.07),at,v)
    pack['chime']=(y,False,.63)
    y=np.zeros_like(seconds(1.43))
    t=seconds(.433)
    w=wind(t,1632,835)*np.sin(t*np.pi/.433)**.526
    add(y,w,.381,.072)
    for j in range(23):
        add(y,impact(633+j*18,.087,stone,.147),.403+j*.017,.253)
    add(y,impact(938,.81,metal),.597,.407)
    add(y,impact(369,.308,wood),1.11,.648)
    pack['tea']=(y,False,.525)
    y=np.zeros_like(seconds(1.251))
    for i,at in enumerate((0,.427,.653,1.059)):
        add(y,impact(287+i%2*76,.182,wood),at,.742)
    pack['thread']=(y,False,.54)
    t=seconds(.756)
    y=wind(t,1243,1184)*np.sin(np.pi*t/.756)**.864
    y*=.161+.063*np.sin(74*t)+.034*np.cos(137*t)
    add(y,impact(424,.158,wood),.59,.314)
    pack['paper']=(y,False,.48)
    y=np.zeros_like(seconds(1.191))
    add(y,impact(169,.411,wood),.039,.84)
    add(y,impact(628,.943,metal,.18),.12,.198)
    add(y,impact(273,.47,wood),.653,.55)
    pack['plum']=(y,False,.598)
    y=np.zeros_like(seconds(.644))
    add(y,impact(203,.398,wood),.143,.923)
    add(y,impact(593,.29,stone),.309,.27)
    pack['stamp']=(y,False,.61)
    return pack
report={}
for key,(y,loop,head) in build().items():
    y=repeat_guard(y-np.mean(y))
    y=y/np.max(abs(y))*head
    pcm=np.round(y*32767).astype('<i2')
    file=AUDIO/f'37_{key}.pcm37'
    file.write_bytes(pcm.tobytes())
    r=np.frombuffer(file.read_bytes(),dtype='<i2').astype(float)/32767
    assert abs(r).max()<.7 and r[0]==r[-1]==0 and math.isfinite(np.std(r))
    spec=abs(np.fft.rfft(r))**2
    hz=np.fft.rfftfreq(len(r),1/SR)
    report[key]=dict(sample_rate=SR,format='mono_s16le',samples=len(r),loop=loop,peak=round(float(max(abs(r))),4),
        rms_db=round(float(20*np.log10(np.std(r))),2),mid_band_share=round(float(spec[(hz>260)&(hz<4300)].sum()/sum(spec)),3),
        join_delta=int(pcm[0])-int(pcm[-1]))
    print(key,len(r),'samples',report[key]['rms_db'],'dBFS')
write_json(ROOT/'proof'/'37_sound_readback.json',report)
