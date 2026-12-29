"""原创环境录音替代方案。模态合成、带通水噪与原创短句，22.05 kHz 单声道分轨。"""
from stone26 import *

RATE=22050
randomizer=np.random.default_rng(266466)
tau=2*np.pi

def times(d):
    return np.arange(round(d*RATE),dtype='f8')/RATE
def band(t,f0,f1):
    f=np.fft.rfftfreq(len(t),1./RATE)
    s=randomizer.standard_normal(f.size)+1j*randomizer.standard_normal(f.size)
    s*=np.minimum(1.,(f/f0)**3)/np.maximum(1.,(f/f1)**3)
    a=np.fft.irfft(s,n=len(t))
    return a/max(.001,np.std(a))
def fall(t,rise,release):
    return np.exp(-t/release)*(1.-np.exp(-t/rise))
def pour_into(x,y,delay):
    start=round(RATE*delay)
    last=min(x.size,start+len(y))
    if start<last: x[start:last]+=y[:last-start]
def voice(pitch,life,mode='bowl'):
    t=times(life)
    profiles={
        'bowl':[(1,.9,1.),(2.713,.38,.62),(4.23,.14,.29),(6.031,.12,.21)],
        'bell':[(1.,.91,1.),(1.499,.38,.834),(2.41,.32,.83),(2.755,.15,.45),(4.128,.19,.32),(6.07,.095,.26)],
        'pluck':[(1.,1.,1.),(2.004,.32,.58),(2.983,.227,.464),(4.002,.244,.29),(5.007,.116,.22)],
        'wood':[(1.,1.,.79),(1.786,.493,.492),(3.132,.12,.47),(4.99,.09,.25)],
        'wind':[(1.,.83,1.),(1.999,.255,.866),(3.001,.072,.77)]}
    out=t*0.
    for k,(partial,gain,decay) in enumerate(profiles[mode]):
        if partial*pitch>RATE*.43: continue
        attack=.096 if mode=='wind' else .006 if mode=='bell' else .0024
        wave=np.sin(tau*partial*pitch*t+.047*np.sin(tau*4.51*t))
        out+=gain*wave*fall(t,attack,decay*life*.202)
        if mode in ['bell','bowl']:
            out+=gain*.21*np.sin(tau*(partial*pitch+1.27+.22*k)*t)*fall(t,.009,life*.169*decay)
    return out
def drop(p):
    t=times(.48)
    return (np.sin(tau*(t*p+2440*t**2))+.34*np.sin(tau*(1.61*p*t+3986*t**2)))*fall(t,.004,.065)+band(t,900,3300)*fall(t,.002,.014)*.169
def trail(x):
    out=x.copy()
    for dt,g in [(.043,.139),(.081,.105),(.144,.096),(.233,.063),(.364,.045)]:
        pour_into(out,x*g,dt)
    return out
def song():
    # 四段呼吸式节奏，空出水声与操作音。旋律和和声均由本组创作。
    music=times(32)*0.
    melody=[(0.,62),(1.5,69),(2.23,72),(3.,76),(4.75,74),(5.53,69),
           (8.,67),(9.46,65),(10.23,62),(11.069,60),(12.57,62),(13.54,67),
           (16.,69),(17.15,76),(18.,74),(20.128,79),(20.78,76),(22.1,72),
           (24.327,69),(25.25,65),(26.027,67),(26.793,62),(28.41,60),(29.013,62)]
    for i,(beat,n) in enumerate(melody):
        f=440*2**((n-69)/12)
        pour_into(music,voice(f,2.14,'pluck')*(.45+.11*cos(i*1.69)),beat+.146)
        if i%3==0: pour_into(music,voice(f*2,2.8,'bowl')*.084,beat+.179)
    for k,n in enumerate([38,41,43,38,45,41,43,38]):
        f=440*2**((n-69)/12)
        pour_into(music,voice(f,4.7,'wind')*.32,k*4)
        pour_into(music,voice(f*1.5,3.71,'wind')*.226,k*4+.179)
    return trail(music)

def tracks():
    r=randomizer
    t=times(14.)
    river=(band(t,75,440)*.649+.193*band(t,440,2230)+.062*band(t,2080,6710))*(.84+.13*np.sin(tau*t/7)+.04*np.sin(tau*5*t/14))
    for i in range(116):
        pour_into(river,drop(r.uniform(367,1183))*r.uniform(.053,.27),r.uniform(.22,13.43))
    yield 'river',river,True,.56
    t=times(8.3)
    spring=.014*band(t,420,2900)
    for dt,f in [(.322,994),(.783,767),(2.137,684),(3.301,883),(4.91,817),(4.997,567),(6.15,882),(7.25,732)]:
        pour_into(spring,drop(f),dt)
    yield 'spring',trail(spring),True,.67
    t=times(7)
    heat=.32*band(t,94,422)+.17*band(t,1222,3614)
    for j in range(57):
        u=times(.093)
        pour_into(heat,band(u,417,2374)*fall(u,.0007,r.uniform(.005,.017))*r.uniform(.3,1.4),r.uniform(.16,6.73))
    yield 'heat',heat,True,.49
    yield 'song',song(),True,.74
    yield 'bell',trail(voice(194.26,5.4,'bell')),False,.84
    yield 'dish',trail(voice(586,.86)+.32*voice(731,.86)),False,.73
    yield 'pick',voice(383,.457,'wood')+.48*voice(574,.457,'pluck'),False,.68
    yield 'wood',voice(248,.387,'wood'),False,.72
    t=times(.73)
    salt=band(t,1400,5500)*fall(t,.058,.17)*.32
    for i in range(36):
        pour_into(salt,voice(r.uniform(922,2440),.163,'bowl')*r.uniform(.06,.235),r.uniform(.01,.42))
    yield 'salt',trail(salt),False,.74
    t=times(1.07)
    pour=band(t,249,2241)*fall(t,.141,.211)*.48
    for j in range(25): pour_into(pour,drop(r.uniform(416,1257))*r.uniform(.126,.431),r.uniform(.05,.58))
    yield 'pour',pour,False,.73
    for name,p in [('step1',142),('step2',168)]:
        t=times(.288)
        step=fall(t,.002,.034)*(.87*np.sin(tau*p*t)+band(t,98,583)*.74+band(t,910,4931)*.193)
        pour_into(step,.31*band(t,775,2530)*fall(t,.006,.026),.069)
        yield name,step,False,.727
    for name,f in [('yes',721),('no',296)]:
        yield name,voice(f,.413,'wood')+.42*voice(f*1.496,.413,'bowl'),False,.641

def write():
    report={}
    with zipfile.ZipFile(OUT/'26_music.bin','w') as z:
        def save(filename,data):
            z.writestr(zipfile.ZipInfo(filename,(2026,12,27,0,0,0)),data,compress_type=zipfile.ZIP_DEFLATED,compresslevel=2)
        for name,x,loop,gain in tracks():
            x-=np.mean(x)
            # 仅乐句与离散事件回零。连续水声与炉火在周期频谱上构造，交叠接尾。
            if name in ['heat','river','spring']:
                k=round(.051*RATE)
                q=np.linspace(0,pi/2,k)
                x[:k]=x[-k:]*np.cos(q)+x[:k]*np.sin(q)
                x=x[:-k]
            else:
                k=min(len(x)//4,int(.11*RATE))
                x[-k:]*=np.linspace(1.,0.,k)**2
                x[:26]*=np.linspace(0.,1.,26)
            x*=gain/np.max(np.abs(x))
            value=(x*32767).round().astype('<i2')
            save('26_'+name+'.pcm',value.tobytes())
            fft=np.abs(np.fft.rfft(x))**2
            f=np.fft.rfftfreq(len(x),1/RATE)
            seam=abs(x[-1]-x[0])
            step95=np.quantile(np.abs(np.diff(x)),.999)
            assert not loop or seam < step95
            report[name]={'loop':loop,'samples':len(x),'rate':RATE,'mono':True,
                'peak':round(np.max(abs(x)),5),'rms':round(float(np.mean(x*x)**.5),5),
                'seam':round(seam,6),'step999':round(step95,6),
                'midband':round(float(fft[(f>300)&(f<4200)].sum()/fft.sum()),5)}
        save('26_sound.json',json.dumps(report,separators=(',',':')).encode())
    print(json.dumps(report,ensure_ascii=False,indent=2))
if __name__=='__main__': write()
