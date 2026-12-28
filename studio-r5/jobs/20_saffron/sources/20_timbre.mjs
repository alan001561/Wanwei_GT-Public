// 独立原创合成谱。无采样库、乐曲引用或运行时合成开销。所有母带单声道，按轴分轨。
import {writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {join} from 'node:path';
import {writeVolumes} from './20_volumes.mjs';
const out=fileURLToPath(new URL('../project/districts/glass_deep/20_saffron/',import.meta.url));
const R=24000,T=Math.PI*2;
const {sin,cos,exp,abs,min,max,round}=Math;
const blocks=[],index={};let offset=0,seed=40555;
function rng(){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296*2-1}
function lane(id,duration,loop,peak,compose){
 const n=round(R*duration),a=new Float64Array(n);
 function event(at,span,fn){
  let start=round(at*R);
  for(let j=0;j<round(span*R);j++){
   const i=start+j;if(i>=n&&!loop)break;
   a[i%n]+=fn(j/R,j/(span*R));
  }
 }
 function chime(start,freq,vol=1,len=1.6,body=1){
  event(start,len,(t,u)=>vol*(1-exp(-t*280))*exp(-u*6.5)*(1-u*u)*(
   .7*sin(T*freq*t+.043*sin(23*t))+.258*sin(T*freq*2.006*t)*exp(-4*t)
   +body*.214*sin(T*freq*3.017*t)*exp(-8*t)+body*.092*sin(T*freq*4.314*t)*exp(-15*t)
  ));
 }
 function air(start,len,vol=.3,cut=.15,pitch=0){
  let v=0,w=0;
  event(start,len,(t,u)=>{
   v+=cut*(rng()-v);w+=(v-w)*cut*.16;
   return vol*(v-w)*sin(Math.PI*u)**1.34*(pitch===0?1:.52+.48*cos(T*pitch*t));
  });
 }
 compose(chime,air,event);
 let pk=0;
 for(let i=0;i<n;i++)pk=max(pk,abs(a[i]));
 let sq=0,jump=0,mid=0,lo=0,hi=0;
 const pcm=Buffer.alloc(n*2);
 for(let i=0;i<n;i++){
  const s=a[i]/pk*peak;
  sq+=s*s;hi+=(s-hi)*.59;lo+=(s-lo)*.071;mid+=(hi-lo)**2;
  if(i)jump=max(jump,abs(s-a[i-1]/pk*peak));
  pcm.writeInt16LE(round(s*32766),i*2);
 }
 let seam=abs((a[0]-a[n-1])/pk*peak);
 if(!Number.isFinite(pk)||pk===0||peak>=1||seam>jump+.00001)throw Error(id);
 index[id]={offset,size:pcm.length,loop,hz:R};
 console.log(id,'秒',duration,'峰值',peak,'均方根',Math.sqrt(sq/n).toFixed(5),'中频近似',Math.sqrt(mid/n).toFixed(5),'接头相邻差',seam.toFixed(6),'最大相邻差',jump.toFixed(6));
 blocks.push(pcm);offset+=pcm.length;
}
lane('market',24,true,.60,(bell,air,event)=>{
 for(let i=0;i<18;i++)air(i*1.313,2.85+.85*rng(),.23,.029,.69);
 for(let i=0;i<60;i++)air(.4+i*.393,.29+.19*rng(),.014,.29);
 for(let [t,f] of [[1.3,714],[1.63,1071],[6.26,535],[10.27,714],[10.56,802.7],[16.21,1071],[18.5,535],[22.73,1071]])bell(t,f,.034,2.73);
 event(0,24,t=>.01*sin(2*T*t/24)*cos(T*89*t)+.012*cos(4*T*t/24)*sin(T*179*t));
});
lane('water',12,true,.58,(bell,air,event)=>{
 for(let i=0;i<32;i++)air(i*.375,1.1,.23,.122);
 for(let i=0;i<27;i++){
  const f=510+290*rng();
  event(.38+i*.427+.18*rng(),.183,(t,u)=>.059*sin(T*(f*t+f*t*t*2.76))*sin(Math.PI*u)*exp(-u*4.82));
 }
 bell(10.062,730,.072,1.6);
});
lane('song',32,true,.64,(bell,air,event)=>{
 // 八小节原谱，木弦泛音落在汤碗应声之后。回到开头前留两拍呼吸。
 let notes=[0,7,9,12,9,7,2,4,0,4,7,14,12,9,7,4,2,7,9,4,7,0];
 let times=[0,1.5,2,3,4.5,5.25,6.75,7.5,9.5,11,12,13.5,14.25,15,16.5,18,19.5,21,22.5,24,26.5,28.25];
 for(let j=0;j<notes.length;j++){
  let f=220*2**(notes[j]/12);
  bell(times[j],f,.32+.073*rng(),2.94,.41);
  bell(times[j]+.204,f*.999,.058,2.27,.21);
  if(j%3===0)bell(times[j]+.026,110*2**([0,0,7,2,0,7,2,0][j/3]/12),.244,4.13,.1);
 }
});
for(let [name,pitches,len] of [
 ['harvest',[713,1070],.56],['dry',[583,875,1166],.72],['mill',[189,284],.68],
 ['blend',[440,659,880],.82],['taste',[554,659,830,1108],1.05],
 ['trade',[1170,1560],.48],['story',[460,690],.54],['return',[440,554,659,880],1.41],
 ['cancel',[281],.29],['foot',[106],.19],['ready',[715,954],.85]]){
 lane(name,len,false,.59,(bell,air,event)=>{
  const rough=['harvest','dry','mill','foot'].includes(name);
  air(.001,len*.54,rough?.76:.13,rough?.233:.178);
  if(name==='mill')for(let i=0;i<4;i++)air(i*.14,.192,.86,.19,32);
  for(let j=0;j<pitches.length;j++){
   let at=.012+j*len/(2.21*pitches.length);
   bell(at,pitches[j],rough?.137:.42,len-at,rough?1:.55);
  }
 });
}
// 沿路分轨追加，保留首版十四轨的原始字节。音高按循环整数周安排，跨尾气声折回开头。
lane('wind',9,true,.54,(bell,air,event)=>{
 for(let j=0;j<6;j++)air(j*1.5,.97+1.776*abs(rng()),.23,.051,.731);
 event(0,9,t=>{
  const u=T*t/9;
  return (.042+.017*cos(2*u))*sin(1746*u+.81*sin(3*u))+.024*sin(2621*u+.37*sin(4*u))*sin(2*u);
 });
 for(let [at,f] of [[.317,388],[2.16,582],[2.573,776],[6.149,388],[7.814,873]])bell(at,f,.041,1.71,.61);
});
lane('salt',11,true,.51,(bell,air,event)=>{
 for(let j=0;j<8;j++)air(j*1.375,2.28,.174,.019);
 for(let j=0;j<4;j++){
  const t=.25+2.75*j+.452*rng();
  air(t,.41,.31,.241);
  for(let k=0;k<4;k++)bell(t+.023+k*k*.042,1289+89*k+317*rng(),.028/(1+k*.473),.547,.919);
  bell(t+.479,241.5,.026,2.36,.711);
 }
 event(0,11,t=>.018*cos(T*108*t)*cos(T*t/11));
});
lane('post',1.54,false,.59,(bell,air)=>{
 air(0,.329,.13,.179);
 for(let [t,f,v] of [[.018,326,.59],[.118,489,.411],[.341,652,.239],[.482,978,.149]])bell(t,f,v,1.54-t,.594);
});
writeVolumes(out,'sound',blocks);
writeFileSync(join(out,'20_saffron_sound.json'),JSON.stringify(index));
