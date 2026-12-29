/* 独立交件封版及回读。写入模式只允许从本组工作根调用。缺省为只读核验。 */
'use strict'
const fs=require('node:fs')
const path=require('node:path')
const crypto=require('node:crypto')
const assert=require('node:assert/strict')
const volumes=require('./42_volumes.cjs')
const base=path.resolve(__dirname,'../..')
const version='GT-D1.1-N-42-r5.1'
const dest=path.join(base,'handoff',version)
const entry='res://districts/glass_deep/42_inkreef/module.tscn'
const header={contract:'GT-D1.1-N',owner:'42_inkreef',version,entry,depends_on:[]}
const sha=raw=>crypto.createHash('sha256').update(raw).digest('hex')
const read=(root,key)=>fs.readFileSync(path.join(root,key))
const obj=(root,key)=>JSON.parse(read(root,key).toString('utf8').replace(/^\uFEFF/,''))
const sections=['project','sources','proof','licenses']
const binary=new Set(['.reef','.blend','.png'])
const allowed=new Set(['.reef','.blend','.png','.gd','.gdshader','.godot','.tscn','.json','.txt','.md','.cjs','.py','.ps1'])
const getRel=(root,full)=>path.relative(root,full).replaceAll(path.sep,'/')
const add=(root,file)=>path.join(root,file)
function local(root,key) {
  const parent=fs.realpathSync(root)
  const actual=fs.realpathSync(add(root,key))
  assert(actual.startsWith(parent+path.sep),key+' 离开本组')
}
function guard() {
  assert.equal(path.basename(base),'42_inkreef')
  assert.equal(fs.realpathSync(process.cwd()),fs.realpathSync(base))
  assert(!fs.existsSync(path.join(base,'ready.json')))
  assert(fs.existsSync(path.join(base,'R5_START.md')))
  assert(!fs.existsSync(path.join(dest,'ready.json')),'已封版，不覆盖')
  if(fs.existsSync(path.join(base,'handoff'))) local(base,'handoff')
  if(fs.existsSync(dest)) local(base,'handoff/'+version)
}
function paths(root,fields=sections,work=false) {
  const files=[]
  function descend(label) {
    const dir=add(root,label)
    assert(!fs.lstatSync(dir).isSymbolicLink())
    local(root,label)
    for(const item of fs.readdirSync(dir,{withFileTypes:true})) {
      const key=label+'/'+item.name
      if(work && (item.name.startsWith('.') || ['__pycache__','42_atelier.blend'].includes(item.name) || item.name.endsWith('.uid'))) continue
      assert(/^[a-zA-Z0-9_-][a-zA-Z0-9_.-]*$/.test(item.name),key+' 文件名不适于移交')
      assert(!item.isSymbolicLink())
      if(item.isDirectory()) descend(key)
      else {
        assert(item.isFile() && allowed.has(path.extname(key)),key+' 类型未列入交件')
        assert(!['42_atelier.blend','42_tide_a.json','42_tide_b.json'].includes(item.name))
        assert(!/42_tide\d*_[ab]\.json/.test(key))
        local(root,key)
        files.push(key)
      }
    }
  }
  for(const field of fields) descend(field)
  assert.equal(new Set(files.map(x=>x.toLowerCase())).size,files.length)
  return files.sort()
}
function inspectFile(root,key) {
  const data=read(root,key)
  assert(data.length>0,key+' 文件为空')
  if(!binary.has(path.extname(key))) {
    const text=new TextDecoder('utf-8',{fatal:true}).decode(data)
    assert(!/(?:\b[A-Za-z]:[\\/][^\\/\r\n]|[\\/]Users[\\/]|[\\/]home[\\/][\w-]|[.]worktrees[\\/]|AppData[\\/]|[.]codex[\\/])/i.test(text),key+' 发现本机路径')
    if(key.startsWith('project/')) {
      assert(!text.includes('user://') && !text.includes('class_name ') && !text.includes('://districts/') === !text.includes('://districts/glass_deep/42_inkreef/'),key+' 非本组运行引用')
      for(const m of text.matchAll(/res:\/\/districts\/([^"'\s]+)/g)) assert(m[1].startsWith('glass_deep/42_inkreef/'))
    }
  }
  return {path:key,bytes:data.length,sha256:sha(data)}
}
function copySelected(fields) {
  guard()
  let shared=0,tiny=0
  for(const key of paths(base,fields,true)) {
    const a=path.join(base,key),b=path.join(dest,key)
    const source=inspectFile(base,key)
    if(fs.existsSync(b)) {
      assert.deepEqual(inspectFile(dest,key),source,'已有文件与原件不同，保留现场 '+key)
      continue
    }
    fs.mkdirSync(path.dirname(b),{recursive:true})
    local(base,getRel(base,path.dirname(b)))
    if(binary.has(path.extname(key))) {
      fs.linkSync(a,b)
      assert.equal(fs.statSync(b,{bigint:true}).ino,fs.statSync(a,{bigint:true}).ino)
      shared+=source.bytes
    } else {
      fs.copyFileSync(a,b,fs.constants.COPYFILE_EXCL)
      tiny+=source.bytes
    }
    assert.deepEqual(inspectFile(dest,key),source)
  }
  console.log('交件收录',fields.join('、'),'同卷原件字节',shared,'小文件字节',tiny)
}
function testEvidence(root) {
  const folder='proof/42_final/'
  const batch=obj(root,folder+'42_suite.json')
  const normal=obj(root,folder+'42_default.json')
  const clean=obj(root,folder+'42_stage.json')
  const records=[normal,...batch.tests,...clean.tests]
  assert.equal(batch.tests.length,11)
  for(const t of records) {
    assert(t.complete && t.code===0 && t.diagnostics===0)
    assert.equal(sha(read(root,folder+t.proof)),t.sha256)
  }
  const result=(id,tag)=>{
    const line=read(root,folder+id+'.txt').toString('utf8').split(/\r?\n/).find(s=>s.startsWith(tag+'　'))
    assert(line)
    return JSON.parse(line.slice(tag.length+1))
  }
  const run=result('42_trace','42 路网汇总')
  const standard=result('42_default','42 路网汇总')
  const life=result('42_depart','42 庭访汇总')
  const sound=result('42_audio','42 音频汇总')
  const surface=result('42_fabric','42 落点与穿面汇总')
  const frames=result('42_view','42 机位汇总')
  const rejoin=result('42_resume','42 重进汇总')
  const trace=obj(root,folder+'42_distance.json')
  assert(Math.abs(standard.unique_m-run.unique_m)<.2)
  assert.equal(trace.trace_sha256,sha(read(root,folder+'42_trace.txt')))
  assert.deepEqual([run.errors,standard.errors,life.errors,sound.issues,surface.errors,frames.errors,rejoin.errors],[[],[],[],[],[],[],[]])
  assert.equal(frames.rendered,false)
  assert.equal(frames.actor,false)
  const count=s=>Number(read(root,folder+s+'.txt').toString('utf8').match(/42 启动回归汇总　通过 (\d+)　失败 0　/)[1])
  assert.equal(count('42_default'),count('42_trace'))
  return {engine:batch.engine,renderer:'gl_compatibility',scope:'无窗口输入、物理、PCM 解码、接触、视线与存退，未渲染',
    commands:[folder+'42_default.json',folder+'42_suite.json',folder+'42_stage.json'],
    assertions_per_full_run:count('42_default'),diagnostics:0,independent_launches:records.length,
    traversal:{actual_m:run.actual_m,unique_m:run.unique_m,edges:run.unique_edges,gates:run.gates,step_count:run.steps,emergency_resets:run.emergency_resets,conservative_whole_m:trace.disjoint_whole_metres},
    places:Object.keys(life.spaces).length,stories:life.stories.length,models_in_guest:life.models_seen.length,
    sound_clips:sound.clips,contact_points:surface.grounded,rays:surface.probes,camera_positions_tested:frames.samples,
    distinct_process_restore:true,restored_tide_max_delta:rejoin.max_tide_gap}
}
function verify(root) {
  const top=fs.readdirSync(root).filter(k=>k!=='.local').sort()
  assert.deepEqual(top,[...sections,'ready.json'].sort())
  const manifest=obj(root,'ready.json')
  for(const key of Object.keys(header)) assert.deepEqual(manifest[key],header[key])
  const records=paths(root).map(key=>inspectFile(root,key))
  assert.deepEqual(records,manifest.files)
  assert.deepEqual(testEvidence(root),manifest.tests)
  assert(records.some(r=>r.path==='project/'+entry.slice(6)))
  assert(records.some(r=>r.path==='project/project.godot'))
  assert.deepEqual(volumes.check(root,records,version),obj(root,'proof/42_volumes/42_readback.json'))
  const portable=require('./42_portable.cjs').validate(read(root,'sources/atelier/42_editable.blend'))
  const expected=obj(root,'proof/42_portable.json')
  for(const k in portable) assert.equal(portable[k],expected[k])
  return {version,files:records.length,bytes:records.reduce((n,r)=>n+r.bytes,0),ready_sha256:sha(read(root,'ready.json')),
    assertions:manifest.tests.assertions_per_full_run,volumes:manifest.volumes.volumes,pending:manifest.pending.length}
}
function seal() {
  guard()
  assert(fs.existsSync(add(dest,'project/project.godot')),'先完成交件裸启动')
  const current=paths(base,['project'],true).map(key=>inspectFile(base,key))
  assert.deepEqual(paths(dest,['project']).map(key=>inspectFile(dest,key)),current,'待封版工程与本轮测试版本不一致')
  const stage=obj(base,'proof/42_final/42_stage.json')
  assert.deepEqual(stage.project_files,current)
  const tests=testEvidence(base)
  require('./42_distance.cjs').inspect()
  require('./42_catalogue.cjs').ledger()
  copySelected(['sources','licenses','proof'])
  const records=paths(dest).map(key=>inspectFile(dest,key))
  const split=volumes.build(dest,records,version)
  const files=paths(dest).map(key=>inspectFile(dest,key))
  const ready={...header,files,tests,volumes:{...split,index:'proof/42_volumes/42_index.json',storage:'原文件区间分卷、逐卷 SHA-256 与内存重组，未物化等体积副本'},
    rights:'licenses/42_assets.json',guide:'sources/42_fieldbook.md',pending:[
      '总控错峰执行 --import、真实 OpenGL Compatibility 画面、低档透明排序、水下过渡、光照、天气、最差转角和长时性能。未开窗口、烘焙或渲染。',
      '获准的外部人体、骨骼、动作与拿取挂点尚未接入。需实机核面部、衣物、持碗与接触。没有替身。',
      '实体手柄、手机多指与外放、目标机中文字形和小屏可读性待测。现有数据为投送输入与离线音频。',
      '无 4.7.2 实测。交付母件已核外链、字节和全部几何块，待 Blender 4.5.16 重新打开外链版。原打包母件有前序回读。',
      '分卷物理文件另行按存储条件生成，本地已按原字节完成全部逻辑卷读回。收件端复原、跨区接入与正式集成归总控，未上传或发布。'
    ]}
  const output=add(dest,'ready.json')
  // 写入前复查所有被索引字节。此后封版树只读。
  assert.deepEqual(volumes.check(dest,files,version),split)
  assert.deepEqual(testEvidence(dest),tests)
  assert.deepEqual(paths(dest).map(key=>inspectFile(dest,key)),files)
  fs.writeFileSync(output,JSON.stringify(ready,null,2)+'\n',{flag:'wx'})
  console.log(JSON.stringify(verify(dest)))
}
if(require.main===module) {
  if(process.argv.includes('--prepare42')) copySelected(['project'])
  else if(process.argv.includes('--seal42')) seal()
  else {
    const location=fs.existsSync(path.join(base,'ready.json'))?base:dest
    console.log('42 封版回读',JSON.stringify(verify(location)))
  }
}
module.exports={version,paths,inspectFile,verify}
