// 只读场景、母件与无窗口实测，按造型来源归组。先跑 live 与 distance。
import { readFileSync, readdirSync, mkdirSync, writeFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { fileURLToPath } from 'node:url'
import assert from 'node:assert/strict'

const base = fileURLToPath(new URL('../', import.meta.url))
const name = 'project/districts/glass_deep/16_cloudwell/'
const read = p => readFileSync(base + p)
const digest = p => createHash('sha256').update(read(p)).digest('hex')
const meshReport = JSON.parse(read('proof/structure/16_meshes.json'))
const audio = JSON.parse(read('proof/structure/16_audio.json'))
const traces = Object.fromEntries(['live','distance'].map(k => {
  const log = read(`proof/headless/16_${k}.txt`).toString('utf8')
  assert.match(log, /失败 0/)
  assert.doesNotMatch(log,/ERROR:|WARNING:|失败 [1-9]/)
  return [k,JSON.parse(log.match(/^引擎资源记录 (.+)$/m)[1])]
}))
const rules = [
  ['crop','云谷、远档及割茬',/^(sheaf|sheaf_far|stubble)$/],
  ['crop','水生长叶',/^iris$/],
  ['crop','岸边花簇',/^bloom$/],
  ['ground','梯田基床',/^terrace_beds$/],
  ['ground','涉滩水面',/^ford_sheet$/],
  ['ground','三路岩层、步面与分段远景',/^(stone_routes|strata_(east|south|cut)_\d+)$/],
  ['ground','两口同源接应剖面',/^sleeve_D16_(17|21)$/],
  ['ground','两口同源竹帘',/^screen_D16_(17|21)$/],
  ['waterworks','田岸及迎水苔痕',/^(burnt_banks|intake_moss)$/],
  ['waterworks','十二口异形田',/^plot_\d+$/],
  ['waterworks','竹槽、接水钵及补片',/^(bamboo_waterway|mended)$/],
  ['waterworks','来水、断流与各级分水',/^(supply|leak|(fall|spill|inlet)_\d+)$/],
  ['halls','六处屋架、檐下与近档',/^(hall|eaves)_\d+$/],
  ['halls','屋内手作与细部',/^(implements|handwork)$/],
  ['halls','饭托与同席碗筷',/^(rice_tray|second_setting)$/],
  ['halls','浮尺',/^float$/],
  ['halls','轮灌与带水',/^(scoop|wheel_water)$/],
  ['halls','灶火、甑盖与蒸汽',/^(cinders|lid|rice_steam)$/],
  ['cavern','天井岩壁与垂石',/^cloudwell$/],
  ['cavern','天光与近档细光',/^(sun|sun_ribs)$/],
  ['cavern','井底岩床与蓄水',/^sump$/],
  ['cavern','岩隙门',/^entrance$/],
  ['cavern','田下岩根',/^terrace_roots$/]
]
const registry = []
function add(kind,key,rel,family,source) {
  const sources = Object.keys(traces).filter(test=>traces[test][kind].includes(key))
  assert.ok(sources.length>0, `未挂接 ${key}`)
  const path = name+rel
  registry.push({kind, family, path, sha256:digest(path), source, observed_in:sources})
}
for (const m of meshReport.index) {
  const matches=rules.filter(r=>r[2].test(m.name))
  assert.equal(matches.length,1,m.name)
  const [source,family]=matches[0]
  add('models',m.name,`models/16_${m.name}.res`,family,`sources/16_${source}.mjs`)
}
for(const key of Object.keys(audio))
  add('audio',`16_${key}.res`,`audio/16_${key}.res`,key,'sources/16_sound.mjs')
for(const file of readdirSync(base+name).filter(f=>f.endsWith('.gdshader')).sort())
  add('shaders',file,file,file,name+file)
const totals={}
for (const [kind,n] of [['models',126],['audio',13],['shaders',4]]) {
  const set=registry.filter(r=>r.kind===kind)
  const paths=new Set(set.map(r=>r.path))
  const ids=new Set(set.map(r=>r.family))
  const hashes=new Set(set.map(r=>r.sha256))
  assert.equal(paths.size,n)
  assert.equal(hashes.size,n)
  if(kind!=='shaders') assert.equal(readdirSync(base+name+kind).filter(f=>f.endsWith('.res')).length,n)
  totals[kind]={files:n, unique_bytes:hashes.size, families:ids.size, observed_families:ids.size}
}
assert.equal(totals.models.families,rules.length)
for(const r of registry) assert.ok(read(r.source).length>0)
const result={
  owner:'16_cloudwell', scope:'独立试玩，无窗口。模型按母件归组，音频按音源，着色器按源码。可见与听感待验。',
  external:{verified_sources_used:0,obtained:0,instantiated:0,integrated:0},
  local:totals, formal_integrated:0, third_party_redistributed:0,
  evidence:['proof/headless/16_live.txt','proof/headless/16_distance.txt'],
  resources:registry.sort((a,b)=>a.path<b.path?-1:1)
}
const text=JSON.stringify(result,null,2)+'\n'
if (process.argv.includes('--check')) {
  assert.equal(read('licenses/16_inventory.json').toString('utf8'),text)
} else {
  mkdirSync(base+'licenses',{recursive:true})
  writeFileSync(base+'licenses/16_inventory.json',text)
}
console.log('归组与挂接核实',totals,'外部取得 0，已总装 0')
