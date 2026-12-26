// Original pentatonic plucks and a slow band-limited surf bed. Seamless PCM loops.
const fs = require('node:fs'), path = require('node:path')
const src = path.join(__dirname,'../jobs/01_assembly/project/voyage/sound')
const dir = fs.existsSync(src) ? src : path.join(__dirname,'../play/voyage/sound')
const rate=22050, tau=2*Math.PI
function write(name, a) {
  const data = Buffer.alloc(44+a.length*2)
  data.write("RIFF"); data.writeUInt32LE(data.length-8,4); data.write("WAVEfmt ",8)
  data.writeUInt32LE(16,16); data.writeUInt16LE(1,20); data.writeUInt16LE(1,22)
  data.writeUInt32LE(rate,24); data.writeUInt32LE(rate*2,28)
  data.writeUInt16LE(2,32); data.writeUInt16LE(16,34); data.write("data",36)
  data.writeUInt32LE(data.length-44,40)
  a.forEach((x,i)=>data.writeInt16LE(Math.round(Math.tanh(x)*28500),44+i*2))
  fs.writeFileSync(path.join(dir,name+'.wav'),data)
}
function pluck(a, start, midi, gain) {
  const omega = 440*2**((midi-69)/12)*tau
  for(let i=0; i<rate*3.8; i++){
    const t=i/rate, phase = omega*t+.045*Math.sin(4.6*t)
    const sound = Math.sin(phase)+.32*Math.sin(2.003*phase)+Math.exp(-4*t)*.21*Math.sin(3.012*phase)
    const n=(i+Math.floor(start*rate))%a.length
    a[n]+=gain*sound*(1-Math.exp(-195*t))*Math.exp(-2.3*t)
  }
}
const loop=new Float32Array(rate*32), chime=new Float32Array(rate)
const phrase=[62,69,74,76,81,78,76,74,59,66,71,74,76,74,71,66,55,62,69,71,74,81,76,74,57,64,69,71,74,69,66,64]
for(let k=0;k<64;k++){
  const n=phrase[k%32], t=k/2
  if(k%8===0) pluck(loop,t,n-12,.34)
  if(k%8!==7){pluck(loop,t,n+(k>31&&k%4===2?12:0),.24);pluck(loop,t+.32,n,.04)}
  if(k%8===3) pluck(loop,t+.27,n+7,.11)
}
pluck(chime,0,81,.45); pluck(chime,.11,88,.34)
for(let i=0;i<chime.length;i++) chime[i]*=1-i/chime.length
write('return',loop); write('chime',chime)
let rnd=521, low=0, high=0
const surf=new Float32Array(rate*16)
for(let i=0;i<surf.length;i++){
  rnd=(Math.imul(rnd,1664525)+1013904223)>>>0
  const white = rnd/2**31-1, phase=tau*i/surf.length
  low+=.045*(white-low); high+=.25*(white-high)
  const swell=.48+.22*Math.sin(phase*3)+.14*Math.sin(phase*5+.4)
  surf[i]=(low*1.6+high*.41*swell)*swell*Math.min(1,i/160,(surf.length-i)/160)
}
write('tide',surf)
