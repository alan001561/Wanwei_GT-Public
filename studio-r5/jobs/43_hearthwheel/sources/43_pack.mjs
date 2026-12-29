// 本地封版工具。只给本组 R5.1 制作一次交付目录，已有 ready.json 时只能查验。
import fs from 'node:fs'
import path from 'node:path'
import {strict as assert} from 'node:assert'
import {fileURLToPath} from 'node:url'
import {prepareBlend} from './43_clean.mjs'
import {VOLUMES,TABLE,REPORT,regular,order,catalogue,digest,createTable,verifyVolumes} from './43_volumes.mjs'
const source=path.resolve(fileURLToPath(new URL('../',import.meta.url)))
const fixed=path.basename(path.dirname(source))==='handoff'
const owner='43_hearthwheel',contract='GT-D1.1-N',version='R5.1'
const root=fixed?path.resolve(source,'../..'):source
const bundle=path.join(root,'handoff',version)
const entry='res://districts/glass_deep/43_hearthwheel/module.tscn'
const guest='res://demo43/43_guest.tscn'
const art='project/districts/glass_deep/43_hearthwheel/art43/'
const master='sources/43_masters.blend'
const hygiene='proof/43_blend_hygiene.json'
const structure='proof/43_blend_audit.log'
const nativeRead='proof/43_receipt/43_native_read.json'
const links=['43_models.bin','43_tones.png','43_grip.png'].map(f=>art+f)
const required=[
  'project/project.godot','project/'+entry.slice(6),'project/'+guest.slice(6),'project/tests/verify.gd',
  'sources/43_final.ps1','sources/43_volumes.mjs',master,...links,art+'43_models.json',
  'licenses/43_整区来源.md','licenses/43_资料与取舍.md','proof/43_blend_readback.json',
  'proof/43_复测说明.md','proof/43_final/43_runs.json','proof/43_final/43_transects.csv',
  'sources/43_blend_audit.mjs',structure,'proof/43_收件补记.md'
]
const ids=['module','guest','verify','ledger','inputs','reopen','manual','contacts','faults','cutoff','controls','guide_walk','journey','sound','capture','mesh','walk','trace']
const pending=[
  '总控错峰执行工作版重型导入，检查贴图导入、导出目标对原始二进制与 JSON 的打包，以及导出后启动。',
  '由总控安排 Compatibility 图形真绘，复核着色器、36 个机位、逆光肤色与暗部、镜头遮挡、地面接触和地图在不同画幅下的实际可读性。',
  'GPU 长测、驱动与显存、遮挡剔除收益和烘焙均未执行。无窗口帧间隔仅是逻辑步间隔。',
  '未取得可在本组使用的本作人物、骨骼与动作。由总控接入许可角色后复核脚底、拿取、握柄、面部与衣摆接触。',
  '未接实体手柄、手机或扬声器。小屏、触摸设备、多指、真实音频输出及手机外放待验。',
  '交件母件已做二进制净化、逐帧回读、网格与挂点对照。指定工具路径访问受限，净化版 Blender 原生再开、Godot 4.7.2 及跨机一致性待验。',
  '公开网页未返回可核读正文。遮挡文档、开源示例、实机界面对照及技术资料原文待核，见 licenses/43_资料与取舍.md。',
  '主机偏移、真实邻区拼接、正式总装、收件与外部分发由总控和用户负责。没有执行上传或发布。'
]
function nativeRecord(base=undefined){
  if(!base||!fs.existsSync(join(base,nativeRead)))return false
  const result=json(base,nativeRead)
  const masterHash=digest(join(base,master)).sha256
  assert.equal(result.master_sha256,masterHash)
  assert.ok(result.blender&&result.background===true&&result.same_as_original_readback===true)
  assert.ok(result.masters===69&&result.sockets===110&&result.H===244729&&result.L===44503)
  assert.equal(result.packed_textures,2)
  assert.equal(result.unit_scale,1)
  return true
}
function outstanding(){
  const opened=nativeRecord(bundle)
  return pending.map(item=>opened&&item.startsWith('交件母件')?'Godot 4.7.2 和跨机一致性待验。':item)
}
function extras(){
  const auditLog=read(bundle,structure).trimEnd()
  assert.ok(auditLog.endsWith('未启动原生应用。失败 0'))
  for(const marker of ['安装心 69','双档网格 138','挂点 110','UV 与磨耗角点 867696','逐面材质 289232','内嵌两图逐字节一致']){
    assert.ok(auditLog.includes(marker),'母件对照缺少记录 '+marker)
  }
  const results=[{id:'volumes',status:'pass',evidence:REPORT},{id:'blend_binary',status:'pass',evidence:hygiene},
    {id:'blend_structure',status:'pass',evidence:structure}]
  if(nativeRecord(bundle))results.push({id:'blender_native',status:'pass',evidence:nativeRead})
  return results
}
const join=(base,p)=>path.join(base,...p.split('/'))
const read=(base,p)=>fs.readFileSync(join(base,p),'utf8')
const json=(base,p)=>JSON.parse(read(base,p))
const stringify=obj=>JSON.stringify(obj,null,2)+'\n'
const pathPattern=/(?:\b[a-z]:[\\/](?![\\/])|[\\/](?:Users|home)[\\/][a-z0-9_\u4e00-\u9fff.-]+[\\/]|\.worktrees[\\/]|\\\\[a-z0-9_-]+\\(?:users|share)\\)/i
function textOK(text,name){
  assert.ok(!pathPattern.test(text)&&!text.includes('\u0000')&&!text.includes('\ufffd'),'本机路径或文本编码异常 '+name)
  assert.ok(!/(?:-----BEGIN [A-Z ]*PRIVATE KEY-----|Bearer\s+[A-Za-z0-9_=-]{18,}|[\w.-]+@[\w-]+\.\w{2,})/.test(text),'不应随附的身份信息 '+name)
}
function exclusive(base,p,content){
  const file=join(base,p)
  assert.ok(path.resolve(file).startsWith(bundle+path.sep))
  textOK(content,p)
  if(fs.existsSync(file)){
    assert.equal(read(base,p),content,'已有不同文件，不覆盖 '+p)
    return
  }
  const fd=fs.openSync(file,'wx')
  try{fs.writeFileSync(fd,content);fs.fsyncSync(fd)}finally{fs.closeSync(fd)}
}
function png(file){
  const b=fs.readFileSync(file)
  assert.equal(b.subarray(0,8).toString('hex'),'89504e470d0a1a0a')
  let p=8
  const tags=[]
  while(p<b.length){
    const n=b.readUInt32BE(p)
    tags.push(b.subarray(p+4,p+8).toString())
    if(tags.length===1)assert.ok(b.readUInt32BE(p+8)===1024&&b.readUInt32BE(p+12)===1024)
    p+=n+12
  }
  assert.equal(p,b.length)
  assert.deepEqual(tags,['IHDR','IDAT','IEND'])
}
function audit(base,files){
  const paths=new Set(files.map(f=>f.path))
  for(const p of required)assert.ok(paths.has(p),'缺少 '+p)
  for(const row of files){
    const p=row.path
    const name=path.basename(p)
    assert.ok(row.bytes>0&&(name.startsWith('43_')||['module.tscn','project.godot','verify.gd'].includes(name)),'空文件或编号有误 '+p)
    if(p===master||p===art+'43_models.bin')continue
    if(p.endsWith('.png')){
      assert.ok(links.includes(p))
      png(join(base,p))
      continue
    }
    assert.ok(/\.(gd|gdshader|godot|tscn|tres|mjs|py|ps1|md|log|json|csv)$/.test(p),'意外文件 '+p)
    const text=read(base,p)
    textOK(text,p)
    if(p.endsWith('.json'))JSON.parse(text)
    if(!p.startsWith('project/'))continue
    assert.ok(!/^\s*(?:class_name\s|\[autoload\])/m.test(text),'禁止共享注册 '+p)
    for(const m of text.matchAll(/["']res:\/\/([^"'\r\n]+)["']/g)){
      const to=m[1]
      if(to.endsWith('/'))continue
      assert.ok(paths.has('project/'+to),'缺少工程依赖 '+to)
      if(p.startsWith('project/districts/'))assert.ok(to.startsWith('districts/glass_deep/43_hearthwheel/'),'模块依赖演示层 '+to)
    }
  }
  const main=read(base,'project/project.godot')
  assert.ok(main.includes('run/main_scene="'+guest+'"')&&main.includes('renderer/rendering_method="gl_compatibility"'))
  const artIndex=json(base,art+'43_models.json')
  const b=json(base,'proof/43_blend_readback.json')
  assert.deepEqual(b.map(x=>x.id).sort(order),Object.keys(artIndex.models).sort(order))
  assert.equal(b.length,69)
  for(const item of b){
    const m=artIndex.models[item.id]
    assert.equal(m.hooks.length,item['挂点'])
    assert.equal(m.title,item['用途'])
    for(const lod of ['H','L']){
      assert.equal(m[lod].t,item[lod]['面'])
      for(let i=0;i<3;i++)assert.ok(Math.abs(m[lod].max[i]-m[lod].min[i]-item[lod]['实尺XYZ米'][i])<.00001)
    }
  }
}
function tests(base,kind,receipt=false){
  const suite=json(base,kind+'/43_runs.json')
  assert.equal(suite.owner,owner)
  assert.equal(suite.mode,receipt?'43_receipt':'43_final')
  assert.ok(/^4\./.test(suite.engine))
  assert.deepEqual(suite.runs.map(x=>x.id),receipt?ids.slice(0,3):ids)
  let total=0
  const out=[]
  for(const r of suite.runs){
    assert.equal(r.exit,0)
    assert.equal(r.log,'43_'+r.id+'.log')
    const p=kind+'/'+r.log
    const log=read(base,p)
    assert.equal(r.sha256,digest(join(base,p)).sha256,p)
    assert.ok(r.marker&&log.trimEnd().endsWith(r.marker.trimEnd()),p)
    assert.ok(!/^\s*(?:(?:USER |SCRIPT |SHADER )?ERROR|WARNING|43 \S*失败|不通过)\b/im.test(log),p)
    const count=Number(log.match(/(?:断言|逻辑合计)\s+(\d+)\s+失败\s+0\b/)?.[1]||0)
    assert.equal(count,r.assertions)
    if(!['module','guest','trace'].includes(r.id))assert.ok(count>0,p)
    if(r.id==='trace'||r.id==='walk'){
      assert.ok(Number(log.match(/去重(?:下界)?\s+([\d.]+) 米/)?.[1])>=6000,p)
    }
    if(r.id==='walk'){
      assert.equal((log.match(/模拟宿主解缆/g)||[]).length,3)
      assert.ok(log.includes('未贴地帧 0')&&log.includes('失败 0'))
    }
    if(r.id==='verify')assert.ok(log.includes('缺字段 hand')&&log.includes('地坪[2]')&&log.includes('可用母件 69'))
    total+=count
    out.push({id:(receipt?'fixed_':'')+r.id,status:'pass',evidence:p,assertions:count})
  }
  assert.equal(suite.assertions,total)
  return out
}
function stage(files){
  for(const d of ['handoff','handoff/'+version]){
    const dir=join(root,d)
    if(!fs.existsSync(dir))fs.mkdirSync(dir)
    regular(dir)
  }
  for(const dir of VOLUMES){
    const p=join(bundle,dir)
    if(!fs.existsSync(p))fs.mkdirSync(p)
    regular(p)
  }
  catalogue(bundle)
  for(const row of files){
    const from=join(root,row.path),to=join(bundle,row.path)
    fs.mkdirSync(path.dirname(to),{recursive:true})
    if(row.path===master)continue
    if(!fs.existsSync(to)){
      if(links.includes(row.path))fs.linkSync(from,to)
      else{
        assert.ok(row.bytes<1024*1024)
        fs.copyFileSync(from,to,fs.constants.COPYFILE_EXCL)
      }
    }
    assert.deepEqual(digest(to),{bytes:row.bytes,sha256:row.sha256},'交付回读 '+row.path)
    if(links.includes(row.path))assert.equal(fs.statSync(to,{bigint:true}).ino,fs.statSync(from,{bigint:true}).ino)
  }
  const made=join(bundle,master)
  const original=prepareBlend(fs.existsSync(made)?null:made,join(root,master))
  const clean=prepareBlend(null,made)
  assert.equal(original.cleanSha256,clean.cleanSha256)
  assert.equal(clean.cleared,0)
  const record={field:original.field,cleared_bytes:original.cleared,edited_frame:original.frame,unchanged_frames:original.unchanged,
    frame_count:original.frames,raw_bytes:original.rawBytes,normalized_sha256:original.cleanSha256,
    remaining_private_bytes:clean.cleared,version_file:digest(made),check:'逐帧二进制回读。原生应用复核以清单中的 blender_native 独立记录为准。'}
  exclusive(bundle,hygiene,stringify(record))
  audit(bundle,catalogue(bundle))
  console.log('43 交件编入完成  本组共用不可改写数据',links.length,'项  交付母件字节',record.version_file.bytes,'  清除目录字节',original.cleared)
}
function seal(files){
  const now=catalogue(bundle)
  const staged=new Map(now.map(row=>[row.path,row]))
  for(const f of files){
    if(f.path!==master)assert.deepEqual(staged.get(f.path),f,'交付后有变动 '+f.path)
  }
  assert.ok(staged.has(hygiene))
  const receipt='proof/43_receipt'
  const readback=tests(root,'work/43_receipt',true)
  const target=join(bundle,receipt)
  if(!fs.existsSync(target))fs.mkdirSync(target)
  regular(target)
  for(const p of [...readback.map(t=>t.evidence),'work/43_receipt/43_runs.json']){
    exclusive(bundle,receipt+'/'+path.basename(p),read(root,p))
  }
  const nativeSource='work/43_receipt/43_native_read.json'
  if(fs.existsSync(join(root,nativeSource))){
    assert.equal(json(root,nativeSource).master_sha256,digest(join(bundle,master)).sha256)
    exclusive(bundle,nativeRead,read(root,nativeSource))
  }
  const before=catalogue(bundle)
  const expected=[...files.map(f=>f.path),hygiene,...['module.log','guest.log','verify.log','runs.json'].map(name=>receipt+'/43_'+name)].sort(order)
  if(nativeRecord(bundle)){expected.push(nativeRead);expected.sort(order)}
  assert.deepEqual(before.map(r=>r.path).filter(p=>p!==TABLE&&p!==REPORT),expected)
  audit(bundle,before)
  const runs=tests(bundle,'proof/43_final')
  const fixedRuns=tests(bundle,receipt,true)
  const table=createTable(bundle,version)
  exclusive(bundle,TABLE,stringify(table))
  const reassembled=verifyVolumes(bundle,version)
  exclusive(bundle,REPORT,reassembled)
  const all=catalogue(bundle)
  audit(bundle,all)
  const header={contract,owner,version,entry,depends_on:[],demo_entry:guest,renderer:'gl_compatibility',
    engine:json(bundle,'proof/43_final/43_runs.json').engine,
    files:all,tests:[...runs,...fixedRuns,...extras()],
    pending:outstanding(),volumes:TABLE,scope:'本组独立无窗口复测，版本内再验双入口，未总装或发布'}
  exclusive(bundle,'ready.json',stringify(header))
  process.stdout.write(reassembled)
}
function check(){
  regular(path.join(root,'handoff'))
  regular(bundle)
  assert.deepEqual(fs.readdirSync(bundle).sort(order),[...VOLUMES,'ready.json'].sort(order))
  assert.ok(fs.lstatSync(join(bundle,'ready.json')).isFile())
  const raw=read(bundle,'ready.json')
  textOK(raw,'ready.json')
  const header=JSON.parse(raw)
  for(const [k,v] of Object.entries({contract,owner,version,entry,depends_on:[],demo_entry:guest,renderer:'gl_compatibility',pending:outstanding(),volumes:TABLE}))assert.deepEqual(header[k],v,k)
  const all=catalogue(bundle)
  assert.deepEqual(header.files,all,'清单字节、摘要或文件集合发生变化')
  audit(bundle,all)
  const runs=tests(bundle,'proof/43_final')
  const receipt=tests(bundle,'proof/43_receipt',true)
  assert.deepEqual(header.tests,[...runs,...receipt,...extras()])
  assert.equal(header.engine,json(bundle,'proof/43_final/43_runs.json').engine)
  assert.equal(header.engine,json(bundle,'proof/43_receipt/43_runs.json').engine)
  const info=json(bundle,hygiene)
  const clean=prepareBlend(null,join(bundle,master))
  assert.equal(clean.cleared,0)
  assert.equal(info.normalized_sha256,clean.cleanSha256)
  assert.deepEqual(info.version_file,digest(join(bundle,master)))
  assert.equal(verifyVolumes(bundle,version),read(bundle,REPORT))
  console.log('43 固定交件回读通过',version,'文件',all.length,'内容字节',all.reduce((n,x)=>n+x.bytes,0),'正式进程',runs.length,'版内重验',receipt.length,'待验',header.pending.length)
  console.log('43 ready.json SHA256',digest(join(bundle,'ready.json')).sha256)
}
const mode=process.argv[2]||'check'
assert.equal(process.argv[3]||version,version)
assert.ok(['preflight','stage','seal','check'].includes(mode))
if(mode==='check'){
  check()
}else{
  assert.ok(!fixed&&path.basename(root)===owner)
  regular(root)
  if(fs.existsSync(path.join(root,'handoff')))regular(path.join(root,'handoff'))
  assert.ok(!fs.existsSync(join(bundle,'ready.json')),'交件已封存，不允许修改')
  const files=catalogue(root)
  audit(root,files)
  tests(root,'proof/43_final')
  if(mode==='preflight'){
    console.log('43 预检通过  文件',files.length,'  原件隐私检查',prepareBlend().cleared,'字节待清理')
  }else if(mode==='stage'){
    stage(files)
  }else{
    seal(files)
    check()
  }
}
