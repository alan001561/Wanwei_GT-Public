// 绫泉织坊原创单声道谱与拟音，离线确定性合成。仅使用 Node 标准库。
"use strict";
const fs = require("node:fs");
const path = require("node:path");
const root = path.resolve(__dirname,"..");
const out = path.join(root,"project","districts","glass_deep","29_silkstream","audio");
fs.mkdirSync(out,{recursive:true});
fs.mkdirSync(path.join(root,"proof"),{recursive:true});
const rate = 24000, tau = Math.PI*2, sine = Math.sin, cos = Math.cos;
let rng=291207;
const rnd=()=>((rng=(Math.imul(1664525,rng)+1013904223)>>>0)/4294967296)*2-1;
const report=[];
const sound = seconds=>new Float64Array(Math.round(rate*seconds));
function emit(id,a,peak=0.72,loop=false) {
  let amp=1e-10,sum=0;
  for (const x of a) {amp=Math.max(amp,Math.abs(x)); sum+=x;}
  const bias=sum/a.length, fade=~~(rate*(loop?0.016:0.004));
  const data=Buffer.alloc(a.length*2);
  let e=0,mx=0,clip=0,rough=0,last=0;
  for(let i=0;i<a.length;i++) {
    const t=Math.max(0,Math.min(1,i/fade,(a.length-1-i)/fade));
    const x=(a[i]-bias)*peak/amp*(0.5-0.5*cos(Math.PI*t));
    const y=Math.max(-32767, Math.min(32767, Math.round(x*32767)));
    if(Math.abs(y)==32767) clip++;
    mx=Math.max(mx, Math.abs(y));
    e+=y*y; rough=Math.max(rough,Math.abs(y-last)); last=y;
    data.writeInt16LE(y,i*2);
  }
  fs.writeFileSync(path.join(out,`29_${id}.pcm`),data);
  report.push({id,frames:a.length,rate,channels:1,loop,peak:mx,rms_dbfs:+(20*Math.log10(Math.sqrt(e/a.length)/32767)).toFixed(2),clip,
    seam:Math.abs(data.readInt16LE(0)-data.readInt16LE(data.length-2)),max_step:rough});
}
function resonator(a,at,sec,hz,amplitude,partials,attack=0.004,decay=3.9,vib=0,wrap=false) {
  const start=Math.round(at*rate);
  for(let i=0;i<sec*rate;i++) {
    const k=start+i;
    if(!wrap && k>=a.length)break;
    const t=i/rate;
    const env=(1-Math.exp(-t/attack))*Math.exp(-t/sec*decay)*Math.min(1,(sec-t)/0.063);
    let x=0;
    for(let n=0;n<partials.length;n++) {
      const [p,v]=partials[n];
      x+=v*sine(tau*hz*t*p + vib*sine(tau*t*(4.13+n*0.31))*Math.min(1,t*4.2))*Math.exp(-t*n*0.94);
    }
    a[k%a.length]+=amplitude*env*x;
  }
}
function rustle(a,at,dur,amp,c1=0.3,c2=0.105) {
  let low=0,slow=0;
  for(let j=0;j<rate*dur;j++) {
    const t=j/(dur*rate),k=j+Math.floor(at*rate);
    if(k>=a.length)break;
    low+=c1*(rnd()-low); slow+=c2*(low-slow);
    a[k]+=amp*(low-slow)*sine(Math.PI*t)**1.6*(1.0+0.31*sine(t*15));
  }
}
const zither=[[1,1],[2.002,.43],[3.011,.215],[4.019,.118],[5.027,.073],[6.046,.037]];
const porcelain=[[1,1],[2.638,.44],[3.846,.24],[5.538,.116]];
const cedar=[[1,1],[1.63,.48],[2.78,.37],[4.517,.19]];
const water=sound(10.0);
let x=0,y=0,z=0;
for(let i=0;i<water.length;i++) {
  let t=i/rate;
  x+=.228*(rnd()-x); y+=.065*(x-y); z+=.022*(y-z);
  water[i]=(0.69+0.18*sine(tau*t*.3)+.12*sine(tau*t*.9))*(0.52*x+.69*y-.96*z);
}
for(let j=0;j<285;j++) {
  const t=(rnd()+1)*4.862;
  const f=457+(rnd()+1)*472;
  for(let i=0;i<1800;i++) {
    const seconds=i/rate;
    water[Math.floor(t*rate)+i]+=.018*sine(tau*f*seconds*(1+0.97*seconds))*sine(i*Math.PI/1800)**1.75;
  }
}
for(let k=0;k<14;k++) rustle(water,k*0.704,0.251,.28,.11,.041);
emit("rill",water,.70,true);
const song=sound(48);
const F=n=>196*Math.pow(2,n/12);
// 两次接梭后的空拍专门留给机筘。每小节四拍，四分音符每分钟八十拍。
const bars=[
  [[0,7],[1,12],[1.5,14],[3,16]],[[.5,19],[2,16],[3,14]],[[0,12],[1.5,7],[2,9]],[[1,4],[1.5,7],[3,2]],
  [[0,7],[1,9],[1.5,12],[2.5,14]],[[.5,16],[1,9],[2.5,7]],[[0,4],[.75,2],[1.5,0]],[[2.25,2]],
  [[0,12],[.5,14],[2,19]],[[0,21],[1,19],[2.25,16]],[[0,14],[1.5,9],[2,12],[3,7]],[[.5,9],[3,4]],
  [[0,2],[1.25,7],[2,9],[3,12]],[[0,14],[2.5,12]],[[0,9],[1.5,7],[2,4],[3,2]],[[0,0]]
];
const bass=[0,-5,-3,-8,0,-3,-5,0,-3,-5,-8,-5,-3,-5,-8,0];
bars.forEach((notes,b)=>{
  const sec=3*b;
  resonator(song,sec,3.7,F(bass[b]-12),.39,zither,.022,4.3,.04,true);
  if(b%4!==3) resonator(song,sec+1.48,2.49,F(bass[b]),.175,zither,.014,4.7,.05,true);
  notes.forEach(([beat,m],k)=>{
    const t=sec+.75*beat+.072+.022*rnd();
    const amp=.37+.052*rnd()+(k==0?.027:0);
    resonator(song,t,2.86,F(m),amp,zither,.0074,5,.063,true);
    resonator(song,t+.083,1.94,F(m),amp*.128,zither,.014,4.7,.025,true);
    if((b+k)%5===0)resonator(song,t+.742,2.2,F(m+12),.073,porcelain,.006,4.96,.025,true);
  });
});
emit("shuttle_song",song,.61,true);
for(const [name,base,sec] of [["step",118,.241],["wood",244,.414],["wheel",147,.596]]) {
  const a=sound(sec);
  resonator(a,.011,sec*.75,base,.68,cedar,.0016,5.8);
  resonator(a,.047,sec*.71,base*1.36,.5,cedar,.0018,6.6);
  rustle(a,0,.083,1.17,.646,.044);
  if(name==="wood")rustle(a,.089,.149,.57,.584,.321);
  if(name==="wheel")rustle(a,.148,.344,.93,.186,.049);
  emit(name,a,.62);
}
for(const [name,steps] of [["hang",[7,12,16]],["thread",[2,7,9,14]],["paper",[12]]]) {
  const a=sound(name==="paper"?.35:1.54);
  steps.forEach((n,k)=>resonator(a,.012+k*.101,1.21,F(n+12),.46,porcelain,.0036,5.26));
  rustle(a,0,name==="paper"?.167:.241,.74,.319,.119);
  emit(name,a,.61);
}
const f=sound(.742);
for(let j=0;j<4;j++)rustle(f,j*.142,.247,1.33,.47,.282);
resonator(f,.293,.389,431,.11,zither);
emit("fiber",f);
const kettle=sound(1.197);
rustle(kettle,0,1.14,1.21,.421,.117);
for(let j=0;j<12;j++)resonator(kettle,.091+j*.072,.139,290+(rnd()+1)*150,.26,[[1,1],[2,.15]],.014,4,.15);
emit("kettle",kettle);
if(report.some(x=>x.clip||x.seam||x.peak<9000))throw Error("声源电平或接缝超标");
fs.writeFileSync(path.join(root,"proof","29_pcm.json"),JSON.stringify(report,null,2)+"\n");
console.log(`已合成 ${report.length} 条独立声源，${report.reduce((n,r)=>n+r.frames,0)} 采样。`);
