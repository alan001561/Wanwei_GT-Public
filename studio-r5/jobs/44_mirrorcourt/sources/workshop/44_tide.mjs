// 南水榭补台与横向驳岸。沿现有可达面做差集，补面和行走碰撞由同一组三角导出。
import {readFileSync} from 'node:fs'
import {store} from './44_freeze.mjs'
import {deflateSync,inflateSync} from 'node:zlib'
import {strict as check} from 'node:assert'
import {Carve,M,zero,up,add,sub,mul,mix,dot,cross,len,unit} from './44_carve.mjs'
const dir=new URL('../../project/districts/glass_deep/44_mirrorcourt/library/',import.meta.url)
const file=id=>new URL(id,dir)
const plan=JSON.parse(readFileSync(file('44_plan.json')))
const land=readFileSync(file('44_ground.m44'))
const read=(o,n)=>inflateSync(land.subarray(o,o+n))
const [start,,size]=plan.collision[0]
const pts=read(start,size)
const get=(b,i)=>[b.readFloatLE(i),b.readFloatLE(i+4),b.readFloatLE(i+8)]
const triangles=[]
for(let j=0;j<pts.length;j+=36)triangles.push([get(pts,j),get(pts,j+12),get(pts,j+24)])
const southern=triangles.filter(row=>row.every(p=>p[1]===0)&&
  Math.max(...row.map(p=>p[2]))>=27 && Math.min(...row.map(p=>p[2]))<=38 &&
  Math.max(...row.map(p=>p[0]))>=-7 && Math.min(...row.map(p=>p[0]))<=6)
const chunks=new Map()
function geom(pos,kind) {
  const key=`${kind}:${Math.floor(pos[0]/180)}:${Math.floor(pos[2]/180)}`
  if(!chunks.has(key))chunks.set(key,new Carve(0))
  return chunks.get(key)
}
const stage=geom([0,0,32.57],'apron')
const contact=[]
const diffPaths=[]
const xy=(x,z)=>[x,0,z]
function top(a,b,c) {
  const det=cross(sub(b,a),sub(c,a))[1]
  if(Math.abs(det)<1e-6)return
  const tri=det<0?[a,b,c]:[a,c,b]
  contact.push(tri)
  const indices=tri.map(p=>stage.vert(p,[p[0],p[2]],'10/878b80'))
  stage.tri(indices[0],indices[2],indices[1])
}
const deck=[[-6.09,28.62],[-5.25,27.78],[4.25,27.78],[5.09,28.62],[5.09,36.52],[4.25,37.36],[-5.25,37.36],[-6.09,36.52]].map(p=>xy(...p))
const cuts=new Set(deck.map(p=>p[2]))
const edges=polygon=>polygon.map((a,i)=>[a,polygon[(i+1)%polygon.length]]).filter(([p,q])=>Math.abs(q[2]-p[2])>1e-7).map(([p,q])=>{
  const slope=(q[0]-p[0])/(q[2]-p[2])
  return {lo:Math.min(p[2],q[2]),hi:Math.max(p[2],q[2]),a:slope,b:p[0]-slope*p[2]}
})
const rim=edges(deck)
const old=southern.map(edges)
const f=(r,z)=>r.a*z+r.b
const addCut=z=>{if(z>27.78 && z<37.36)cuts.add(z)}
for(const e of old.flat()){
  addCut(e.lo);addCut(e.hi)
  for(const r of rim){
    const z=(e.b-r.b)/(r.a-e.a)
    if(z>Math.max(e.lo,r.lo)&&z<Math.min(e.hi,r.hi))addCut(z)
  }
}
function interval(edges,z){
  return edges.filter(e=>e.lo<z && e.hi>z).sort((a,b)=>f(a,z)-f(b,z))
}
const schedule=[...cuts].sort((a,b)=>a-b)
for(let i=1;i<schedule.length;i++) {
  const lo=schedule[i-1],hi=schedule[i],z=(lo+hi)/2
  if(hi-lo<1e-6)continue
  const [left,right]=interval(rim,z)
  const hits=old.map(row=>interval(row,z)).filter(row=>row.length).sort((a,b)=>f(a[0],z)-f(b[0],z))
  function ribbon(l,r) {
    if(f(r,z)-f(l,z)<.00002)return
    const a=xy(f(l,lo),lo),b=xy(f(r,lo),lo),c=xy(f(r,hi),hi),d=xy(f(l,hi),hi)
    top(a,b,c);top(a,c,d)
    if(l===left)diffPaths.push([a,d])
    if(r===right)diffPaths.push([c,b])
    if(Math.abs(lo-27.78)<1e-6)diffPaths.push([b,a])
    if(Math.abs(hi-37.36)<1e-6)diffPaths.push([d,c])
  }
  let edge=left
  for(const [a,b] of hits){
    if(f(b,z)<=f(edge,z)+1e-6)continue
    if(f(a,z)>=f(right,z))break
    ribbon(edge,a)
    edge=b
  }
  ribbon(edge,right)
}
function quad(tool,a,b,c,d,m,shade=1) {
  const l=len(sub(a,b)),h=len(sub(b,c))
  if(l<.0001 || h<.0001)return
  tool.sheet([[a,b],[d,c]],m,[l,h],false,(u,v)=>shade*(1-.24*v))
}
for(const [p,q] of diffPaths) {
  const n=unit(cross(sub(q,p),up))
  const pt=(p,h,d)=>add(p,add(mul(n,d),mul(up,h)))
  for(const [y,z,a,b,mat] of [[0,-.17,0,.038,M.bone],[-.17,-.263,.038,.021,M.slate],[-.263,-.989,.021,.033,M.slate],[-.989,-1.23,.033,.118,M.moss],[-1.23,-5.356,.118,.34,M.basalt]]){
    quad(stage,pt(p,y,a),pt(q,y,a),pt(q,z,b),pt(p,z,b),mat)
  }
}
// 一对随水位变色的分水条。台沿高于水面，水榭石柱脚落在可行走的新台面上。
for(const s of [-1,1]){
  const x=s>0?4.878:-5.883
  for(let j=0;j<8;j++){
    stage.cutStone([x,.015,29.101+j*.984],[.28,.03,.978],.012,j%3===1?M.bone:M.slate)
    if(j%2===0)stage.ring([x,.031,29.101+j*.984],.078,.008,M.verdigris)
  }
}
function footprint(t,x,z){
  const [p,q,r]=t,a=sub(q,p),b=sub(r,p),c=sub(xy(x,z),p)
  const den=a[0]*b[2]-a[2]*b[0]
  if(Math.abs(den)<1e-10)return false
  const v=(c[0]*b[2]-c[2]*b[0])/den,w=(a[0]*c[2]-a[2]*c[0])/den
  return v>=-1e-8 && w>=-1e-8 && v+w<=1.00000001
}
let renewed=0
for(const p of plan.props.filter(r=>r.p[2]>32 && r.p[2]<33 && ['44_pavilion','44_stone'].includes(r.m))) {
  const xy0=p.m==='44_pavilion'?[-3.47,3.47].flatMap(x=>[-2.91,0,2.91].map(z=>[x,z])):[[0,0]]
  for(const [u,v] of xy0){
    const x=p.p[0]+Math.cos(p.a)*u*p.s[0]+Math.sin(p.a)*v*p.s[2]
    const z=p.p[2]+Math.cos(p.a)*v*p.s[2]-Math.sin(p.a)*u*p.s[0]
    const before=southern.some(t=>footprint(t,x,z)),after=contact.some(t=>footprint(t,x,z))
    check.ok(before || after,'南水榭缺柱础或石足')
    check.notEqual(before,after)
    if(after)renewed++
    console.log('南水榭',p.m,x.toFixed(3),z.toFixed(3),before?'原面':'补台')
  }
}
check.equal(renewed,4)
for(const [a,b,c] of contact){
  const middle=mul(add(add(a,b),c),1/3)
  check.ok(!southern.some(t=>footprint(t,middle[0],middle[2])),'补面与原地面重叠')
}

// 仅在旧岸坡缺段处补低肩和风化岩。对接点用边端共享法线，所有地面、门洞和冻结接应段保持不动。
const pointKey=p=>p.map(v=>Math.round(v*2000)).join('_')
const edgeKey=(a,b)=>[pointKey(a),pointKey(b)].sort().join('|')
const counts=new Map(), banks=new Set()
for(const tri of triangles) for(let j=0;j<3;j++) {
  const a=tri[j],b=tri[(j+1)%3],k=edgeKey(a,b)
  if(!counts.has(k))counts.set(k,{a,b,third:tri[(j+2)%3],n:0})
  counts.get(k).n++
}
for(const r of plan.chunks.filter(t=>t.kind==='bank')){
  const buf=read(r.offset,r.compressed)
  for(let j=0;j<r.vertices;j+=4){
    const a=get(buf,j*12),b=get(buf,j*12+12)
    banks.add(edgeKey(a,b))
  }
}
const missing=[]
const normals=new Map()
for(const [key,{a,b,third,n}] of counts) {
  if(n!==1||banks.has(key))continue
  const midpoint=mix(a,b,.5)
  if(len(midpoint)<83 || len(sub(b,a))<2.5)continue
  if(Math.max(...[a,b].flatMap(p=>[Math.abs(p[0]),Math.abs(p[2])]))>=2017)continue
  if(Math.abs(a[1])+Math.abs(b[1])<.021)continue
  let normal=unit(cross(sub(b,a),up))
  if(dot(normal,sub(third,a))>0)normal=mul(normal,-1)
  for(const p of [a,b]){
    const id=pointKey(p)
    normals.set(id,add(normals.get(id)||zero,normal))
  }
  missing.push([a,b])
}
function berm(p){
  const n=unit(normals.get(pointKey(p)))
  const r=.52+.18*Math.sin(p[0]*.124+p[2]*.355)
  const form=[[0,0],[.48,-.097],[1.46+r*.53,-.52-r*.84],[2.273+r,-2.25-r],[4.65+r,-4.68-r],[7.82,-9.89],[7.11,-17.32],[5.36,-44.385],[4.1,-151-p[1]]]
  return form.map(([d,h])=>add(p,add(mul(n,d),mul(up,h))))
}
for(const [p,q] of missing){
  const a=berm(p),b=berm(q)
  const tool=geom(mix(p,q,.5),'shoulder')
  const materials=['12/99836a',M.moss,M.slate,M.basalt,M.shale,M.basalt,M.shale,M.shale]
  for(let i=0;i<materials.length;i++)quad(tool,a[i],b[i],b[i+1],a[i+1],materials[i])
  // 立面中的错缝砂砾和捉水草脊。下层岩肩承接原有石座。
  const k=Math.max(2,Math.floor(len(sub(p,q))*.5))
  for(let j=0;j<k;j++){
    const u=(j+.417)/k
    const here=mix(mix(a[0],b[0],u),mix(a[1],b[1],u),.73)
    const r=.095+.052*Math.sin(here[0]*1.364)
    tool.bead(here,[r,r*.51,r*.75],j%3?M.slate:M.moss,here[2],6,3)
  }
}
const blobs=[Buffer.from('M44T')]
let offset=4
const records=[]
for(const [id,g] of chunks){
  const {span,blob}=g.pack()
  check.ok(span.min[0]>=-2048 && span.max[0]<=2048 && span.min[2]>=-2048 && span.max[2]<=2048)
  check.ok(span.min[1]>=-452 && span.max[1]<132)
  records.push({...span,offset,kind:id.split(':')[0],water:false,tide:true})
  blobs.push(blob)
  offset+=blob.length
}
const walking=Buffer.from(new Float32Array(contact.flat(2)).buffer)
const collision=deflateSync(walking)
blobs.push(collision)
const data=Buffer.concat(blobs),json=JSON.stringify({chunks:records,contact:[offset,walking.length,collision.length]})
if(process.argv.includes('--write')){
  store([[file('44_tide.m44'),data],[file('44_tide.json'),json]])
}else{
  check.ok(readFileSync(file('44_tide.m44')).equals(data))
  check.equal(readFileSync(file('44_tide.json'),'utf8'),json)
}
console.log('补台可踩三角',contact.length,'原有岸线段',banks.size,'补肩边段',missing.length,'地景块',records.length,'字节',data.length)
console.log(process.argv.includes('--write')?'44_TIDE_WRITTEN':'44_TIDE_PASS')
