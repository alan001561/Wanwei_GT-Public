// 28 麦轮窑乡 · 离线合成。《等一炉》的记谱、风声、磨轴、食材和动作都由这里生成。
// 使用 Node.js 自带模块。只向本区写单声道原始音频及来源记录，不读取录音。
const fs=require("node:fs"), path=require("node:path"), crypto=require("node:crypto")
const home=path.resolve(__dirname,"../.."), dst=path.join(home,"project/districts/glass_deep/28_oldoven/sound")
fs.mkdirSync(dst,{recursive:true})
const rate=24000, tau=Math.PI*2, meta=[]
const {sin,cos,exp,pow,round,min,max,abs,sqrt}=Math
let seed=2805629
function ran(){seed=(Math.imul(1664525,seed)+1013904223)>>>0;return seed/4294967296}
function line(s,f=()=>0){
  const out=new Float64Array(round(s*rate))
  for(let i=0;i<out.length;i++)out[i]=f(i/rate,i)
  return out
}
function band(s,frequency,bandwidth){
  // 二阶共振带通，预热滤波器，首尾在等长段内互溶。
  const count=round(s*rate), h=round(.143*rate), out=new Float64Array(count)
  const w=tau*frequency/rate, alpha=sin(w)*bandwidth/(2*frequency)
  const b=alpha/(1+alpha), a1=-2*cos(w)/(1+alpha), a2=(1-alpha)/(1+alpha)
  let x1=0,x2=0,y1=0,y2=0
  for(let j=-300;j<count+h;j++){
    const x=ran()+ran()+ran()-1.5
    const y=b*(x-x2)-a1*y1-a2*y2
    x2=x1;x1=x;y2=y1;y1=y
    if(j<0)continue
    if(j<count)out[j]=y
    else if(j-count<min(h,count)){
      const k=j-count, alpha=.5-.5*cos(Math.PI*k/min(h,count))
      out[k]=out[k]*alpha+y*(1-alpha)
    }
  }
  const gain=sqrt(out.length/out.reduce((a,b)=>a+b*b,0))
  return out.map(v=>v*gain)
}
function add(target,sec,src,gain=1,wrap=false){
  const start=round(sec*rate)
  for(let i=0;i<src.length;i++){
    let k=start+i
    if(wrap)k=(k+target.length)%target.length
    if(k>=0&&k<target.length)target[k]+=src[i]*gain
  }
}
function bell(t,f,d,v=0){
  const env=(1-exp(-t/.0031))*exp(-t/d), phi=tau*t*f, mod=sin(19*t)*v
  return (.78*sin(phi+mod)+.369*sin(2.014*phi+mod)+.133*sin(3.675*phi+mod)+.089*sin(5.117*phi+mod)+.047*sin(6.423*phi+mod))*env
}
function save(key,title,data,loop=false,peak=.71){
  const mean=data.reduce((a,b)=>a+b)/data.length
  const amp=peak/data.reduce((a,b)=>max(a,abs(b-mean)),0)
  const sample=data.map((v,i)=>(v-mean)*amp*(loop?1:min(1,i/47,(data.length-i-1)/477)))
  let offset=0, best=10
  if(loop && ["lute","flute"].includes(key)){
    // 两条乐声共用起拍，最外侧 8 毫秒柔入柔出，避免各自移到不同过零点。
    for(let i=0;i<192;i++){
      const f=.5-.5*cos(Math.PI*i/192)
      sample[i]*=f;sample[sample.length-i-1]*=f
    }
  } else if(loop){
    for(let i=1;i<rate;i++){
      const q=abs(sample[i])+.61*abs(sample[i]-sample[i-1])
      if(q<best){best=q;offset=i}
    }
  }
  const file=Buffer.alloc(16+sample.length*2)
  file.write("WA28");file.writeUInt32LE(rate,4);file.writeUInt32LE(sample.length,8);file.writeUInt32LE(+loop,12)
  let energy=0,highest=0
  for(let i=0;i<sample.length;i++){
    const v=sample[(i+offset)%sample.length]
    energy+=v*v;highest=max(highest,abs(v))
    file.writeInt16LE(round(v*32767),16+2*i)
  }
  const jump=abs(file.readInt16LE(16)-file.readInt16LE(file.length-2)), rms=sqrt(energy/sample.length)
  if(highest>.94 || rms<.004 || !Number.isFinite(rms) || (loop&&jump>294))throw new Error(`28 音频断点或电平 ${key} ${jump}`)
  fs.writeFileSync(path.join(dst,`28_${key}.a28`),file)
  meta.push({key,title,rate,frames:sample.length,loop,seam:jump,peak:highest,rms,sha256:crypto.createHash("sha256").update(file).digest("hex")})
  console.log(key,title,loop?"循环":"单次",sample.length,"峰值",highest.toFixed(4),"均方根",rms.toFixed(5),"接点差",jump)
}
function air(){
  const a=band(14,176,157),b=band(14,417,164),c=band(14,1214,857),d=band(14,2875,1479)
  save("wind","石隙风和麦芒",line(14,(t,i)=>{
    const w=.49+.201*sin(tau*t/7)+.198*cos(tau*t*3/14)
    return (.58*a[i]+.134*b[i]+.059*c[i])*(.36+w)+.119*sin(tau*t*236+.51*sin(tau*t/7))*w
      +.121*d[i]*pow(max(.01,.18+.34*sin(tau*12*t/14)+.3*sin(tau*3*t/14)),2)
  }),true,.49)
  const axle=band(8,118,95).map(x=>x*.041)
  for(let k=0;k<9;k++){
    const freq=121*(.931+ran()*.138),n=band(.73,414,266)
    add(axle,k*.887,line(.73,(t,i)=>bell(t,freq,.096)+.27*n[i]*exp(-t/.044)
      +.19*sin(tau*(171*t+58*t*t)+sin(48*t))*sin(Math.PI*t/.73)**4),1,true)
  }
  save("axle","双榫轮轴",axle,true,.69)
  const bed=band(9,106,95).map(x=>x*.071)
  add(bed,0,band(9,913,1388),.018)
  for(let k=0;k<74;k++){
    const s=.002+ran()*.015
    add(bed,9*ran(),band(.081,700+3000*ran(),1690).map((x,i)=>x*exp(-i/rate/s)),.04+.28*ran(),true)
  }
  save("hearth","炭床明灭",bed,true,.675)
}
function score(){
  const strings=line(36), reply=line(36)
  const notes=[[0,57,1],[2,64,.63],[3,66,.7],[5,69,.33],[6,71,.7],[9,69,.57],[12,64,.877],[13,62,.418],[15,57,.718],[20,52,.319],[24,62,.648],[26,64,.57],[27,69,.786],[30,66,.747],[34,64,.337],[36,59,.748],[38,62,.561],[39,64,.587],[44,57,.708],[48,52,.762],[51,57,.522],[53,62,.377],[54,66,.624],[55,64,.56],[57,62,.451],[60,59,.704],[63,57,.686],[65,52,.39],[68,45,.397]]
  for(const [beat,note,weight] of notes){
    const f=440*2**((note-69)/12), n=band(3.047,2250,1091)
    const sound=line(3.047,(t,i)=>{
      let v=0
      for(let k=1;k<=7;k++)v+=sin(tau*f*k*(1+k*k*.000042)*t+.094*sin(28*t))*exp(-t*(1.691+.414*k))/(k**1.384)
      return v*weight*(1-exp(-t/.006))+.014*n[i]*exp(-t/.035)
    })
    const start=beat*.5-.031+ran()*.053
    for(const [delay,volume] of [[0,1],[.191,.185],[.487,.114],[.954,.057]])add(strings,start+delay,sound,volume,true)
  }
  for(const [beat,note,length] of [[1,69,2.15],[6,71,1.3],[9,76,1.7],[14,69,2.67],[25,74,2.37],[30,71,2.19],[34,69,1.52],[38,66,2.64],[49,64,2.23],[53,66,1.441],[57,69,2.72],[62,64,1.75],[65,57,2.527]]){
    const f=440*2**((note-69)/12),b=band(length,2138,1450)
    add(reply,beat*.5,line(length,(t,i)=>{
      const env=max(0,sin(Math.PI*t/length))**1.32, p=tau*f*t+sin(tau*4.34*t)*.317
      return (sin(p)+.236*sin(p*2)+.081*sin(p*3)+b[i]*.036)*env
    }),1,true)
  }
  save("lute","等一炉 · 松弦",strings,true,.67)
  save("flute","等一炉 · 邻桌应答",reply,true,.48)
}
function actions(){
  for(const [key,title,f] of [["wood","木榫落定",194],["clay","陶土脚步",117],["boards","楼面脚步",163],["knead","折压面团",85]]){
    const d=key==="knead"?.095:.044, n=band(.573,key==="knead"?332:911,1280)
    const sound=line(.573,(t,i)=>(sin(tau*(f*t-42*t*t))+.79*n[i])*exp(-t/d)+(["wood","boards"].includes(key)?bell(t,f,.081):0))
    if(["wood","knead"].includes(key))add(sound,.18,sound.slice(),.677)
    save(key,title,sound)
  }
  for(const [key,title,f,sec] of [["paper","揭开麻布",1752,.464],["grain","残麦入箩",3313,.731],["cut","刀口分三叶",3077,.83],["crack","焦壳轻裂",4171,.568],["fire","推铲进炉",488,1.32]]){
    const n=band(sec,f,f>1200?2610:441),events=[]
    for(let j=0;j<(key==="cut"?3:12);j++)events.push([key==="cut"?.047+.253*j:.01+ran()*(sec-.073),key==="cut"?.039:.0031+ran()*.058])
    save(key,title,line(sec,(t,i)=>n[i]*events.reduce((v,[p,h])=>v+exp(-(((t-p)/h)**2)),0)+.091*bell(t,177,.092)))
  }
  const a=band(2.457,422,535),b=band(2.457,1711,1114)
  save("mill","磨石近声",line(2.457,(t,i)=>{
    const drive=.56+.38*cos(tau*(1.63*t+.354*t*t))
    return ((a[i]+b[i]*.36)*drive+sin(2341*t+3*drive)*.085)*(1-exp(-t/.094))*max(0,min((2.45-t)*4,1))
  }))
  for(const [key,title,notes] of [["shared","添席四声",[57,64,69,76]],["bell","归途铜铃",[74,69]],["water","陶杯山泉",[64,73,78,71,74,73,81]]]){
    const x=line(key==="water"?1.201:2.48)
    notes.forEach((note,i)=>{
      const f=440*2**((note-69)/12)
      const tone=key==="water"?line(.26,t=>sin(tau*f*(t+t*t*1.731))*exp(-t/.058)):line(2.48,t=>bell(t,f,.427,.169))
      add(x,i*(key==="water"?.116:.217),tone)
    })
    save(key,title,x)
  }
}
air();score();actions()
if(new Set(meta.map(row=>row.sha256)).size!==meta.length)throw new Error("28 声源重复")
fs.writeFileSync(path.join(__dirname,"28_sound.json"),JSON.stringify(meta,null,2)+"\n")
console.log("去重声源",meta.length,"单声道 16 位 24 kHz，全部为本组新作。")
