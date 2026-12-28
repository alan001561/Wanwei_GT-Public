// 只读核验。读取交付的实卷与场景索引，独立于建模程序和上次控制台统计。
import {readFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {join} from 'node:path';
import {inflateSync,zstdDecompressSync} from 'node:zlib';
import {readVolumes,sha} from './20_volumes.mjs';
const root=fileURLToPath(new URL('../project/districts/glass_deep/20_saffron/',import.meta.url));
const get=name=>JSON.parse(readFileSync(join(root,'20_saffron_'+name+'.json'),'utf8'));
const data=get('index'),wav=get('sound');
const mesh=readVolumes(root,'mesh'),audio=readVolumes(root,'sound');
const demand=(ok,label)=>{if(!ok)throw Error(label)};
const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
const gates={
 D19_20:{end:[-2048,-60,160],axis:2,depth:0,sign:1,area:0,count:0},
 D20_25:{end:[-544,-24,2048],axis:0,depth:2,sign:-1,area:0,count:0}
};
const key=v=>Array.from(v,x=>Math.round(x*1e6)).join(',');
const floor=new Set(data.floors.map(key)),drawn=new Set(),collided=new Set(),cells=new Set();
const counters={draw:0,physics:0,raw:0,cross:0,offset:0};
const surfaces=new Set(),tiers=[0,0,0],chunks=new Set();
function clipped(polygon,axis,bound,side){
 const result=[];
 let prev=polygon.at(-1);
 if(!prev)return result;
 let last=(prev[axis]-bound)*side;
 for(const a of polygon){
  let t=(a[axis]-bound)*side;
  if((t>=0)!==(last>=0)){
   const r=last/(last-t);
   result.push(a.map((v,i)=>prev[i]+(v-prev[i])*r));
  }
  if(t>=0)result.push(a);
  prev=a;last=t;
 }
 return result;
}
function aperture(v,gate,material,g){
 const {end,axis,depth,sign}=gates[gate];
 let xyz=[0,3,6].map(j=>[v[j+axis]-end[axis],v[j+1]-end[1],(v[j+depth]-end[depth])*sign]);
 if(xyz.every(p=>p[2]>16)||xyz.every(p=>p[2]<0))return;
 if(xyz.every(p=>p[1]===0)){
  if(material<0)return;
  const [a,b,c]=xyz;
  if(xyz.some(p=>p[2]>16))return;
  demand(material===12&&xyz.every(p=>Math.abs(p[0])<=6),gate+' 路面材料或宽度');
  gates[gate].area+=.5*Math.abs((b[0]-a[0])*(c[2]-a[2])-(c[0]-a[0])*(b[2]-a[2]));
  gates[gate].count++;
  return;
 }
 // 依次裁进开口的六个半空间。允许恰在墙面、地坪和拱脚上的三角面。
 for(let [axis,bound,side] of [[0,-5.99999,1],[0,5.99999,-1],[1,.00001,1],[1,6.99999,-1],[2,0,1],[2,16,-1]]){
  xyz=clipped(xyz,axis,bound,side);
 }
 demand(!xyz.length,`${gate} 12 × 7 × 16 米开口被 ${g.name} 侵入`);
}
function verifyTriangle(v,n,uv,g){
 const ax=v[3]-v[0],ay=v[4]-v[1],az=v[5]-v[2],bx=v[6]-v[0],by=v[7]-v[1],bz=v[8]-v[2];
 const x=ay*bz-az*by,y=az*bx-ax*bz,z=ax*by-ay*bx;
 const size=Math.hypot(x,y,z);
 if(size<1e-10||!Number.isFinite(size))throw Error(g.name+' 退化三角面');
 if(n){
  const facing=(x*n[0]+y*n[1]+z*n[2])/size;
  if(facing>-.97||Math.abs(Math.hypot(n[0],n[1],n[2])-1)>.00001)throw Error(`${g.name} 法线与顺时针顶点不符 ${facing}`);
  if(uv[0]!==uv[2]||uv[2]!==uv[4]||!Number.isInteger(uv[0])||uv[0]<0||uv[0]>14)throw Error(g.name+' 工艺索引');
  surfaces.add(uv[0]);
 }
 if((!n||n[1]>.7899)&&y<0){
  const id=key(v);
  if(floor.has(id))(n?drawn:collided).add(id);
 }
 if(v[0]<-2015||v[3]<-2015||v[6]<-2015)if(g.state!=='D19_20')aperture(v,'D19_20',uv?uv[0]:-1,g);
 if(v[2]>2015||v[5]>2015||v[8]>2015)if(g.state!=='D20_25')aperture(v,'D20_25',uv?uv[0]:-1,g);
}
demand(data.format===5&&same(data.origin,[8192,-228,-4096]),'岛内原点');
for(const g of data.groups){
 const id=[g.name,g.state,g.tier].join('/');
 demand(!chunks.has(id)&&g.name.startsWith('20_saffron_')&&[0,1,2].includes(g.tier),id+' 命名、细节档或重号');
 chunks.add(id);
 demand(g.offset===counters.offset&&g.v%3===0&&g.h%3===0&&g.l%3===0,id+' 偏移与面数');
 counters.offset+=g.size;
 if((g.offset>>20)!==((counters.offset-1)>>20))counters.cross++;
 const bytes=inflateSync(mesh.subarray(g.offset,counters.offset));
 demand(bytes.length===g.raw&&g.raw===g.v*48+(g.h+g.l)*12,id+' 解压字节不符');
 const floats=new Float32Array(bytes.buffer,bytes.byteOffset,bytes.length/4);
 demand(floats.every(Number.isFinite),id+' 非有限量');
 const normals=floats.subarray(g.v*3,g.v*6),colors=floats.subarray(g.v*6,g.v*10),uvs=floats.subarray(g.v*10,g.v*12);
 demand(colors.every(x=>x>=0&&x<=1),id+' 颜料越界');
 for(let i=0;i<g.v;i+=3){
  const tri=floats.subarray(i*3,i*3+9);
  verifyTriangle(tri,normals.subarray(i*3,i*3+3),uvs.subarray(i*2,i*2+6),g);
 }
 for(let j=g.v*12;j<floats.length;j+=9)verifyTriangle(floats.subarray(j,j+9),null,null,g);
 for(const [begin,end] of [[0,g.v*3],[g.v*12,floats.length]]){
  for(let k=begin;k<end;k+=3){
   const x=floats[k],y=floats[k+1],z=floats[k+2];
   if(x< -2048||x>=2048||z< -2048||z>2048||y< -452||y>=132)throw Error(id+' 顶点越界');
   if(z===2048&&(Math.abs(x+544)>6||y< -24||y> -14))throw Error(id+' 南边仅允许冻结剖面端点');
  }
 }
 counters.draw+=g.v/3;counters.physics+=(g.h+g.l)/3;counters.raw+=bytes.length;tiers[g.tier]++;
}
for(const f of data.floors){
 for(let i=0;i<9;i+=3){
  let ix=Math.floor((8192+f[i]+16384)/256),iz=Math.floor((-4096+f[i+2]+16384)/256);
  if(iz<56)cells.add(`${ix},${iz}`);
 }
}
demand(counters.offset===mesh.length&&surfaces.size===15,'几何流不连续或工艺缺失');
demand(drawn.size===floor.size&&collided.size===floor.size,`同源路面不符 绘制 ${drawn.size} 碰撞 ${collided.size} 取高 ${floor.size}`);
console.log('20_saffron 实卷只读复核，Node',process.version);
console.log('几何流 SHA-256',sha(mesh),'物理分卷',get('mesh_volumes').parts.length,'跨卷组',counters.cross);
console.log('绘制面',counters.draw,'碰撞面',counters.physics,'分组',chunks.size,'细节档分组',tiers,'工艺',surfaces.size);
console.log('取高面',data.floors.length,'去重',floor.size,'实绘吻合',drawn.size,'碰撞吻合',collided.size,'地坪顶点命中寻址格',cells.size,'/ 256，未推算覆盖面积');
for(let gate in gates){
 const meta=data.profiles[gate],q=gates[gate];
 demand(q.area===192&&same(q.end,meta.position)&&meta.material==='deep_slate_01',gate+' 冻结路面不足');
 console.log('实体剖面',gate,'开门后的地坪',q.count,'面',q.area,'平方米，12 米宽、净高 7 米、向内 16 米，绘制及碰撞三角面未侵入');
}
const ids=new Set(data.features.map(x=>x.id));
demand(ids.size===47&&data.houses.length===24&&data.wayfinding.length===21,'交互数或指路牌数量有变');
for(const f of data.features){
 demand(f.id.startsWith('20_saffron_')&&f.stand.length===3&&f.pos.length===3&&f.title&&f.body,'实物缺值 '+f.id);
}
for(let j=0;j<24;j++)for(let tag of ['before','visit'])demand(data.groups.some(g=>g.state===`${tag}_${j}`&&g.v>18),'店内实物缺失 '+j);
console.log('实物点',ids.size,'另有归灯台 1 处，指路牌',data.wayfinding.length,'功能建筑',data.houses.length);
let offset=0,peak=0,song=0,action=0,foot=0,loops=0,cross=0;
const signatures=new Set();
for(let [name,track] of Object.entries(wav)){
 const bytes=audio.subarray(track.offset,track.offset+track.size);
 demand(offset===track.offset&&bytes.length===track.size&&track.size%2===0&&track.hz===24000,'音轨索引不符 '+name);
 offset+=track.size;
 if((track.offset>>20)!==((offset-1)>>20))cross++;
 const signature=sha(bytes);
 demand(!signatures.has(signature),'重复采样 '+name);
 signatures.add(signature);
 const pcm=new Int16Array(bytes.buffer,bytes.byteOffset,bytes.length/2);
 let p=0,jump=0,square=0,dc=0;
 for(let j=0;j<pcm.length;j++){
  const q=pcm[j]/32768;
  p=Math.max(p,Math.abs(q));dc+=q;square+=q*q;
  if(j)jump=Math.max(jump,Math.abs(pcm[j]-pcm[j-1])/32768);
 }
 const seam=Math.abs(pcm[0]-pcm.at(-1))/32768;
 demand(p<.99&&p>.01&&Math.abs(dc/pcm.length)<.02&&seam<=jump+.0001,name+' 采样异常');
 if(track.loop){
  loops++;
  if(name==='song')song=p;else peak=Math.max(peak,p);
 }else if(name==='foot')foot=p;else action=Math.max(action,p);
 console.log(name,track.loop?'循环':'动作','秒',pcm.length/track.hz,'峰',p.toFixed(6),'均方根',Math.sqrt(square/pcm.length).toFixed(6),'首尾差',seam.toFixed(6),'最大邻差',jump.toFixed(6),'原件',signature.slice(0,16));
}
demand(offset===audio.length&&signatures.size===17&&loops===5,'音频重组不全');
const original=sha(audio.subarray(0,3628320));
demand(original==='6aeac675e70907004084069b1fd5436bf60b5be5b1744337e165eb79c1d4e3ba','上阶段十四轨字节改变');
const level=peak*.41+song*.22*.8+action*.263*3+foot*.263*.234;
demand(level<.95,'本区混音理论峰值留量不足');
console.log('音频流 SHA-256',sha(audio),'物理分卷',get('sound_volumes').parts.length,'跨卷轨',cross);
console.log('前十四轨 SHA-256',original,'单区理论同相峰值上界',level.toFixed(6),'未测宿主混合或外放');
const master=zstdDecompressSync(readFileSync(new URL('./mothers/20_saffron.blend',import.meta.url)));
demand(master.subarray(0,7).toString()==='BLENDER'&&!/[A-Za-z]:[\\/]/.test(master.toString('latin1'))&&!master.includes(Buffer.from('Users\\')),'母件格式或本机路径');
const plants=JSON.parse(readFileSync(new URL('./mothers/20_botany.json',import.meta.url)));
demand(same(Object.keys(plants).sort(),['crocus','lantern']),'母件清单');
for(let [key,a] of Object.entries(plants)){
 demand(Math.abs(Math.min(...a.v.map(q=>q[1])))<.00001,'母件落脚点偏离 '+key);
 console.log('母件',key,'顶点',a.v.length,'面',a.f.length);
}
console.log('20_saffron 结构复核完成。只记录几何、音频和源件数据，不作真绘结论。');
