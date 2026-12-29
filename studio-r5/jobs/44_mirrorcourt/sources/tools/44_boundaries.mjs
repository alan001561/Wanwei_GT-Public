// 可视层、实际行走碰撞与外壁逐三角比对。冻结常量单列，不从被检验的表反推期望。
import {strict as check} from 'node:assert'
import {blob,stage,decode,collision} from './44_geometry.mjs'
import {add,sub,mul,len,cross} from '../workshop/44_carve.mjs'
const {land,tide}=stage()
const data=blob('ground'),extra=blob('tide')
const spawn=[4096,-228,-8192]
const spec={
  D43_44:[[2048,-288,-8800],[-1,0,0],[0,0,1]],
  D44_45:[[6144,-312,-7712],[1,0,0],[0,0,1]],
  D39_44:[[4320,-300,-10240],[0,0,-1],[1,0,0]]
}
const arch=[[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
const offsets=[-6,-3,0,3,6]
const key=t=>t.map(p=>p.join(',')).sort().join('|')
const walk=new Set(),walls=new Set(),visible=new Map(),material=new Map()
function physical(b,record,store) {
  const f=collision(b,record)
  for(let k=0;k<f.length;k+=9){
    const tri=[0,3,6].map(j=>f.subarray(k+j,k+j+3))
    const [a,c,d]=tri
    check.ok(len(cross(sub(c,a),sub(d,a)))>1e-10,'退化面 '+k/9)
    const id=key(tri)
    check.ok(!store.has(id),'碰撞三角重复 '+id)
    store.add(id)
  }
}
physical(data,land.collision[0],walk)
physical(data,land.collision[1],walls)
physical(extra,tide.contact,walk)
for(const c of land.chunks){
  const {xyz,indices,normal,color}=decode(c.tide?extra:data,c)
  for(let i=0;i<indices.length;i+=3){
    const face=indices.subarray(i,i+3)
    const id=key([...face].map(k=>xyz.subarray(k*3,k*3+3)))
    if(!walk.has(id) && !walls.has(id))continue
    check.ok(!visible.has(id),'对应碰撞面有重复可见层 '+id)
    visible.set(id,c.kind)
    if(c.kind==='collar' && walk.has(id)){
      for(const k of face) {
        check.deepEqual([...normal.subarray(k*3,k*3+3)],[0,1,0])
        check.deepEqual([...color.subarray(k*4,k*4+4)].map(x=>Math.round(x*255)),[104,111,104,0])
      }
      material.set(id,'deep_slate_01')
    }
  }
}
for(const id of walk)check.ok(visible.has(id),'行走面无对应可见面 '+id)
for(const id of walls)check.ok(visible.has(id),'碰撞壁无对应可见面 '+id)
console.log('实际行走面逐顶点同源',walk.size,'实际拱壁、边墙和桥底',walls.size,'重复 0，退化 0')
check.deepEqual(land.start,spawn)
check.deepEqual(Object.keys(land.gates).sort(),Object.keys(spec).sort())
check.equal(material.size,24)
const triPair=(a,b,c,d)=>[key([a,b,c]),key([a,c,d])]
let samples=0
for(const [id,[global,out,axis]] of Object.entries(spec)) {
  const g=land.gates[id],center=sub(global,spawn)
  const at=(d,x,y=0)=>add(sub(center,mul(out,d)),add(mul(axis,x),[0,y,0]))
  check.deepEqual(g.center,center)
  check.deepEqual(g.out,out);check.deepEqual(g.axis,axis)
  check.deepEqual(g.stop,at(10,0));check.deepEqual(g.deck,offsets.map(k=>at(0,k)))
  check.deepEqual(g.normals,offsets.map(()=>[0,1,0]))
  check.deepEqual(g.section,arch.map(a=>at(0,...a)))
  check.deepEqual(g.inner,arch.map(a=>at(16,...a)))
  check.equal(g.ground,'deep_slate_01')
  function confirm(faces,isFloor=false) {
    for(const face of faces) {
      check.equal(visible.get(face),'collar',id+' 可见拱口或地面错位 '+face)
      check.ok((isFloor?walk:walls).has(face),id+' 碰撞错位 '+face)
      if(isFloor)check.equal(material.get(face),g.ground)
      samples++
    }
  }
  for(let k=0;k<6;k++)confirm(triPair(g.section[k],g.section[k+1],g.inner[k+1],g.inner[k]))
  for(let k=0;k<4;k++)confirm(triPair(g.deck[k],g.deck[k+1],at(16,offsets[k+1]),at(16,offsets[k])),true)
  check.deepEqual(land.paths[id].slice(-3,-1),[at(32,0),at(16,0)])
  console.log(id,'中心',global,'向外',out,'地坪八面、拱口十二面，16 米平接，10 米终点，材质',g.ground)
}
// 除三个通口以外，四边外缘必须都有覆盖完整区间的可见实体与岩壁碰撞。
let capped=0
for(const [axis,side,lo,hi] of [[0,-2048,-614,-602],[0,2048,474,486],[2,-2048,218,230],[2,2048,2048,2048]]){
  for(const [u,v] of [[-2048,lo],[hi,2048]]){
    if(u>=v)continue
    const at=(n,h)=>axis===0?[side,h,n]:[n,h,side]
    for(const id of triPair(at(u,-158),at(u,119),at(v,119),at(v,-158))){
      check.ok(walls.has(id) && visible.get(id)==='shell')
      capped++
    }
  }
}
console.log('冻结段实物三角',samples,'其他边缘全高封岩三角',capped,'未计入游玩里程')
console.log('44_BOUNDARY_PASS')
