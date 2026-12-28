"""小编制原声和器物声。只用方程、确定性噪声与自写音符，单声道 24 kHz。"""
import numpy as np

SAMPLE_RATE=24000

def timeline(seconds):
    return np.arange(round(SAMPLE_RATE*seconds),dtype=np.float64)/SAMPLE_RATE

def struck(t,f,pitch=0.,decay=5.,tone=0.,phase=0.):
    u=np.maximum(t,0.)
    freq=f*u+pitch*(1-np.exp(-u*11.))/11.
    a=tau*freq
    wave=(np.sin(a+phase)+.31*np.sin(a*2.008+tone)+.165*np.sin(a*3.041+tone)*np.exp(-4*u)+.057*np.sin(a*5.361))
    return wave*(1.-np.exp(-u*240.))*np.exp(-decay*u)

def grain(t,seed,short,long):
    n=np.random.default_rng(seed).normal(size=len(t))
    blur=lambda k:np.convolve(n,np.ones(k)/k,mode='same')
    return blur(short)-blur(long)

def song_line(t):
    # 两小节一问答，尾句留空给水声。叠入低五度琴柱的共鸣。
    y=np.zeros_like(t)
    notes=[(0,9),(1,14),(1.5,16),(3,21),(4.5,19),(6,16),(7,14),
           (8,9),(9.5,4),(10,7),(11,9),(12.5,14),(14,12),
           (16,2),(17,9),(17.5,14),(19,16),(20,19),(21,21),(22.5,16),
           (24,14),(25,9),(26.5,12),(27,7),(28,9),(29,2)]
    beat=.75
    for pos,semitone in notes:
        f=196*2**(semitone/12)
        start=pos*beat+.12
        i0=round(start*SAMPLE_RATE)
        i1=min(len(t),i0+round(3.*SAMPLE_RATE))
        u=t[i0:i1]-start
        y[i0:i1]+=struck(u,f,3.,2.65,.3)*.23+struck(u-.104,f*.998,-.9,3.47,.8)*.049
        if pos%4==0:y[i0:i1]+=struck(u,f*.5,.8,1.83,.19)*.18
    return y

def synthesize():
    (RUN/'sound').mkdir(exist_ok=True)
    out=[]
    def save(name,y,vol=.68,loop=False):
        y=np.asarray(y,dtype=np.float64)
        y-=np.mean(y)
        edge=min(round((.29 if loop else .011)*SAMPLE_RATE),len(y)//6)
        f=np.sin(np.linspace(0.,pi/2.,edge))**2
        y[:edge]*=f
        y[-edge:]*=f[::-1]
        y=np.round(y*(vol*32767./max(.000001,max(abs(y))))).astype('<i2')
        assert np.max(np.abs(y))<32300 and y[0]==0 and y[-1]==0
        (STAGE/('17_'+name+'.pcm')).write_bytes(y.tobytes())
        f=np.fft.rfftfreq(len(y),d=1./SAMPLE_RATE)
        bands=abs(np.fft.rfft(y.astype(float)))**2
        middle=float(np.sum(bands[(f>230)&(f<4100)])/np.sum(bands))
        out.append({'key':name,'samples':len(y),'rate':SAMPLE_RATE,'channels':1,'loop':loop,
                    'duration':round(len(y)/SAMPLE_RATE,5),'peak':int(max(abs(y))),
                    'edge_delta':int(y[0])-int(y[-1]),'mid_energy':round(middle,5)})
    t=timeline(14.)
    wind=grain(t,17,16,142)*(.72+.18*np.sin(t*.91)+.11*np.sin(t*1.75))+.42*grain(t,80,68,240)
    for i in range(18):
        a=.36+.729*i+.144*sin(i*7)
        u=t-a
        tone=915+411*cos(i*3.762)
        wind+=.074*struck(u,tone,-228.,10.,.14)+.022*struck(u-.152,tone*.9,149,9.)
    save('river',wind,.71,True)
    t=timeline(24.)
    save('lantern_song',song_line(t),.63,True)
    t=timeline(.294)
    save('snip',grain(t,3,3,22)*np.exp(-t*42)+.33*struck(t-.034,851,277,24)+.27*struck(t-.041,1392,-143,25))
    save('stone',grain(t,7,6,37)*np.exp(-t*23)+struck(t,206,97,36)*.35)
    save('plank',struck(t,166,64,19)+struck(t-.024,391,-76,27)*.37+grain(t,23,9,43)*np.exp(-t*32))
    t=timeline(1.447)
    save('crank',sum((struck(t-i*.209,186-i*4,60,24)+.38*struck(t-i*.209-.033,346-i*4,173,33))*(.42+i*.13) for i in range(6)))
    t=timeline(.845)
    save('pour',sum(struck(t-.041*i,745+302*sin(i*2.093),-195,27.)*.22 for i in range(14))+.24*grain(t,937,6,29)*np.sin(t*pi/.845)**2)
    save('seal',grain(t,5,9,58)*np.exp(-t*4)+struck(t-.213,161,59,12.)*.58)
    save('pat',struck(t,146,129,22.)+.33*struck(t-.035,327,-69,24.)+.42*grain(t,40,7,37)*np.exp(-t*28))
    save('cloth',grain(t,11,8,27)*np.sin(t*pi/.845)**2)
    save('pop',struck(t,386,-276,13.)+.29*struck(t-.124,712,124,12.))
    save('taste',struck(t,587,1,7.)+.57*struck(t-.069,881,2,8.))
    t=timeline(2.145)
    save('shared',struck(t,392,1,3.62)+.78*struck(t-.155,587,1,3.6)+.73*struck(t-.371,783,4,3.94)+.33*struck(t-.523,987,0,4.8))
    write_json(STAGE/'audio.json',out)
    write_json(JOB/'proof/17_pcm.json',out)
    print('原创音频',len(out),'段')
