// 在本组已生成的地海壳体中修正外壁上沿。无需重新导入，接缝轮廓和通行三角保持原样。
import {readFileSync} from 'node:fs'
import {store} from './44_freeze.mjs'
import {createHash} from 'node:crypto'
import {inflateSync, deflateSync} from 'node:zlib'
import {strict as check} from 'node:assert'

const dir = new URL('../../project/districts/glass_deep/44_mirrorcourt/library/', import.meta.url)
const ground = new URL('44_ground.m44',dir), survey = new URL('44_plan.json',dir)
const original = readFileSync(ground), meta = readFileSync(survey)
const plan = JSON.parse(meta)
const sha = input => createHash('sha256').update(input).digest('hex')
const write = process.argv.includes('--write')
const shell = plan.chunks.find(c=>c.kind==='shell')
const start = plan.collision[0]
const wall = plan.collision[1]
check.equal(original.toString('ascii',0,4),'M44T')
check.equal(wall[0]+wall[2],original.length)
const baseFaces = original.subarray(start[0],start[0]+start[2])
const unpack = (offset,bytes)=>inflateSync(original.subarray(offset,offset+bytes))
const vis = unpack(shell.offset,shell.compressed)
const col = unpack(wall[0],wall[2])
function cap(buf,count) {
  let repair = 0, beyond = 0, lowest=Infinity, highest=-Infinity
  for(let k=0;k<count;k++) {
    const i=k*12, x=buf.readFloatLE(i), y=buf.readFloatLE(i+4), z=buf.readFloatLE(i+8)
    check.ok(Math.abs(x)<=2048 && Math.abs(z)<=2048 && y>=-452)
    if(y>=132) beyond++
    if((x===-2048 && y===138 && Math.abs(z+608)<=6) ||
       (x===2048 && y===114 && Math.abs(z-480)<=6) ||
       (z===-2048 && y===126 && Math.abs(x-224)<=6)) {
      buf.writeFloatLE(119,i+4)
      repair++
    }
    const h=buf.readFloatLE(i+4)
    highest=Math.max(h,highest)
    lowest=Math.min(h,lowest)
    check.ok(h<132)
  }
  return {repair,beyond,lowest,highest}
}
const a=cap(vis,shell.vertices), b=cap(col,col.length/12)
console.log('封岩可见面',a,'物理侧墙',b,'行走三角原始压缩段',sha(baseFaces))
if(a.repair || b.repair) {
  check.ok(write,'原版上沿未校正。请在工作副本执行 --write')
  check.equal(sha(original),'57d0b02de6a80bef39a439afed51ed2804e661883f9473b29217fbc62127e0ba')
  check.equal(sha(meta),'3ddbfd3170f7a4900a11caa09550066857841c2934121a5f0749350e37036ac5')
  check.equal(a.repair,24)
  check.equal(b.repair,36)
  const surface=deflateSync(vis,{level:5}), walls=deflateSync(col,{level:6})
  const delta=surface.length-shell.compressed
  const revised = Buffer.concat([original.subarray(0,shell.offset),surface,
    original.subarray(shell.offset+shell.compressed,wall[0]),walls])
  for (const chunk of plan.chunks) if(chunk.offset>shell.offset) chunk.offset+=delta
  shell.compressed=surface.length
  shell.max[1]=a.highest
  start[0]+=delta
  wall[0]+=delta
  wall[2]=walls.length
  check.ok(revised.subarray(start[0],start[0]+start[2]).equals(baseFaces))
  check.ok(inflateSync(revised.subarray(wall[0])).equals(col))
  check.ok(inflateSync(revised.subarray(shell.offset,shell.offset+shell.compressed)).equals(vis))
  store([[ground,revised],[survey,JSON.stringify(plan)]])
  console.log('仅重编码封岩和静态侧墙，更新对应目录偏移。冻结的接应段和轮廓未改。')
} else {
  check.equal(a.highest,shell.max[1])
  console.log('44_SEAL_PASS')
}
