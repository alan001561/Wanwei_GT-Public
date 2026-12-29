// 工作目录专用，计划、建立候选、补入固定版复验记录、最后封存。固定版本内不能运行此程序。
import { strict as check } from 'node:assert'
import { existsSync, linkSync, lstatSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { basename, dirname, join, relative, resolve } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { cleanedMaster } from './44_masters.mjs'
import { suite } from './44_accept.mjs'
import { checkReady, encoded, entry, hash, list, localDir, makeIndex, nameCheck,
  owner, verifyVolumes, version, volumeIndex, volumeLog } from './44_volumes.mjs'

const work=resolve(fileURLToPath(new URL('../../',import.meta.url)))
const parent=join(work,'handoff'), dest=join(parent,version)
const scratch=join(work,'_local'), record=join(scratch,'44_plan_'+version+'.json')
const stamp=join(dest,'ready.json'), history=join(work,'R5_HANDOFF.md')
const modes=['--plan','--stage','--attach','--finish']
const mode=process.argv[2]
check.equal(process.argv.length,3)
check.ok(modes.includes(mode),'请指定交接阶段')
check.equal(basename(work),owner)
check.equal(basename(dirname(work)),'jobs')
check.equal(relative(work,process.cwd()),'')
localDir(work)
localDir(scratch)
if(existsSync(parent))localDir(parent)
if(existsSync(dest))localDir(dest)
check.ok(!existsSync(stamp),'固定版本已封存')

const decoder=new TextDecoder('utf-8',{fatal:true})
const binary=/\.(?:png|m44|blend)$/
const shared=/\.(?:png|m44)$/
const size=b=>({bytes:b.length,sha256:hash(b)})
const disk=(base,p)=>join(base,nameCheck(p))
const get=(base,p)=>{
  const file=disk(base,p)
  check.ok(lstatSync(file).isFile(),p+' 文件类型错误')
  return readFileSync(file)
}
function inspect(p,b) {
  if(binary.test(p))return
  const s=decoder.decode(b)
  check.ok(!s.includes('\0'),p+' 文本包含空字节')
  // 允许引擎内部资源协议和公开技术资料网址，拒绝个人主目录、盘符、邮件和认证信息。
  const bad=/(?:^|[^A-Za-z0-9_])[a-z]:[\\/]|file:\/\/\/|(?:[\\/](?:home|users|mnt|tmp)[\\/][^\\/\s]+[\\/])|[a-z0-9+._-]+@[a-z0-9._-]+\.[a-z]{2,}|-{5}BEGIN [^\n]*PRIVATE KEY-{5}|\b(?:ghp[_]|github_pat[_]|sk-[a-z0-9]{20,})/im
  check.ok(!bad.test(s),p+' 含不可交接的私有信息')
  check.ok(!s.includes(work) && !s.includes(work.replaceAll('\\','/')),p+' 含本机路径')
  if(p.endsWith('.json'))JSON.parse(s)
}
for(const sample of ['-'.repeat(5)+'BEGIN PRIVATE KEY'+'-'.repeat(5),
  'Z'+':/example/a', 'file:'+'///example', 'x'+'@example.invalid','ghp'+'_example']){
  check.throws(()=>inspect('probe.md',Buffer.from(sample)),/含不可交接的私有信息/)
}
function save(p,b) {
  const file=disk(dest,p)
  inspect(p,b)
  mkdirSync(dirname(file),{recursive:true})
  localDir(dirname(file))
  if(!existsSync(file))writeFileSync(file,b,{flag:'wx'})
  check.ok(get(dest,p).equals(b),p+' 内容不一致，停止写入')
}
function enumerate(prefix) {
  const dir=join(work,prefix)
  localDir(dir)
  const found=[]
  for(const part of readdirSync(dir).sort()){
    const p=prefix+'/'+part
    if(p==='sources/workshop/__pycache__')continue
    const stat=lstatSync(join(work,p))
    check.ok(!stat.isSymbolicLink(),'工作源中出现链接')
    if(stat.isDirectory())found.push(...enumerate(p))
    else {
      nameCheck(p)
      check.ok(stat.isFile())
      if(prefix.startsWith('project'))check.match(p,/\.(?:gd|tscn|gdshader|m44|json|godot)$/)
      else check.match(p,/\.(?:blend|py|mjs|ps1|md|png|json)$/)
      found.push(p)
    }
  }
  return found
}
function copyFrom(p) {
  if(['proof/R5_START.md','proof/R5_RESUME_PROMPT.md'].includes(p))return join(work,basename(p))
  return disk(work,p)
}
function dataFor(p) {
  const src=copyFrom(p)
  check.ok(lstatSync(src).isFile())
  const b=readFileSync(src)
  if(!p.endsWith('.blend'))return b
  const info=cleanedMaster(b)
  check.equal(info.adjusted,1)
  const summary=get(work,'proof/44_r5_masters.log').toString('utf8')
  check.ok(summary.includes(info.fileHash) && summary.includes(info.expanded),'工作母件内容变化')
  return info.compressed
}
const proofNames=['before','blend','forms','fields','seal','edge_correction','contacts_check01',
  'layout_01','fullslot_01','fullread_03','invalid_meta_excerpt','verify_01','verify_02','join',
  'traverse_diag','standalone','entry_verify','entry_traverse','crosscheck','clearance_01','fault_replay']
const selected=()=>[
  ...enumerate('project'),...enumerate('sources'),
  'licenses/44_assets.json','licenses/44_rights.md','licenses/44_references.md',
  'proof/R5_START.md','proof/R5_RESUME_PROMPT.md','proof/44_acceptance.md',
  ...proofNames.map(n=>'proof/44_'+n+'.log'),
  'proof/44_r5_suite.json',...suite('44_r5','All').report.tests.map(t=>'proof/'+t.log)
].sort()
function snapshot() {
  const rows=selected().map(path=>{
    const file=copyFrom(path)
    check.ok(lstatSync(file).isFile())
    const source=readFileSync(file)
    const b=path.endsWith('.blend')?dataFor(path):source
    inspect(path,b)
    const info={path,...size(b)}
    if(path.endsWith('.blend'))info.work_sha256=hash(source)
    return info
  })
  check.equal(rows.filter(t=>shared.test(t.path)).length,53)
  check.equal(rows.filter(t=>t.work_sha256).length,3)
  check.equal(new Set(rows.map(t=>t.path.toLowerCase())).size,rows.length)
  check.ok(readFileSync(join(work,'proof/44_clearance_01.log'),'utf8').includes('44_CLEARANCE_PASS'))
  check.ok(readFileSync(join(work,'proof/44_crosscheck.log'),'utf8').includes('44_ACCEPT_PASS'))
  check.ok(readFileSync(join(work,'proof/44_fault_replay.log'),'utf8').includes('已拦截退出值为 0'))
  return rows
}
function verifyPlan() {
  check.ok(lstatSync(record).isFile())
  const plan=JSON.parse(readFileSync(record))
  const previous=readFileSync(history)
  check.deepEqual(size(previous.subarray(0,plan.history.bytes)),plan.history,'前序交接被改写')
  if(mode!=='--finish')check.equal(previous.length,plan.history.bytes,'交接记录有外部变动')
  check.deepEqual(snapshot(),plan.rows,'来源已更改，请检查写入冲突')
  return plan.rows
}
function assertContents(expected) {
  const files=list(dest)
  const dict=new Map(files.map(f=>[f.path,f]))
  check.equal(dict.size,expected.length,'固定版本文件数有变动')
  for(const r of expected){
    const item=dict.get(r.path)
    check.ok(item && item.sha256===r.sha256 && item.bytes===r.bytes,r.path+' 候选与快照不符')
    inspect(r.path,get(dest,r.path))
  }
  return files
}
function smokeFiles() {
  const logRoot=join(scratch,'复跑')
  localDir(logRoot)
  const reportName='44_fixed_suite.json'
  const meta=JSON.parse(readFileSync(join(logRoot,reportName)))
  check.ok(meta.packaged && meta.part==='Smoke' && meta.label==='44_fixed')
  check.deepEqual(meta.tests.map(t=>t.id),['audit','masters','boot','models','verify'])
  const names=[reportName]
  for(const t of meta.tests){
    check.equal(t.log,'44_fixed_'+t.id+'.log')
    check.ok(t.ok)
    const text=readFileSync(join(logRoot,t.log),'utf8')
    check.ok(text.includes(t.marker))
    check.doesNotMatch(text,/^\s*(?:SCRIPT ERROR|SHADER ERROR|ERROR|WARNING|FATAL)\b/im)
    names.push(t.log)
  }
  return names.map(n=>{
    const path='proof/'+n
    const file=join(logRoot,n)
    check.ok(lstatSync(file).isFile())
    const data=readFileSync(file)
    inspect(path,data)
    return {path,data,...size(data)}
  })
}
const pending=[
  '总控错峰执行干净导入、导出包含原样 JSON 和 M44、烘焙及有窗口 Compatibility 真绘。Godot 4.7.2 未测。',
  '93 个实拍机位及原始 PNG、正逆光晴雨暮夜、脚下与墙脚、帘水闪烁、远中近切换、极端转角和 OpenGL 着色实际效果。',
  '图形帧时间、显存、整机峰值与长时稳定性。现有内存仅为无窗口引擎静态采样。',
  '已授权外部角色、骨骼与动作接入，脚底、手指托碟、面部受光和遮挡实拍。独立版未放演员。',
  '真机小屏、字体回退、实际像素对比、手柄、触控、立体声及手机扬声器听感。',
  '清理文件浏览历史后的三份母件尚待 Blender 后台重开，当前有原版生成回读与本版结构、嵌入图和字节校验。参数源改版后的 Python 全流程再生未跑。',
  '邻区真实接入、主机单次偏移、正式采用数、收件与发布由总控独占。本组未对外中转或发布。',
  '原位分卷已在内存拼接并逐件拆回，未在本机额外落盘完整还原副本。'
]
function marks(s) {
  return s.tests.map(t=>({id:s.label+'_'+t.id,mode:t.mode,ok:t.ok,marker:t.marker,proof:'proof/'+t.log}))
}
async function main() {
  if(mode==='--plan'){
    check.ok(!existsSync(dest),'已有候选，请勿另立')
    const plan={version,history:size(readFileSync(history)),rows:snapshot()}
    const bytes=encoded(plan)
    if(!existsSync(record))writeFileSync(record,bytes,{flag:'wx'})
    check.ok(readFileSync(record).equals(bytes),'本版计划已有变动')
    console.log('候选快照',plan.rows.length,'件，字节',plan.rows.reduce((s,r)=>s+r.bytes,0),'摘要',hash(bytes))
    return
  }
  const expected=verifyPlan()
  if(mode==='--stage'){
    check.ok(!existsSync(dest),'存在同名候选，保留断点，不覆盖')
    if(!existsSync(parent))mkdirSync(parent)
    localDir(parent)
    mkdirSync(dest)
    localDir(dest)
    let links=0, saved=0
    for (const r of expected){
      const p=r.path
      if(shared.test(p)){
        const src=copyFrom(p),target=disk(dest,p)
        check.equal(lstatSync(src).nlink,1,'工作底本已有外部硬链接')
        mkdirSync(dirname(target),{recursive:true})
        localDir(dirname(target))
        linkSync(src,target)
        check.equal(lstatSync(target).nlink,2)
        links++
        saved+=r.bytes
      }else save(p,dataFor(p))
    }
    assertContents(expected)
    console.log('44_STAGE_PASS',expected.length,'大件原位硬链接',links,'节约重复字节',saved,'尚未封存')
    return
  }
  const smoke=smokeFiles()
  if(mode==='--attach'){
    assertContents(expected)
    for(const t of smoke)save(t.path,t.data)
    assertContents(expected.concat(smoke))
    const probe=await import(pathToFileURL(join(dest,'sources/tools/44_accept.mjs')))
    const {report}=probe.suite('44_fixed','Smoke')
    console.log('44_FIXED_PASS',report.tests.length,'固定版本独立复核，尚未封存')
    return
  }
  assertContents(expected.concat(smoke))
  const probe=await import(pathToFileURL(join(dest,'sources/tools/44_accept.mjs')))
  const {report:workReport,logs}=probe.suite('44_r5','All')
  const {report:fixedReport,logs:fixedLogs}=probe.suite('44_fixed','Smoke')
  check.equal(workReport.godot,fixedReport.godot)
  check.equal(workReport.node,fixedReport.node)
  for(const test of ['boot','audit','models'])check.equal(logs[test],fixedLogs[test])
  const hand=readFileSync(history)
  check.ok(hand.toString('utf8').includes('## 44.1.0 · 北庭全区续制交接'))
  save('proof/R5_HANDOFF.md',hand)
  expected.push(...smoke,{path:'proof/R5_HANDOFF.md',...size(hand)})
  const payload=assertContents(expected)
  const index=makeIndex(dest,payload)
  const indexData=encoded(index)
  save(volumeIndex,indexData)
  const volumeProof=Buffer.from(verifyVolumes(dest,payload,JSON.parse(get(dest,volumeIndex))))
  save(volumeLog,volumeProof)
  expected.push({path:volumeIndex,...size(indexData)},{path:volumeLog,...size(volumeProof)})
  const files=assertContents(expected)
  const tests=[...marks(workReport),...marks(fixedReport),
    {id:'44_clearance',mode:'无窗口净空、物理往返及占用反例',ok:true,marker:'44_CLEARANCE_PASS',proof:'proof/44_clearance_01.log'},
    {id:'44_crosscheck',mode:'独立入口依赖、实路去重及快照复算',ok:true,marker:'44_ACCEPT_PASS',proof:'proof/44_crosscheck.log'},
    {id:'44_fault_replay',mode:'历史零退出值故障回放',ok:true,marker:'已拦截退出值为 0',proof:'proof/44_fault_replay.log'},
    {id:'44_volumes',mode:'卷流拼接、回组与破坏反例',ok:true,marker:'44_VOLUMES_PASS',proof:volumeLog}]
  for(const t of tests)check.ok(get(dest,t.proof).toString('utf8').includes(t.marker),t.id)
  const models=JSON.parse(get(dest,'licenses/44_assets.json')).models
  const ready={contract:'GT-D1.1-N',owner,version,entry,depends_on:[],
    standalone:'res://demo/44_guest.tscn',renderer:'gl_compatibility',
    status:'独立交件，源件与无窗口回归通过，真绘、外部角色与总装待验',
    tools:{godot:workReport.godot,node:workReport.node,blender_original:'4.5.16 LTS'},
    scope:{layer:'glass_deep',units:'岛内米',address_count:256,world_offset_applied:false,default_gates_open:false},
    assets:{models:models.length,levels:models.reduce((n,m)=>n+m.levels.length,0),masters:models.filter(m=>m.master).length,
      materials:16,source_png:48,generated_pcm:16,external_acquired:0,external_instanced:0,integrated:null},
    guide:'sources/44_manual.md',handoff:'proof/R5_HANDOFF.md',acceptance:'proof/44_acceptance.md',
    volumes:volumeIndex,payload_bytes:files.reduce((n,r)=>n+r.bytes,0),files,tests,pending}
  const stampData=encoded(ready)
  inspect('ready.json',stampData)
  check.equal(ready.assets.masters,3)
  check.equal(ready.assets.models,61)
  check.equal(ready.assets.levels,183)
  check.deepEqual(list(dest),files)
  verifyPlan()
  writeFileSync(stamp,stampData,{flag:'wx'})
  const verify=checkReady(dest)
  console.log('44_SEALED_PASS',verify.files.length,'清单外自身字节',verify.manifest.length,'清单所列字节',ready.payload_bytes,
    '测试',tests.length,'待验',pending.length,'分卷',index.parts.length,'清单摘要',hash(verify.manifest))
}
await main()
