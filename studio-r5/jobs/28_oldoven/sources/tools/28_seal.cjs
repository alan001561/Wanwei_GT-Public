// 第 28 组本地封存。先在本组 .lab 检查，再写一个未使用过的版本目录，无远端操作。
const fs=require('node:fs')
const path=require('node:path')
const a=require('node:assert/strict')
const z=require('node:zlib')
const {spawnSync}=require('node:child_process')
const {restore,digest,json,checkReady,inventory,contract,owner,version,legal}=require('./28_restore.cjs')
const {audit}=require('./28_assets.cjs')
const {clean}=require('./28_blend.cjs')
const {tests,runOne}=require('./28_light.cjs')
const {auditPositions}=require('./28_review.cjs')
const home=path.resolve(__dirname,'../..')
const lab=path.join(home,'.lab')
const finalDir=path.join(home,'handoff',version)
const tree=['project','sources','licenses','proof']
const get=(root,rel)=>fs.readFileSync(path.join(root,rel))
const order=(x,y)=>x.path<y.path?-1:x.path>y.path?1:0
function put(root,rel,data){
  if(rel!=='ready.json')legal(rel)
  const file=path.resolve(root,rel)
  a(file.startsWith(root+path.sep))
  fs.mkdirSync(path.dirname(file),{recursive:true})
  fs.writeFileSync(file,data,{flag:'wx'})
  a(get(root,rel).equals(data))
}
function fileNames(root,base=false){
  const items=[]
  function visit(rel){
    const sub=path.join(root,rel)
    a(!fs.lstatSync(sub).isSymbolicLink())
    for(const dirent of fs.readdirSync(sub,{withFileTypes:true})){
      const name=dirent.name
      if(base && (name.startsWith('.') || name==='__pycache__' || /(\.uid|\.import|\.blend\d+|\.bak|\.tmp|\.part|~)$/i.test(name)))continue
      const item=legal(rel+'/'+name)
      a(!dirent.isSymbolicLink())
      if(base && (item==='proof/28_strata.log' || item==='proof/volumes' || item==='proof/28_recovery.log'))continue
      if(dirent.isDirectory())visit(item)
      else {
        a(dirent.isFile())
        a(/\.(?:gd|gdshader|tscn|m28|a28|godot|py|ps1|cjs|md|log|json|blend|\d{3})$/i.test(item),'未审核扩展名 '+item)
        items.push(item)
      }
    }
  }
  for(const rel of tree)visit(rel)
  return items.sort()
}
function meta(rel,bytes){return {path:rel,bytes:bytes.length,sha256:digest(bytes)}}
function dataFor(root,rel){
  let b=get(root,rel)
  if(rel==='sources/studio/28_oven.blend')b=clean(b)
  if(!/\.(?:m28|a28|blend)$/.test(rel)){
    const s=new TextDecoder('utf-8',{fatal:true}).decode(b)
    a(!/[a-z]:[\\/](Users|Documents|Windows|Program Files|Temp)[\\/]/i.test(s),rel+' 本机目录泄露')
    a(!s.includes(home) && !s.includes(home.replaceAll('\\','/')),rel+' 工作路径泄露')
    if(process.env.USERNAME && /[^\x00-\x7f]/.test(process.env.USERNAME))a(!s.includes(process.env.USERNAME),rel+' 本机身份泄露')
    if(rel.startsWith('project/')){
      a(!/\b[A-Z]:\\|user:\/\/|^class_name\s|\[autoload\]/im.test(s),rel+' 存在跨项目引用')
      for(const ref of s.matchAll(/res:\/\/([^"'\s]*)/g)){
        const target=ref[1]
        a(/^(districts\/glass_deep\/28_oldoven\/|demo\/|tests\/|\.28_(guest|tests|review))/.test(target),rel+' 非本区工程路径')
      }
    }
  }
  return b
}
function archive(root,entries){
  const local=[],directory=[]
  let offset=0,cdSize=0
  for(const row of entries){
    const source=get(root,row.path),name=Buffer.from(row.path,'utf8')
    a.equal(digest(source),row.sha256)
    const b=z.deflateRawSync(source,{level:7})
    const crc=z.crc32(source)
    const h=Buffer.alloc(30)
    h.writeUInt32LE(0x04034b50)
    h.writeUInt16LE(20,4)
    h.writeUInt16LE(0x800,6)
    h.writeUInt16LE(8,8)
    h.writeUInt16LE(((2026-1980)<<9)|(12<<5)|27,12)
    h.writeUInt32LE(crc,14)
    h.writeUInt32LE(b.length,18)
    h.writeUInt32LE(source.length,22)
    h.writeUInt16LE(name.length,26)
    const d=Buffer.alloc(46)
    d.writeUInt32LE(0x02014b50)
    d.writeUInt16LE(20,4)
    h.copy(d,6,4,30)
    d.writeUInt32LE(offset,42)
    local.push(h,name,b)
    directory.push(d,name)
    offset+=h.length+name.length+b.length
    cdSize+=d.length+name.length
  }
  const end=Buffer.alloc(22)
  end.writeUInt32LE(0x06054b50)
  end.writeUInt16LE(entries.length,8)
  end.writeUInt16LE(entries.length,10)
  end.writeUInt32LE(cdSize,12)
  end.writeUInt32LE(offset,16)
  return Buffer.concat([...local,...directory,end])
}
function volumes(root,contents){
  const whole=archive(root,contents)
  const span=4*1024*1024
  const parts=[]
  for(let i=0;i<whole.length;i+=span){
    const name=owner+'-'+version+'.zip.'+String(parts.length+1).padStart(3,'0')
    const piece=whole.subarray(i,i+span)
    put(root,'proof/volumes/'+name,piece)
    parts.push({name,bytes:piece.length,sha256:digest(piece)})
  }
  const info={contract,owner,version,format:'ZIP32 UTF-8，按字节顺序分卷，卷长上限 4 MiB',archive_bytes:whole.length,
    archive_sha256:digest(whole),parts,contents,excludes:['ready.json','proof/volumes/','proof/28_recovery.log']}
  put(root,'proof/volumes/28_volumes.json',json(info))
  return info
}
function readDotNet(dir) {
  const args=['-NoLogo','-NoProfile','-NonInteractive','-File',path.join(home,'sources/tools/28_zipread.ps1'),'-Root28',dir]
  const r=spawnSync('pwsh.exe',args,{cwd:home,windowsHide:true,timeout:45000,encoding:'utf8',
    env:{...process.env,POWERSHELL_TELEMETRY_OPTOUT:'1',PSModuleAnalysisCachePath:path.join(lab,'temp/PSCache')}})
  a(!r.error && r.status===0 && !r.stderr.trim() && r.stdout.includes('独立复读通过'),'独立 ZIP 解析未通过')
  return r.stdout.trim().replaceAll('\r\n','\n')
}
function sealed(dir) {
  const ready=checkReady(dir)
  a.equal(auditPositions(dir).length,38)
  a.deepEqual(fileNames(dir),ready.files.map(f=>f.path))
  a.deepEqual(fs.readdirSync(dir).sort(),[...tree,'ready.json'].sort())
  const result=restore(dir)
  a.equal(result.archive,ready.recovery.sha256)
  const embedded=JSON.parse(get(dir,'proof/volumes/28_volumes.json'))
  const base=ready.files.filter(f=>!f.path.startsWith('proof/volumes/') && f.path!=='proof/28_recovery.log')
  a.deepEqual(base,embedded.contents)
  a.deepEqual(audit(dir),JSON.parse(get(dir,'licenses/28_assets.json')))
  return {entries:ready.files.length,bytes:inventory(ready.files),zip:result.archive,manifest:digest(get(dir,'ready.json'))}
}
function prepare(exe){
  a.equal(path.basename(home),owner)
  a(exe && fs.existsSync(exe),'需要本机 Godot 路径')
  a(!fs.existsSync(finalDir),'版本已存在，不重写')
  fs.mkdirSync(lab,{recursive:true})
  a(!fs.lstatSync(lab).isSymbolicLink())
  const assets=audit(home)
  a.deepEqual(assets,JSON.parse(get(home,'licenses/28_assets.json')))
  const stage=fs.mkdtempSync(path.join(lab,'28_stage_'))
  const inventoryRows=fileNames(home,true).map(rel=>{
    const bytes=dataFor(home,rel)
    put(stage,rel,bytes)
    return meta(rel,bytes)
  })
  inventory(inventoryRows)
  a(get(home,'proof/28_blend_privacy.log').toString('utf8').includes(digest(get(stage,'sources/studio/28_oven.blend'))))
  const grouped=volumes(stage,inventoryRows)
  const unpacked=restore(stage,home)
  const parsed=readDotNet(stage)
  const recovered=runOne(unpacked.output,exe,tests.find(t=>t[0]==='verify'))
  const after=runOne(unpacked.output,exe,tests.find(t=>t[0]==='28_reentry'))
  const changed=runOne(unpacked.output,exe,tests.find(t=>t[0]==='28_risks'))
  a.equal(auditPositions(unpacked.output).length,38)
  const receipt=[
    `28 固定版本 ${version}，Node ${process.version}，分卷 ${unpacked.parts}，归档 ${unpacked.bytes} 字节。`,
    `28 ZIP 原始内容 ${unpacked.files} 个文件，解压 ${unpacked.unpacked} 字节。卷摘要、CRC32、原始件与解压回读 SHA256 一致。`,
    parsed,'28 从本组新解卷副本重跑必交总验',recovered.text,'28 从同一独立副本重跑全工序重建',after.text,
    '28 从同一独立副本重跑换阶、三间连楼与坏档专项',changed.text,'28 解卷后 38 个机位记录与无窗口日志相符。'
  ].join('\n')
  put(stage,'proof/28_recovery.log',Buffer.from(receipt))
  const files=fileNames(stage).map(rel=>meta(rel,get(stage,rel))).sort(order)
  const run=JSON.parse(get(stage,'proof/run/28_run.json'))
  const inventoryTest={id:'28_assets',description:'原创原件、网格实例并集与实际音频流核验',success:true,log:'proof/28_assets.log'}
  const replayTest={id:'28_recovery',description:'分卷两套解码器、回读后总验、全工序五次销毁重建、换阶连楼与机位记录',success:true,log:'proof/28_recovery.log'}
  const ready={contract,owner,version,entry:'res://districts/glass_deep/28_oldoven/module.tscn',depends_on:[],
    district:'麦轮窑乡 · 千灶地海',engine:run.engine,renderer:'gl_compatibility',
    status:'独立制作与无窗口验收完成，待总控错峰真绘、角色对照及正式集成',
    files,tests:[...run.tests,inventoryTest,replayTest],
    pending:['总控错峰编辑器导入及 Compatibility 实机试玩','38 个机位真实昼夜、轻量、逆光、食物细节、转角与中文界面截图',
      '16 个机位的获准演员身体、脚底、门梯及屋顶接触对照','GPU 长测、实际设备帧时间、显存、移动机型和扬声器试听',
      '清除浏览目录后的 BLEND 在 Blender 中再次打开','总控整合、邻区实接、收件与发行'],
    assets:{external:0,authored_files:87,unique_geometry:68,unique_pcm:18,conservative_total:86,formal_confirmed:0},
    recovery:{parts:grouped.parts.length,bytes:grouped.archive_bytes,sha256:grouped.archive_sha256,index:'proof/volumes/28_volumes.json'}}
  put(stage,'ready.json',json(ready))
  console.log('28 预组装',path.basename(stage),sealed(stage))
}
function seal(name){
  a.equal(path.basename(home),owner)
  a(/^28_stage_[0-9A-Za-z]{6}$/.test(name))
  const stage=path.join(lab,name)
  a(!fs.lstatSync(stage).isSymbolicLink())
  const summary=sealed(stage)
  const base=fileNames(home,true)
  a.deepEqual(base,JSON.parse(get(stage,'proof/volumes/28_volumes.json')).contents.map(f=>f.path))
  for(const rel of base)a.equal(digest(dataFor(home,rel)),digest(get(stage,rel)),rel+' 已更新，须重新组装')
  a(!fs.existsSync(finalDir),'已有相同版本，保留原件')
  const parent=path.dirname(finalDir)
  fs.mkdirSync(parent,{recursive:true})
  a(!fs.lstatSync(parent).isSymbolicLink())
  fs.mkdirSync(finalDir)
  for(const rel of fileNames(stage))put(finalDir,rel,get(stage,rel))
  put(finalDir,'ready.json',get(stage,'ready.json'))
  a.deepEqual(sealed(finalDir),summary)
  console.log('28 本地封存并回读',summary)
}
const op=process.argv[2]
if(op==='--prepare')prepare(process.argv[3])
else if(op==='--seal')seal(process.argv[3])
else if(op==='--audit')console.log('28 只读复核',sealed(fs.existsSync(path.join(home,'ready.json'))?home:finalDir))
else console.log('28 仅限本组。--prepare 本机Godot路径，--seal 本组暂存名，--audit 只读复核。')
