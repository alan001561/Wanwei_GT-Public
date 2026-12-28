// 纯本组原创合成。固定种子，24 kHz 16 位，环境与小调双声道，动作单声道。
const fs = require('node:fs')
const path = require('node:path')
const crypto = require('node:crypto')
const base = path.resolve(__dirname, '..')
const Hz = 24000, tau = 2*Math.PI
let seed = 220811
function rnd() {
  seed = (Math.imul(1664525, seed) + 1013904223) >>> 0
  return seed / 4294967296 * 2 - 1
}
const parts = []
const stats = {}
function u32(n) {
  const b = Buffer.alloc(4)
  b.writeUInt32LE(n)
  return b
}
class Tape {
  constructor(name, duration, peak=0.75, loop=false, stereo=false) {
    this.name = name
    this.n = Math.round(duration*Hz)
    this.ch = stereo ? 2 : 1
    this.loop = loop
    this.peak = peak
    this.m = new Float64Array(this.n*this.ch)
    this.notes = []
  }
  layer(at,len,pan,fn) {
    const start = Math.floor(at*Hz), end = Math.floor(len*Hz)
    const l = Math.cos(Math.PI*(1+pan)*.25), r = Math.sin(Math.PI*(1+pan)*.25)
    for(let i=0;i<end;i++) {
      if (!this.loop && start+i>=this.n) break
      const f = Math.min(1,(end-i)/480)
      const a = fn(i/Hz)*f
      const k = ((start+i)%this.n)*this.ch
      this.m[k] += (this.ch===1 ? 1 : l)*a
      if(this.ch===2) this.m[k+1] += r*a
    }
  }
  bell(at, pitch, gain, pan=0, length=1.67) {
    this.notes.push([at,pitch])
    for(const [mult, amp, rt] of [[.5,.15,.62],[1,1,1.44],[1.49,.34,.9],[2.013,.38,.58],[2.726,.22,.52],[3.967,.11,.37],[5.26,.091,.27]]) {
      const f = mult*pitch
      this.layer(at,length,pan,t=>gain*amp*(1-Math.exp(-t*675))*Math.exp(-t*4/rt)*
        (Math.sin(tau*t*f)+.23*Math.sin(tau*t*(f+2.9))))
    }
    this.knock(at, pitch*.61,gain*.24)
  }
  knock(at,f,gain) {
    let buf=0
    this.layer(at,.21,0,t=>{
      buf = buf*.54+rnd()*.46
      return gain*Math.min(1,t*1204)*Math.exp(-t*43)*(buf*.96+Math.sin(tau*t*f)*.56+Math.sin(tau*t*f*2.61)*.27)
    })
  }
  string(at,f,gain,pan) {
    this.notes.push([at,f])
    this.layer(at,2.9,pan,t=>{
      const q=tau*f*(t+.000087*Math.sin(25*t))
      return gain*(1-Math.exp(-t*126))*Math.exp(-t*2.14)*(Math.sin(q)+.24*Math.sin(2.001*q)+
          .11*Math.sin(3.004*q)+.087*Math.sin(4.012*q)*Math.exp(-2*t))
    })
  }
  print() {
    let max=0,energy=0,dc=0
    for (let i=0;i<this.m.length;i++) {
      if(!this.loop) this.m[i] *= Math.min(1,i/(this.ch*32),(this.m.length-i-1)/(this.ch*940))
      max=Math.max(max,Math.abs(this.m[i]))
    }
    const pcm = Buffer.alloc(2*this.m.length)
    const step = this.peak/max
    for(let k=0;k<this.m.length;k++) {
      const v = Math.round(32767*this.m[k]*step)
      pcm.writeInt16LE(v,2*k)
      energy += v*v
      dc += v
    }
    let seam = 0, diff=0, mix=0, thin=0, lp=0, hp=0
    for(let i=0;i<this.n;i++) {
      const a = pcm.readInt16LE(i*this.ch*2)
      const b = this.ch===2 ? pcm.readInt16LE(i*this.ch*2+2) : a
      const mono=(a+b)*.5
      lp+=.098*(mono-lp)
      hp+=.73*(mono-lp-hp)
      thin+=hp*hp
      mix+=mono*mono
      for(let k=0;k<this.ch;k++) {
        const d=Math.abs(pcm.readInt16LE(2*(i*this.ch+k))-pcm.readInt16LE(2*(((i+1)%this.n)*this.ch+k)))
        if (i===this.n-1) seam=Math.max(seam,d)
        else diff=Math.max(diff,d)
      }
    }
    const scale=32768
    const rms=Math.sqrt(energy/this.m.length)/scale
    if(seam>diff || rms<.001 || Math.abs(dc/this.m.length)/scale>.01 || this.peak>=.96 || thin/mix<.006) throw Error(this.name)
    const key=Buffer.from(this.name)
    parts.push(Buffer.concat([u32(key.length),key,u32(this.ch),u32(this.loop?1:0),u32(this.n),pcm]))
    stats[this.name]={声道:this.ch,帧数:this.n,可循环:this.loop,峰值:this.peak,
      均方根:+rms.toFixed(6),直流占比:+(dc/this.m.length/scale).toFixed(7),接缝最大跳变:seam,
      片内最大跳变:diff,单声道能量比:+(mix/(energy/this.ch)).toFixed(5),中频模拟能量比:+(thin/mix).toFixed(5),
      音头和基频:this.notes,sha256:crypto.createHash('sha256').update(pcm).digest('hex')}
  }
}
let s = new Tape('启程',1.83,.67)
s.knock(.01,158,.81)
s.bell(.088,293.665,.76)
s.print()
s = new Tape('到站',2.09,.68)
s.bell(.012,587.33,.78)
s.bell(.267,880,.69)
s.print()
s = new Tape('接人',1.31,.59)
s.bell(.018,493.88,.69,0,1.24)
s.print()
s = new Tape('扣箱',.51,.71)
s.knock(.006,217,.71)
s.knock(.126,384,.98)
s.bell(.148,1174.66,.123,0,.346)
s.print()
s = new Tape('落脚',.28,.48)
s.knock(.005,131,1)
s.knock(.065,196,.37)
s.print()
s = new Tape('开席',3.6,.61)
for (const [t,f] of [[.026,392],[.213,587.33],[.479,659.255],[.717,880],[1.24,1174.66]]) s.string(t,f,.62,0)
s.bell(1.39,587.33,.25)
s.print()
s = new Tape('过驳',2.16,.56)
s.bell(0,220,.65)
s.knock(.371,157,.39)
s.print()
s = new Tape('曳索',2.0,.344,true)
for(let i=0;i<8;i++) {
  s.knock(.25*i,90+i%3*8,.28)
  s.layer(.25*i,.249,0,t=>Math.sin(t*12.63)*Math.sin(tau*t*(86+.16*Math.sin(i*4)))*.11)
}
s.print()
s = new Tape('湿岩',10,.378,true,true)
for(let k=0;k<2;k++) {
  let low=0,mid=0
  for(let i=0;i<20;i++) {
    const pan=k===0?-.8:.8
    s.layer(i*.5,1.0,pan,t=>{
      low += .025*(rnd()-low)
      mid += .145*(rnd()-mid)
      return Math.sin(Math.PI*t)**2*(low*.87+mid*.17)
    })
  }
}
for(let k=0;k<32;k++) {
  const f=495+210*rnd(), t0=(1+rnd())*5, pan=rnd()*.92
  s.layer(t0,.35,pan,t=>Math.sin(tau*t*(f+t*1029))*Math.exp(-t*24)*.165*(1-Math.exp(-t*140)))
  s.layer(t0+.16,.36,-pan,t=>Math.sin(tau*t*(f+t*340))*Math.exp(-t*18)*.037*(1-Math.exp(-t*90)))
}
s.print()
s = new Tape('汛尾小调',20,.361,true,true)
const notes=[293.665,329.628,392,440,493.883,587.33,659.255,783.991,880]
const tune=[[0,0],[1.5,2],[2,4],[3,3],[5.5,2],[7,0],[8,3],[8.5,4],[10,5],[12,4],[13,2],
            [15.25,3],[16,0],[18,3],[19.5,4],[20,7],[21,6],[22,5],[24,3],[25.5,2],[28,1],[30,0]]
for (let j=0;j<tune.length;j++) {
  const [beat,n]=tune[j]
  s.string(beat*.625,notes[n],.43+.041*rnd(),Math.sin(beat*.82)*.41)
  if(beat%4===0) s.string(beat*.625+.08,notes[n]*.5,.31,-.26)
}
s.print()
const data = Buffer.concat([Buffer.from('BA22'),u32(Hz),u32(parts.length),...parts])
fs.writeFileSync(path.join(base,'project/districts/glass_deep/22_bellarch/22_sounds.b22'),data)
fs.writeFileSync(path.join(base,'proof/22_声样.json'),JSON.stringify({采样率:Hz,声样:stats},null,2)+'\n')
console.log('22 声样',parts.length,'字节',data.length,'摘要',crypto.createHash('sha256').update(data).digest('hex'))
