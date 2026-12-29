"""绯角石庭声作。无采样、无 MIDI 输入。频率为 Hz，时间为秒。"""
from pathlib import Path
import numpy as np
import struct, math, json
BASE=Path(__file__).resolve().parent.parent
OUT=BASE/'project'/'districts'/'glass_deep'/'33_flamehorn'
SR=24000
rng=np.random.default_rng(330335)
tau=2*np.pi
score={}
def timecode(length):return np.arange(round(length*SR))/SR
def tap(sec):return np.zeros(round(SR*sec))
def window(t,attack,decay,release=.042):
    return (1-np.exp(-t/attack))*np.exp(-t/decay)*np.clip((t[-1]-t)/release,0,1)**1.61
def noise(t,center,width):
    f=np.fft.rfftfreq(len(t),1/SR)
    mask=np.exp(-.5*((f-center)/width)**2);mask[0]=0.
    raw=np.fft.irfft(mask*np.exp(1j*tau*rng.random(len(f))),n=len(t))
    return raw/np.std(raw)
def put(out,x,at,gain=1.):
    p=int(round(at*SR))%len(out);n=min(len(x),len(out)-p)
    out[p:p+n]+=x[:n]*gain
    if n<len(x):out[:len(x)-n]+=x[n:]*gain
def pluck(freq,life=1.38,mode='silk'):
    t=timecode(life);out=np.zeros_like(t)
    partial={'silk':[(1,1),(2,.42),(3.016,.281),(4.02,.143),(5.013,.074),(6.08,.054)],'clay':[(1,1),(1.433,.41),(2.284,.26),(3.21,.17),(5.08,.036)],'rim':[(1,1),(2.011,.32),(2.753,.21),(4.619,.167),(5.418,.082)],'wood':[(1,1),(2.07,.26),(2.772,.12),(4.31,.066)]}[mode]
    for j,(ratio,g) in enumerate(partial):
        phase=freq*ratio*t+.124*ratio*(1.-np.exp(-t/.027))
        out+=g*np.sin(tau*phase)*window(t,.0017+.00038*j,life/(3.21+j*.657))
    if mode=='silk':out+=.089*noise(t,2217,658)*window(t,.0011,.02)
    if mode=='wood':out+=.25*noise(t,703,572)*window(t,.0004,.047)
    return out

def flute(freq,life):
    t=timecode(life)
    phase=t*freq+.052*np.sin(tau*4.9*t)-.38*(1.-np.exp(-t/.085))
    vib=.062*noise(t,1163,443)+np.sin(tau*phase)+.147*np.sin(2*tau*phase+.28)+.067*np.sin(3*tau*phase)
    return vib*window(t,.142,life*.817,.28)*(.916+.084*np.cos(tau*4.9*t))

def glide(start,end,life,rough=False):
    t=timecode(life)
    a=start*t+(end-start)*t*t/(2*life)
    return (np.sin(tau*a)+.194*np.sin(2.08*tau*a)+(.264 if rough else .049)*noise(t,747,511))*window(t,.009,life*.546,.062)

def compose(items,length,mode='silk'):
    out=tap(length)
    for start,f,g in items:put(out,pluck(f,min(1.613,length-start),mode),start,g)
    return out

def save(name,samples,loop=False,db=-4.,echo=.102):
    y=samples.astype(float)
    for delay,vol in [(.043,1),(.099,.526),(.211,.414),(.313,.266)]:
        lag=int(delay*SR)
        if lag>=len(y):continue
        if loop:y+=np.roll(samples,lag)*echo*vol
        else:y[lag:]+=samples[:-lag]*echo*vol
    y-=np.mean(y)
    if not loop:
        n=min(len(y)//4,round(SR*.013));y[-n:]*=np.linspace(1,0,n);y[:24]*=np.linspace(0,1,24)
    y=np.tanh(y*(1.2/max(abs(y))))*(10**(db/20))
    raw=np.round(y*32760).astype('<i2')
    score[name]=(raw,loop)

def world():
    t=timecode(16)
    s=.171*noise(t,116,34)+.064*noise(t,232,82)+.035*noise(t,1139,791)
    s*=.863+.106*np.sin(tau*t/8)+.119*np.sin(tau*5*t/16)
    for j in range(57):
        f=rng.uniform(583,1790);u=rng.uniform(0,16)
        put(s,glide(.61*f,f,.084),u,rng.uniform(.043,.173))
    for i in [0,8,12]:put(s,pluck([294,440,587][i//4%3],2.453,'clay'),i+.7,.049)
    save('cavern',s,True,-5,.224)
    t=timecode(6);stream=.21*noise(t,964,617)+.1*noise(t,2070,574)
    for k in range(96):put(stream,glide(629+rng.uniform(-119,262),rng.uniform(1132,2204),.106),rng.uniform(0,6),rng.uniform(.036,.24))
    save('water',stream,True,-5)
    t=timecode(5);fire=noise(t,183,94)*.424+noise(t,817,591)*.086
    for i in range(112):
        q=timecode(rng.uniform(.043,.086));pop=noise(q,2217,1432)*window(q,.0008,.012,.007)
        put(fire,pop,rng.uniform(0,5),rng.uniform(.11,.941))
    save('fire',fire,True,-4,.072)
    # 《九盏归席》32 秒四句。末句的余音卷回起句。
    piece=tap(32);notes=[146.832,164.814,195.998,220,246.942,293.665,329.628,391.995,440,493.883,587.33,659.255]
    for bar,root in enumerate([0,2,3,0,2,1,3,0]):
        for beat,offset in [(0,0),(1.493,3),(2.01,5),(3.239,4)]:
            x=notes[root+offset];put(piece,pluck(x,2.35),bar*4+beat,.256 if beat==0 else .136)
        put(piece,pluck(notes[root]/2,3.766,'clay'),bar*4,.177)
    for t,k,w in [(1,5,1.32),(2.37,7,.78),(3.18,8,1.87),(5.221,7,.873),(6.191,5,1.374),(9.02,8,1.113),(10.22,9,.72),(11,10,2.31),(13.41,8,1.589),(17,7,1.62),(18.641,5,1.857),(21.1,3,1.081),(22.31,5,.827),(23.132,7,1.412),(25,8,.771),(25.786,7,.88),(26.734,5,2.76)]:
        put(piece,flute(notes[k],w),t,.234)
    save('music',piece,True,-3.5,.213)
world()
# 六个不同音高轮廓在前摇开始即刻播放，尾部留给落足。
for j,(a,b) in enumerate([(246.94,196),(220,329.63),(293.66,220),(392,493.9),(329.63,293.66),(196,392)]):
    cue=tap(.891)
    put(cue,glide(a,b,.627,True),.026,.459)
    for i in range(1+(j%3)):
        put(cue,pluck(b*(1.51 if i%2==0 else 2.),.31,'wood'),.038+.175*i,.58)
    save('warn'+str(j),cue)
for name,a,b,mode in [('right',391.99,587.33,'clay'),('coal',493.88,739.99,'rim'),('sip',293.67,440,'clay'),('change',391.99,659.26,'wood'),('guide',493.88,587.33,'rim'),('story',329.63,440,'silk'),('parry',880,1318.51,'rim'),('open',659.26,440,'rim'),('molt',196,392,'clay'),('retry',220,440,'wood'),('pet',493.88,659.26,'silk'),('rest',293.66,587.33,'clay')]:
    save(name,compose([(0,a,1.),(.112,b,.754)],.746,mode))
for name,freq in [('impact',171),('hurt',117),('guard',246.94),('counter',329.63),('danger',103),('final_impact',196),('failed',87),('step',164.81)]:
    s=pluck(freq,.463,'wood')+.389*glide(2.29*freq,.52*freq,.463,True)
    if name in ('impact','counter','guard','final_impact'):s+=.417*pluck(freq*3.176,.463,'rim')
    save(name,s)
for name,life,freq,band in [('cut_prep',.14,669,343),('cut',.284,1763,745),('string_prep',.298,1344,84),('loose',.29,2084,601),('dash',.33,1087,766),('evade',.254,2337,841)]:
    t=timecode(life);s=noise(t,freq,band)*np.sin(np.pi*t/life)**1.49
    if name=='loose':s+=1.3*glide(921,188,life)
    if name=='string_prep':s+=.921*glide(219,607,life)
    save(name,s)
save('light',compose([(0.,293.665,.83),(.131,391.995,.67),(.272,440,.61),(.57,587.33,.76),(.882,880,.426)],2.687),False,-4,.226)
save('settled',compose([(0,391.99,.81),(.23,329.63,.818),(.387,293.665,.879)],2.07,'clay'))
save('end',compose([(0,493.88,.667),(.254,440,.554),(.51,293.665,.96)],2.1))
metrics=[]
with open(OUT/'33_sound.bin','wb') as f:
    f.write(b'F33S'+struct.pack('<II',SR,len(score)))
    for name,(raw,loop) in score.items():
        assert np.max(np.abs(raw))<32766 and np.std(raw)>70
        n=name.encode('ascii');f.write(struct.pack('<I',len(n))+n+struct.pack('<II',len(raw),loop)+raw.tobytes())
        s=raw.astype(float)/32768;dv=abs(float(s[0]-s[-1]));sl=float(np.std(np.diff(s)))
        freq=np.fft.rfftfreq(len(raw),1/SR);power=np.abs(np.fft.rfft(s))**2
        mid=float(np.sum(power[(freq>=300)&(freq<=4500)])/np.sum(power))
        if loop:assert dv<5*sl,(name,dv,sl)
        metrics.append(dict(key=name,frames=len(raw),seconds=round(len(raw)/SR,6),loop=loop,peak=round(float(np.max(abs(s))),5),rms=round(float(np.sqrt(np.mean(s*s))),5),seam_jump=round(dv,6),slope_rms=round(sl,6),mid_band_share=round(mid,4)))
(BASE/'proof'/'33_audio_audit.json').write_text(json.dumps(dict(sample_rate=SR,channels=1,bits=16,count=len(metrics),clips=metrics),indent=1),encoding='utf8')
print('33_AUDIO',len(metrics),round(sum(m['seconds'] for m in metrics),3),'s',sum(m['loop'] for m in metrics),'loops')
