// 将此前测绘件中量化后两点重合的碰撞三角去掉。只允许修复已知输入，正常调用只读。
import {strict as check} from 'node:assert'
import {createHash} from 'node:crypto'
import {deflateSync,inflateSync} from 'node:zlib'
import {blob,read,load,collision} from '../tools/44_geometry.mjs'
import {sub,cross,dot} from './44_carve.mjs'
import {store} from './44_freeze.mjs'
const dir=new URL('../../project/districts/glass_deep/44_mirrorcourt/library/',import.meta.url)
const ground=blob('ground'),plan=read('plan'),[floor,wall]=plan.collision
const digest=b=>createHash('sha256').update(b).digest('hex')
const points=collision(ground,floor)
const raw=Buffer.from(points.buffer,points.byteOffset,points.byteLength)
const keep=[],gone=[]
for(let n=0;n<points.length;n+=9) {
  const [a,b,c]=[0,3,6].map(k=>points.subarray(n+k,n+k+3))
  const normal=cross(sub(b,a),sub(c,a))
  if(dot(normal,normal)>1e-19)keep.push(raw.subarray(n*4,n*4+36))
  else gone.push(n/9)
}
console.log('底本碰撞三角',points.length/9,'量化退化',gone,'有效三角',keep.length)
if(gone.length) {
  check.ok(process.argv.includes('--write'),'存在单精度下退化的碰撞面')
  check.equal(digest(ground),'1b1c3f26812a80dc6c4d0acc658d0540d2869b75dd246cd57666031c43103d02')
  check.equal(digest(load('plan.json')),'d54c14ba0cd5a4db763b7c15a79deb771066a526931ad7593b4a096761d27843')
  check.deepEqual(gone,[1051])
  check.ok(floor[0]+floor[2]===wall[0] && wall[0]+wall[2]===ground.length)
  const originalVisible=ground.subarray(0,floor[0]),originalWalls=ground.subarray(wall[0])
  const clean=Buffer.concat(keep),packed=deflateSync(clean,{level:6})
  const next=Buffer.concat([originalVisible,packed,originalWalls])
  floor[1]=clean.length
  floor[2]=packed.length
  wall[0]=floor[0]+packed.length
  check.ok(next.subarray(0,floor[0]).equals(originalVisible))
  check.ok(inflateSync(next.subarray(floor[0],wall[0])).equals(clean))
  check.ok(next.subarray(wall[0]).equals(originalWalls))
  store([[new URL('44_ground.m44',dir),next],[new URL('44_plan.json',dir),JSON.stringify(plan)]])
  console.log('原可见面与墙体碰撞段逐字节不变，剔除第 1051 号零面积面，保留全部有效面')
} else {
  check.equal(keep.length,8129)
  console.log('44_FLOOR_PASS')
}
