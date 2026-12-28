// 原创单声道采样合成。相同种子、音阶、节奏可从零重建。
import {sampler} from './16_plan.mjs'
import {writeFileSync,mkdirSync} from 'node:fs'
const Hz=24000,tau=Math.PI*2,sin=Math.sin,rng=sampler(161816)
const data=[],manifest={}
function cue(name,seconds,loop,peak,paint){
  const n=Math.round(Hz*seconds),s=new Float64Array(n)
  const add=(start,duration,sample)=>{
    const from=Math.floor(Hz*start),len=Math.floor(duration*Hz)
    for(let i=0;i<len;i++){
      let j=from+i
      if(j>=n){if(!loop)break;j%=n}
      const tail=Math.min(1,(len-i)/96)
      s[j]+=sample(i/Hz,i/len)*tail
    }
  }
  const pluck=(when,freq,loud=1,span=1,brightness=.17,bend=0)=>{
    add(when,span,(t,u)=>{
      const phase=tau*freq*t+sin(28*t)*.043+bend*(1-Math.exp(-14*t))
      return loud*(sin(phase)+brightness*sin(phase*2.006)+.083*sin(3.02*phase)*Math.exp(-t*13))*
        Math.exp(-u*5.5)*(1-Math.exp(-t*269))
    })
  }
  const noise=(when,span,vol,tone=0.16,attack=.07)=>{
    let x=0,y=0
    add(when,span,(t,u)=>{
      x+=tone*(rng(-1,1)-x)
      y+=.033*(x-y)
      return (x-y)*vol*Math.min(1,u/attack)*Math.pow(1-u,1.43)
    })
  }
  paint({add,pluck,noise})
  const mean=s.reduce((a,b)=>a+b,0)/n
  let max=0,sum=0
  for(const v of s)max=Math.max(max,Math.abs(v-mean))
  const buf=Buffer.alloc(n*2)
  for(let i=0;i<n;i++){
    const gain=loop?1:Math.min(1,i/32,(n-1-i)/128)
    const x=(s[i]-mean)*peak*gain/max
    sum+=x*x
    buf.writeInt16LE(Math.round(x*32767),2*i)
  }
  manifest[name]={hz:Hz,channels:1,samples:n,loop,seconds,peak,rms:+Math.sqrt(sum/n).toFixed(5),
    seam:+(Math.abs(buf.readInt16LE(0)-buf.readInt16LE(n*2-2))/32768).toFixed(6)}
  data.push(buf)
}
export function compose(root){
  data.length=0
  cue('hollow',8,true,.29,({add,noise})=>{
    add(0,8,t=>.127*sin(tau*93.75*t+.6*sin(tau*t/8))+.042*sin(tau*184.5*t+.4*sin(tau*t/4)))
    for(let i=0;i<17;i++)noise(i*8/17,2.441,.49,.077,.52)
    for(let i=0;i<12;i++)noise(i*8/12,1.11,.076,.39,.3)
  })
  cue('brook',5,true,.43,({noise,pluck})=>{
    for(let i=0;i<45;i++)noise(i/9,.62,.69,.37,.45)
    for(let i=0;i<80;i++)pluck(rng(0,5),rng(394,1143),rng(.064,.28),rng(.069,.21),.11,rng(1.2,17))
  })
  cue('drip',4.3,true,.51,({pluck,noise})=>{
    for(const [t,f,v] of [[.17,938,1],[.37,1273,.51],[1.45,789,.92],[3.2,941,.87]]){
      pluck(t,f,v,.197,.16,23)
      pluck(t+.044,f*.5,.35*v,.32,.15)
      pluck(t+.163,f,.095,.62)
      noise(t,.092,.47,.6)
    }
  })
  cue('wheel',3.2,true,.41,({add,noise,pluck})=>{
    for(let i=0;i<4;i++){
      const t=i*.8,f=159+13*sin(i*2.61)
      noise(t,.43,.71,.38,.053)
      pluck(t,f,.48,.21,.3)
      add(t+.19,.41,(x,u)=>.12*sin(tau*(321*x+32*x*x)+.27*sin(x*71))*sin(Math.PI*u)**2)
    }
  })
  cue('air_song',24,true,.43,({pluck})=>{
    // 井台短调，七声应答后留出环境声的空隙。
    const tones=[293.6648,330,392,440,587.3296,659.2551,783.991,880]
    for(const [t,k,v] of [[0,0,.77],[1.1,2,.6],[2.5,3,.68],[3.55,5,.41],[3.9,4,.72],[5.77,2,.49],[7.5,1,.58],
      [11.33,2,.57],[12.84,4,.72],[13.64,5,.53],[14.13,7,.36],[14.81,6,.54],[16.32,4,.58],[17.8,3,.55],[19.43,0,.57]]){
      const f=tones[k]
      pluck(t,f,v,2.3,.41,.38)
      pluck(t+.077,f*.5,v*.41,2.98,.27,.54)
      pluck(t+.332,f,v*.162,2.08,.13)
    }
  })
  cue('step',.25,false,.44,({pluck,noise})=>{noise(0,.117,1.25,.18);pluck(.014,122,.42,.109,.24,-2);noise(.047,.147,.62,.44)})
  cue('splash',.36,false,.55,({noise,pluck})=>{
    noise(0,.084,.88,.12); noise(.04,.31,1,.58,.24)
    for(let i=0;i<8;i++)pluck(.035+i*.027,rng(481,933),.26,.086,.12,10)
  })
  cue('join',.62,false,.71,({pluck,noise})=>{pluck(0,310,.7,.21,.36);pluck(.116,519,.9,.326,.4);noise(.137,.48,.91,.38,.12)})
  cue('harvest',.53,false,.6,({pluck,noise})=>{noise(0,.27,1,.77,.21);noise(.091,.33,.71,.291);pluck(.281,880,.45,.216,.14)})
  cue('cook',.85,false,.55,({noise,pluck})=>{noise(0,.84,.69,.54,.24);pluck(.31,186,.72,.31,.237);pluck(.436,245,.37,.28,.34)})
  cue('take',.56,false,.58,({pluck})=>{pluck(0,588,.46,.51,.27);pluck(.062,1481,.41,.414,.08)})
  cue('read',.31,false,.49,({noise,pluck})=>{noise(0,.195,.84,.46,.16);pluck(.058,376,.46,.24,.36)})
  cue('share',2.4,false,.64,({pluck})=>{for(const [i,k] of [293.665,392,440,587.33].entries())pluck(i*.296,k,.73,1.35,.31,.29)})
  const meta=Buffer.from(JSON.stringify(manifest),'utf8'),n=Buffer.alloc(4)
  n.writeUInt32LE(meta.length)
  mkdirSync(root+'.local16',{recursive:true})
  writeFileSync(root+'.local16/16_music.bin',Buffer.concat([n,meta,...data]))
  mkdirSync(root+'proof/structure',{recursive:true})
  writeFileSync(root+'proof/structure/16_audio.json',JSON.stringify(manifest,null,2)+'\n')
  console.log('原创声音母件',data.length,'项，单声道',Hz,'Hz')
}
