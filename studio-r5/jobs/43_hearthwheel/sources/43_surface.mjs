// 材质图集的函数原件。每格 256²，颜色按 sRGB，RG 为切线法线 XY，B 为粗糙度。
import fs from 'node:fs'
import path from 'node:path'
import {deflateSync,crc32} from 'node:zlib'
import {data, tau, sin,cos,mats,writableMaster} from './43_mesh.mjs'
writableMaster('43_tones.png','43_grip.png')
const D=256,W=D*4
const mix=(a,b,t)=>a+(b-a)*t
const frac=x=>x-Math.floor(x)
const sat=x=>Math.max(0,Math.min(1,x))
const smooth=t=>t*t*(3-2*t)
const band=(x,s)=>smooth(sat(1-Math.abs(frac(x)-.5)/s))
const mapCol=[[108,125,132],[128,75,47],[191,129,75],[69,75,78],[184,119,54],[206,158,94],[52,78,88],[189,165,132],[161,53,32],[158,117,71],[96,133,74],[235,218,184],[70,91,92],[59,136,128],[115,72,57],[255,184,87]]
const rough=[.77,.71,.65,.38,.32,.68,.47,.83,.45,.83,.57,.67,.87,.23,.8,.74]
const hash=(x,y,s)=>{
 let r=(Math.imul(x,374761393)+Math.imul(y,668265263)+Math.imul(s,93187))|0
 r=Math.imul(r^(r>>>13),1274126177); return ((r^(r>>>16))>>>0)/4294967296
}
function noise(x,y,u,v,s) {
 x=frac(x)*u;y=frac(y)*v
 let a=Math.floor(x),b=Math.floor(y),c=(a+1)%u,d=(b+1)%v
 return mix(mix(hash(a,b,s),hash(c,b,s),smooth(x-a)),mix(hash(a,d,s),hash(c,d,s),smooth(x-a)),smooth(y-b))-.5
}
function sample(k,x,y){
 const fine=hash(x*D|0,y*D|0,k)-.5, p=noise(x,y,5,5,k),q=noise(x,y,16,16,k+17),s=noise(x,y,47,52,k+37)
 let t=1+p*.23+q*.13+s*.092+fine*.083, h=p*.33+q*.16+s*.095+fine*.047,green=0,red=0,blue=0,r=rough[k]
 if(k===0||k===12||k===6){
   const w=noise(x,y,3,7,k+2)*.072+q*.014+s*.005
   const ridge=sin((y*11+x*3+w*15)*tau)*.035, l=noise(x,y+w,7,86,k)
   const cut=band(x*2-y*3+p*.38+q*.11+s*.039,.014)*sat(.31+p+q)
   const cave=band(y*4+w*6-x,.021)*sat(.47-q-s)
   const mica=Math.pow(sat(s*.71+fine+.29),8)
   const moss=smooth(sat((p+q*.42+s*.25-(k===12?.01:.28))*5.5))
   t+=ridge+l*.19-cut*.46-cave*.37+mica*.21-moss*.29;h+=ridge+l*.31-(cut+cave)*.57
   green+=moss*18; red+=moss*6;blue-=moss*23;r+=moss*.08-cut*.13
 }else if([1,2,8].includes(k)){
   const dx=frac(x-.19)-.5,dy=frac(y-.08)-.5
   const knot=Math.exp(-100*dx*dx-620*dy*dy), a=(y+dy*knot*2.5+noise(x,y,3,5,2)*.041+p*.023)
   const b=sin(a*22*tau+noise(x,a,4,33,6)*3), fibres=noise(x,a,4,121,k)
   const pores=band(a*37+q*.28,.08)*sat(.97+p*2.5)
   const crack=band(a*16+fibres*.038,.028)*sat(q+noise(x,a,8,13,1))
   const wear=sat((s+.5*q+fine*.4-.332)*3)
   t+=b*.062+fibres*.19-knot*.42-pores*.142-crack*.48
   h+=b*.046+fibres*.164-pores*.072-crack*.33
   if(k===8){green+=wear*51;blue+=wear*24;red+=wear*19;r+=wear*.24}
 }else if(k===3||k===4||k===13) {
   const patina=smooth(sat((p*.71+q+s*.438+fine*.18-.261)*4))
   const scratch=band(28*x-17*y+s*.22,.025)*sat(2*noise(x,y,4,5,18)+.15)
   t+=scratch*.39-patina*.23+noise(x,y,6,123,32)*.078
   h=h*.18+patina*.071-scratch*.062;r+=patina*.244+q*.11
   if(k===4){red-=52*patina;green+=24*patina;blue+=41*patina}
   if(k===3){red+=56*patina;green+=8*patina;blue-=11*patina}
   if(k===13){blue+=p*28;green+=q*28;red+=scratch*28}
 }else if(k===5||k===9||k===15) {
   let u=x*12+(k===9?y*16:0),v=y*12-(k===9?x*8:0)
   const a=Math.floor(u)+Math.floor(v),b=band(u,.5),c=band(v,.5)
   const weave=(a&1)?b*(.7+.3*c):c*(.7+.3*b)
   const groove=Math.max(0,1-4*(b+c))
   const f=sin(7*tau*((a&1)?u:v))
   const strength=k===15?.26:1
   t+=(weave*.238-.112-groove*.24+f*.041)*strength;h+=(weave*.318-groove*.41+f*.027)*strength
 }else if(k===14){
   const u=x*3+(Math.floor(y*8)&1)*.5+s*.016,v=y*8+s*.047
   const mortar=Math.max(band(u+.5,.025),band(v+.5,.059))
   t+=hash(Math.floor(u)%3,Math.floor(v),k)*.16-mortar*.485;h-=mortar*.393
 }else if(k===10){
   let a=band(x*2+Math.sin(y*tau)*.03,.046),b=band(y*13+Math.abs(frac(x*2)-.5)*6,.066)
   t+=a*.26+b*.129;h+=a*.176+b*.056;green+=p*23
 }else{
   const flake=sat((s+q*.54+fine*.31-.462)*7)
   if(k===11){t=.989+(t-1)*.34;h*=.65}else{t-=flake*.22;h-=flake*.139}
 }
 return [[red,green,blue].map((v,i)=>Math.max(0,Math.min(255,Math.round(mapCol[k][i]*t+v)))),h,sat(r+s*.086)]
}
const u32=n=>{let a=Buffer.alloc(4);a.writeUInt32BE(n>>>0);return a}
function chunk(k,buf){
 const t=Buffer.concat([Buffer.from(k),buf]);return Buffer.concat([u32(buf.length),t,u32(crc32(t))])
}
function encode(name,pix) {
 const stride=W*3+1,out=Buffer.alloc(W*stride)
 for(let y=0;y<W;y++){
   out[y*stride]=1
   for(let i=0;i<W*3;i++)out[y*stride+i+1]=pix[y*W*3+i]-(i<3?0:pix[y*W*3+i-3])
 }
 const header=Buffer.concat([u32(W),u32(W),Buffer.from([8,2,0,0,0])])
 fs.writeFileSync(path.join(data,name),Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',header),chunk('IDAT',deflateSync(out,{level:6})),chunk('IEND',Buffer.alloc(0))]))
}
const albedo=Buffer.alloc(W*W*3), physical=Buffer.alloc(albedo.length)
for(let k=0;k<16;k++){
 const hs=new Float32Array(D*D)
 const ix=(x,y)=>((Math.floor(k/4)*D+y)*W+k%4*D+x)*3
 for(let y=0;y<D;y++)for(let x=0;x<D;x++){
   const [col,h,r]=sample(k,x/D,y/D)
   const o=ix(x,y);hs[x+y*D]=h
   albedo.set(col,o);physical[o+2]=Math.round(r*255)
 }
 const read=(x,y)=>hs[(x+D)%D+(y+D)%D*D]
 for(let y=0;y<D;y++)for(let x=0;x<D;x++){
   const a=(read(x-1,y)-read(x+1,y))*1.34,b=(read(x,y-1)-read(x,y+1))*1.34,n=127/Math.hypot(a,b,1)
   let o=ix(x,y);physical[o]=Math.round(128+a*n);physical[o+1]=Math.round(128+b*n)
 }
}
encode('43_tones.png',albedo);encode('43_grip.png',physical)
console.log('已计算',mats.length,'组可平铺材质，图集边长',W)
