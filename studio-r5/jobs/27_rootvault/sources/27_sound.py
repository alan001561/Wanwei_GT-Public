"""单声道手边动作、立体声地下水与原创陶盏短调。全部从数值合成。"""
from rv27_mesh import *
import wave
SR=24000
rng=np.random.default_rng(270417)
report=[]
def samples(seconds):return int(round(seconds*SR))
def time_line(seconds):return np.arange(samples(seconds),dtype=np.float64)/SR
def gain_env(t,a,d):return (1-np.exp(-t/a))*np.exp(-t/d)
def sound_noise(t,f,spread=.85):
    # 周期噪声块避免接缝处的宽带不连续
    bins=np.fft.rfftfreq(t.size,1/SR)
    window=np.exp(-.5*((bins-f)/(f*spread))**2)*(1-np.exp(-bins/120))
    raw=np.fft.rfft(rng.standard_normal(t.size))*window
    signal=np.fft.irfft(raw,n=t.size)
    return signal/np.std(signal)
def resonance(t,f,d=.38,hard=.42):
    out=np.zeros_like(t)
    for i,(ratio,amount) in enumerate([(1,1),(2.013,hard),(2.995,.31*hard),(4.115,.22*hard),(6.017,.087*hard)]):
        if f*ratio>9700:continue
        phase=tau*f*ratio*t+.83*np.sin(5*t)*np.exp(-t)
        out+=amount*np.sin(phase)*gain_env(t,.003+d*.004,d/(1+i*.57))
    return out
def drop(t,f):
    return np.sin(tau*(f*t+f*4.5*t**2))*gain_env(t,.0013,.026)+.21*sound_noise(t,1700,.51)*gain_env(t,.003,.016)
def add_at(track,unit,seconds,level=1.,pan=0.,loop=False):
    start=samples(seconds)
    if track.ndim==2:unit=unit[:,None]*np.array([math.sqrt((1-pan)/2),math.sqrt((1+pan)/2)])
    if loop:
        track[(np.arange(unit.shape[0])+start)%len(track)]+=unit*level
    elif start<len(track):
        size=min(len(track)-start,len(unit))
        track[start:start+size]+=unit[:size]*level
def echo(track,loop=False):
    source=track.copy()
    for k,sec in enumerate((.045,.071,.113,.168,.255,.318,.406,.527,.69,.813,.973)):
        m=samples(sec)
        wet=np.roll(source,m,axis=0)
        if not loop:wet[:m]=0
        if track.ndim==2 and k%2:wet=wet[:,::-1]
        track+=wet*(.19*math.exp(-sec*2.62))
    return track
def save(key,data,peak,loop=False):
    data-=np.mean(data,axis=0)
    if not loop:
        data[:96]*=np.linspace(0,1,96)
        data[-430:]*=np.linspace(1,0,430)
    else:
        # 周期首尾有共同零点，消除驱动重开时的跳变
        data[:69]*=np.sin(np.linspace(0,pi/2,69))[:,None]
        data[-69:]*=np.sin(np.linspace(pi/2,0,69))[:,None]
    data*=peak/max(1.e-8,np.max(np.abs(data)))
    data=np.clip(data,-.999,.999)
    pcm=(data*32767.).round().astype('<i2')
    channels=1 if pcm.ndim==1 else 2
    filename='27_snd_'+key
    with wave.open(str(TEMP/(filename+'.wav')),'wb') as file:
        file.setnchannels(channels);file.setsampwidth(2);file.setframerate(SR)
        file.writeframes(pcm.tobytes('C'))
    mono=np.mean(data,axis=1) if channels>1 else data
    db=20*np.log10(np.sqrt(np.mean(mono**2)))
    bins=np.fft.rfftfreq(len(mono),1/SR)
    fft=np.abs(np.fft.rfft(mono))**2
    phone=np.sum(fft[(bins>=310)&(bins<4200)])/np.sum(fft)
    edge=int(np.max(np.abs(pcm[0].astype(int)-pcm[-1].astype(int))))
    assert edge==0 and -58<db<-5 and np.isfinite(mono).all()
    stat=dict(key=filename,frames=int(len(data)),rate=SR,channels=channels,peak_pcm=int(np.max(np.abs(pcm))),fold_rms_dbfs=round(db,2),mid_band_ratio=round(phone,4),edge_difference=edge)
    report.append(stat)
    print(key,round(len(data)/SR,2),'秒',channels,'声道 峰值',stat['peak_pcm'],'折单声道',stat['fold_rms_dbfs'],'dBFS')

def water_loop():
    t=time_line(16);out=np.zeros((t.size,2))
    bed=sound_noise(t,195,.58)
    for j in range(2):
        mod=.86+.08*np.sin(tau*t/8+j)+.075*np.sin(tau*t*3/16+j)
        out[:,j]=.11*bed+.045*sound_noise(t,380,.36)+(.056*sound_noise(t,1350,.47)+.02*sound_noise(t,3800,.29))*mod
    for k in range(126):
        add_at(out,drop(time_line(.208),rng.uniform(444,2015)),rng.uniform(0,16),rng.uniform(.053,.41),rng.uniform(-.8,.8),True)
    for s,f in [(2.9,566),(8.3,841),(12.96,878),(13.17,656)]:
        add_at(out,resonance(time_line(1.91),f,.34,.39),s,.143,rng.uniform(-.64,.66),True)
    save('loop_rill',echo(out,True),.58,True)
def music_loop():
    # 三句各八拍、尾句留两拍呼吸。自写旋律和低音点，不使用采样库
    beats=32
    t=time_line(beats);out=np.zeros((t.size,2))
    notes=[(0,62),(1.5,69),(2,71),(3.25,74),(4.75,71),(6,69),
           (8,64),(8.75,66),(10.5,69),(12,76),(13,74),(14.25,69),
           (16,71),(17.75,74),(18.5,78),(20,76),(21,69),(21.75,66),(23,64),
           (24.5,62),(26,66),(27,69),(29,62)]
    for j,(s,n) in enumerate(notes):
        f=440*2**((n-69)/12)
        voice=resonance(time_line(3.44),f,.59+.12*cos(j),.37)
        add_at(out,voice,s,.42+.17*cos(j*2.91),.52*sin(j*.41),True)
        add_at(out,voice,s+.33,.059,-.74*sin(j),True)
    for s,n in [(0,50),(4,45),(8,47),(12,52),(16,47),(19.5,50),(24,45),(28,50)]:
        f=440*2**((n-69)/12)
        tt=time_line(6.66)
        drone=(np.sin(tau*f*tt)+.44*np.sin(tau*2*f*tt+.52*np.sin(tt*3.4))+.137*np.sin(tau*f*3.006*tt))*gain_env(tt,.146,1.35)
        add_at(out,drone,s,.37,.19*cos(s),True)
    save('loop_cup',echo(out,True),.67,True)
def actions():
    for key in ('leaf','soil','water','step','paper','wood','tea','harvest','chime','fail','share','plant'):
        t=time_line(.52 if key in ('step','fail') else 1.43)
        out=np.zeros_like(t)
        if key in ('leaf','soil','step','paper','plant'):
            hz={'leaf':3100,'soil':790,'step':420,'paper':2460,'plant':1140}[key]
            for i in range(4):
                tt=time_line(.29)
                sig=sound_noise(tt,hz*(1.+.23*i),.39)*gain_env(tt,.003+i*.002,.041+.012*i)
                add_at(out,sig,i*(.022 if key=='step' else .052),.36/(1+i))
            if key in ('soil','step','plant'):out+=.51*resonance(t,146 if key=='step' else 218,.044,.47)
            if key in ('plant','leaf'):out+=.28*resonance(t,681,.21,.28)
        if key in ('water','tea'):
            for i in range(17):add_at(out,drop(time_line(.21),rng.uniform(613,1642)),rng.uniform(.015,.44),rng.uniform(.04,.39))
            if key=='tea':
                add_at(out,resonance(time_line(.81),748,.224),.33,.47)
                add_at(out,resonance(time_line(.72),1122,.264),.5,.25)
                out+=.044*sound_noise(t,2405,.45)*gain_env(t,.061,.23)
        tones={'wood':[237,481],'chime':[623,839,1234],'harvest':[528,793,1066],'fail':[269,213],'share':[398,599,799,1195]}
        for j,f in enumerate(tones.get(key,[])):
            add_at(out,resonance(time_line(.94),f,.076 if key in ('wood','fail') else .295),j*.107,.74-.071*j)
        save(key,echo(out),.59 if key!='step' else .37)
if __name__=='__main__':
    water_loop();music_loop();actions()
    write_json(ROOT/'proof/27_audio.json',report)
