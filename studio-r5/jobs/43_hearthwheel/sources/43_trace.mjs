// 不加载 Godot、路网或路径索引。只从正逆实走落脚的横断面 CSV 重新核算保守下界。
import fs from 'node:fs'
import {strict as assert} from 'node:assert'
import {fileURLToPath} from 'node:url'
import path from 'node:path'
const proof=new URL('../proof/43_final/43_transects.csv',import.meta.url)
const job=fileURLToPath(new URL('../',import.meta.url))
const work=path.join(path.basename(path.resolve(job,'..'))==='handoff'?path.resolve(job,'../..'):job,'work/43_transects.csv')
const records=fs.readFileSync(process.argv.includes('--work')?work:proof,'utf8').trim().split(/\r?\n/)
const ids=['D42_43','D43_44','D38_43']
const groups=new Map(ids.map(id=>[id,[]]))
const len=(a,b)=>Math.hypot(...a.map((v,k)=>v-b[k]))
let unique=0
assert.equal(records.shift(),'口,轴距米,往X,往Y,往Z,返X,返Y,返Z')
for(const record of records){
  const [id,...fields]=record.split(',')
  const [d,...data]=fields.map(Number)
  assert.ok(ids.includes(id)&&fields.length===7&&data.every(Number.isFinite))
  const group=groups.get(id)
  assert.equal(d,(id==='D38_43'?192:96)+8*group.length)
  const one=data.slice(0,3),two=data.slice(3)
  for(const p of [one,two]){
    const [x,y,z]=p, north=-8192-z
    assert.ok(x>=-2048&&x<2048&&z>=-10240&&z< -6144&&y>=-680&&y< -96)
    assert.ok(Math.abs((id==='D38_43'?north:id==='D42_43'?-x:x)-d)<.002)
    assert.ok(id==='D38_43'?north>Math.abs(x)+50:north<Math.abs(x)+50)
  }
  assert.ok(len(one,two)<2.3)
  group.push([one,two,d])
}
for(const [id,points] of groups){
  assert.equal(points.at(-1)[2],2024)
  let d=0
  for(let i=1;i<points.length;i++){
    const s=[0,1].map(k=>len(points[i][k],points[i-1][k]))
    assert.ok(Math.min(...s)>=7.998&&Math.max(...s)<20)
    d+=Math.min(...s)
  }
  console.log('43 横断面复核',id,'截面',points.length,'双向取短弦',d.toFixed(3),'米')
  unique+=d
}
assert.ok(unique>=6000)
console.log('43 独立复算完成  共',records.length,'对截面  去重下界',unique.toFixed(3),'米  失败 0')
