// 金蕊岩城的米制建模工具。局部原点是出生点，Y 向上。三角面一次定义，分别送往绘制、碰撞和取高。
import { deflateSync } from 'node:zlib';
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import {writeVolumes} from './20_volumes.mjs';
export const PI=Math.PI, TAU=PI*2, {cos,sin,hypot,sqrt,min,max,abs,floor}=Math;
export const add=(a,b)=>a.map((v,i)=>v+b[i]), sub=(a,b)=>a.map((v,i)=>v-b[i]);
export const mul=(a,k)=>a.map(v=>v*k), dot=(a,b)=>a.reduce((v,x,i)=>v+x*b[i],0);
export const mix=(a,b,t)=>add(mul(a,1-t),mul(b,t));
export const cross=([x,y,z],[u,v,w])=>[y*w-z*v,z*u-x*w,x*v-y*u];
export const norm=a=>mul(a,1/(hypot(...a)||1));
export const Y=[0,1,0], X=[1,0,0], Z=[0,0,1];
export const around=(p,r,a,h=0)=>add(p,[r*cos(a),h,r*sin(a)]);
export const lift=(p,h)=>add(p,[0,h,0]);
export function dice(s=20) {
  return (a=0,b=1)=>{s=(Math.imul(s,1664525)+1013904223)>>>0;return a+(b-a)*(s/4294967296)};
}
export const random=dice(20113);
export const paint=(type,hex,gain=1)=>[type,...[16,8,0].map(b=>min(1,((parseInt(hex,16)>>b)&255)/255*gain))];
export const tone=([k,...rgb],gain)=>[k,...rgb.map(v=>max(0,min(1,v*gain)))];
// 编号与 20_stone.gdshader 保持一致。颜色为颜料的 sRGB 原色。
export const M={
 stone:paint(0,'ca9163'), pale:paint(0,'f1c98d'), rouge:paint(0,'b66842'), plaster:paint(0,'f0c596'),
 road:paint(1,'bc9177'), blue:paint(1,'51858a'), dark:paint(1,'65555b'), slate:paint(12,'526271'),
 cliff:paint(2,'966455'), ridge:paint(2,'bb7654'), cool:paint(2,'5a4952'), salt:paint(2,'ffcf8b'),
 wood:paint(3,'79412c'), black:paint(3,'442736'), cedar:paint(3,'bf6940'), reed:paint(3,'c89154'),
 brass:paint(4,'dca151'), gold:paint(4,'ffcc62'), iron:paint(4,'61424a'), copper:paint(4,'bb6240'),
 jade:paint(5,'268984'), teal:paint(5,'185662'), indigo:paint(5,'26394c'), bone:paint(5,'ffedc5'), clay:paint(5,'d47a51'),
 wine:paint(6,'b6373d'), sun:paint(6,'f89823'), turquoise:paint(6,'179791'), cream:paint(6,'ffe0a9'), plum:paint(6,'734060'),
 flame:paint(7,'ffbf59'), light:paint(7,'ffe09e'), opal:paint(7,'71ddc5'),
 silk:paint(8,'e0603b'), saffron:paint(8,'ffb331'), scarf:paint(8,'138d8d'), ribbon:paint(8,'ffd8a0'),
 leaf:paint(9,'61783f'), fern:paint(9,'91aa62'), root:paint(9,'295e55'),
 pool:paint(10,'26717b'), window:paint(11,'f2a04f'), dye:paint(10,'7d3158'),
 spice:paint(13,'eb6519'), red:paint(13,'cb2720'), seed:paint(13,'ffbe27'), tea:paint(13,'8fb444'),
 crocus:paint(14,'bd84ce'), lilac:paint(14,'f7b6da'), ivory:paint(14,'fff0d4'), stigma:paint(14,'ff4219')
};

const groups=new Map();
const city={format:5,origin:[8192,-228,-4096],groups:[],floors:[],solids:[],features:[],houses:[],routes:{},profiles:{},landmarks:[]};
export {city};
let ctx=null;
let origin=[0,0,0],yaw=0;
export function tr([x,y,z]){
 return [origin[0]+x*cos(yaw)-z*sin(yaw),origin[1]+y,origin[2]+x*sin(yaw)+z*cos(yaw)];
}
export function at(center,angle,fn){
 const o=origin,r=yaw;origin=tr(center);yaw+=angle;
 try {fn()} finally {origin=o;yaw=r}
}
export function group(id,tier=0,switchKey='',fn){
 const before=ctx,key=`${id}:${tier}:${switchKey}`;
 if(!groups.has(key))groups.set(key,{name:`20_saffron_${id}`,tier,switchKey,v:[],n:[],c:[],uv:[],hard:[],lens:[],lo:[Infinity,Infinity,Infinity],hi:[-Infinity,-Infinity,-Infinity]});
 ctx=groups.get(key);
 try{fn()}finally{ctx=before}
}
export function detail(tier,fn){
 group(ctx.name.slice('20_saffron_'.length),tier,ctx.switchKey,fn);
}
export function feature(id,kind,title,pos,stand,body='',opts={}){
 const full=`20_saffron_${id}`;
 if(city.features.some(f=>f.id===full))throw Error(full);
 city.features.push({id:full,kind,title,pos:tr(pos),stand:tr(stand),body,...opts});
}
function vertex(p,n,m,w=0){
 ctx.v.push(...p);ctx.n.push(...n);ctx.c.push(m[1],m[2],m[3],1);ctx.uv.push(m[0],w);
 for(let i=0;i<3;i++){ctx.lo[i]=min(ctx.lo[i],p[i]);ctx.hi[i]=max(ctx.hi[i],p[i])}
}
// 右手法线，导出时改为 Godot 正面顺时针。w 是织物的悬垂权重。
export function tri(a,b,c,m,mode='',w=[0,0,0]){
 a=tr(a);b=tr(b);c=tr(c);
 let n=cross(sub(b,a),sub(c,a));
 if(hypot(...n)<1e-9)return;
 if(mode==='floor' && n[1]<0){[b,c]=[c,b];n=mul(n,-1)}
 n=norm(n);
 if(m){
  vertex(a,n,m,w[0]);vertex(c,n,m,w[2]);vertex(b,n,m,w[1]);
 }
 if(mode==='floor'){
  if(n[1]<.79)throw Error(`路面坡度超限 ${a} ${n}`);
  city.floors.push([...a,...c,...b].map(Math.fround));
 }
 if(mode==='lens')ctx.lens.push(...a,...c,...b);
 else if(mode==='floor'||mode==='hard')ctx.hard.push(...a,...c,...b);
}
export function quad(a,b,c,d,m,mode='',w=[0,0,0,0]){
 tri(a,b,c,m,mode,[w[0],w[1],w[2]]);
 tri(a,c,d,m,mode,[w[0],w[2],w[3]]);
}
export function rect(x0,x1,y,z0,z1,m,mode='floor'){
 quad([x0,y,z0],[x0,y,z1],[x1,y,z1],[x1,y,z0],m,mode);
}
export function volume(p,size,kind='rect',angle=0){
 city.solids.push([kind,...tr(p),...size,yaw+angle,ctx.switchKey]);
}
export function box(p,size,m,mode=''){
 const [x,y,z]=p,[u,v,w]=mul(size,.5);
 const a=[x-u,y-v,z-w],b=[x+u,y-v,z-w],c=[x+u,y-v,z+w],d=[x-u,y-v,z+w];
 const A=lift(a,v*2),B=lift(b,v*2),C=lift(c,v*2),D=lift(d,v*2);
 if(mode==='hard')volume(p,size);
 quad(a,A,B,b,tone(m,.94),mode);
 quad(b,B,C,c,m,mode);
 quad(c,C,D,d,m,mode);
 quad(d,D,A,a,tone(m,.97),mode);
 quad(A,D,C,B,tone(m,1.05),mode);
 quad(a,b,c,d,tone(m,.75),mode);
}
export function beam(a,b,r,m,segments=6,mode='',r2=r){
 const axis=norm(sub(b,a)),u=norm(cross(axis,abs(axis[1])<.9?Y:X)),v=cross(axis,u);
 const edge=i=>add(mul(u,cos(TAU*i/segments)),mul(v,sin(TAU*i/segments)));
 for(let i=0;i<segments;i++){
  let e=edge(i),f=edge(i+1),A=add(a,mul(e,r)),B=add(a,mul(f,r)),C=add(b,mul(f,r2)),D=add(b,mul(e,r2));
  quad(A,B,C,D,m,mode);tri(a,B,A,m,mode);tri(b,D,C,m,mode);
 }
}
export function ring(p,r,y0,y1,m,n=12,r1=r,phase=0,mode=''){
 for(let i=0;i<n;i++){
  const a=i/n*TAU+phase,b=(i+1)/n*TAU+phase;
  quad(around(p,r,a,y0),around(p,r1,a,y1),around(p,r1,b,y1),around(p,r,b,y0),m,mode);
 }
}
export function turned(p,profile,m,n=12,mode='',phase=0){
 for(let i=0;i<profile.length-1;i++){
  let [r,h,c]=profile[i],[rr,hh]=profile[i+1];
  ring(p,r,h,hh,c||m,n,rr,phase,mode);
 }
 if(mode==='hard'){
  let r=max(...profile.map(f=>f[0])),h=max(...profile.map(f=>f[1])),l=min(...profile.map(f=>f[1]));
  volume(lift(p,(l+h)/2),[r*2,h-l,r*2],'disc');
 }
}
export function cable(path,r,m,n=5){
 for(let i=1;i<path.length;i++)beam(path[i-1],path[i],r,m,n);
}
export function sag(a,b,depth,t){return lift(mix(a,b,t),-depth*4*t*(1-t))}
export function rope(a,b,depth,r,m,n=10){
 cable(Array.from({length:n+1},(_,i)=>sag(a,b,depth,i/n)),r,m);
}
export function planeDrape(a,b,c,d,m,bow=.18,n=8,weight=.35){
 const pt=(u,v)=>lift(mix(mix(a,b,u),mix(d,c,u),v),-sin(u*PI)*bow*(.65+v*.35)-sin(v*PI)*bow*.55);
 for(let i=0;i<n;i++)for(let j=0;j<3;j++){
  let t=i/n,v=j/3,s=(i+1)/n,w=(j+1)/3;
  quad(pt(t,v),pt(s,v),pt(s,w),pt(t,w),tone(m,1+.035*sin(i*TAU*.33)),'',[v*weight,v*weight,w*weight,w*weight]);
 }
}
export function dump(base){
 let parts=[],offset=0,faces=0,colliders=0;
 for(let g of groups.values()){
  if(!g.v.length&&!g.hard.length&&!g.lens.length)continue;
  const bytes=a=>Buffer.from(new Float32Array(a).buffer);
  let raw=Buffer.concat([bytes(g.v),bytes(g.n),bytes(g.c),bytes(g.uv),bytes(g.hard),bytes(g.lens)]);
  const zipped=deflateSync(raw,{level:6});
  const v=g.v.length/3,h=g.hard.length/3,l=g.lens.length/3;
  if(!g.v.every(Number.isFinite)||!g.c.every(Number.isFinite)||!g.n.every(Number.isFinite)||!g.uv.every(Number.isFinite))throw Error(g.name);
  if(g.lo[0]<-2048-.0001||g.hi[0]>=2048||g.lo[2]<-2048||g.hi[2]>2048.0001||g.lo[1]<-452||g.hi[1]>=132)throw Error(`${g.name} 越界 ${g.lo} ${g.hi}`);
  city.groups.push({name:g.name,tier:g.tier,state:g.switchKey,bounds:[g.lo,g.hi],offset,size:zipped.length,raw:raw.length,v,h,l});
  parts.push(zipped);offset+=zipped.length;faces+=v/3;colliders+=(h+l)/3;
 }
 writeVolumes(base,'mesh',parts);
 writeFileSync(join(base,'20_saffron_index.json'),JSON.stringify(city,(_,v)=>typeof v==='number'?Math.round(v*1e6)/1e6:v));
 console.log(JSON.stringify({分批:city.groups.length,绘制三角面:faces,碰撞三角面:colliders,地面三角面:city.floors.length,包字节:offset,功能建筑:city.houses.length,交互:city.features.length,路线:Object.keys(city.routes).length},null,2));
}
