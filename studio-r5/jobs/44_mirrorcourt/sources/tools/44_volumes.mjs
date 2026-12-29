// 每卷的介质就是清单中不相交的一组原始文件。无需并存归档副本。
// 默认只读。先验证原文件，再依偏移回组卷流，从卷流切回单件并逐一核对。
import { strict as check } from 'node:assert'
import { createHash } from 'node:crypto'
import { basename, dirname, join, relative, resolve, sep } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { closeSync, existsSync, fstatSync, lstatSync, mkdirSync, mkdtempSync, openSync,
  readFileSync, readSync, readdirSync, realpathSync, writeFileSync } from 'node:fs'

export const owner='44_mirrorcourt', version='44.1.0'
export const entry='res://districts/glass_deep/44_mirrorcourt/module.tscn'
export const volumeIndex='proof/44_volumes.json', volumeLog='proof/44_volume_read.log'
export const folders=['project','sources','licenses','proof']
const root=fileURLToPath(new URL('../../',import.meta.url))
const cap=8*1024*1024
const sha=()=>createHash('sha256')
export const hash=b=>sha().update(b).digest('hex')
const sortNames=(a,b)=>a.path<b.path?-1:a.path>b.path?1:0
export const encoded=o=>Buffer.from(JSON.stringify(o,null,2)+'\n')
export function nameCheck(name) {
  check.equal(typeof name,'string')
  const parts=name.split('/')
  check.ok(folders.includes(parts[0]) && parts.length>=2,'不在交付目录')
  for (const part of parts) {
    check.match(part,/^[A-Za-z0-9_][A-Za-z0-9_.-]*[A-Za-z0-9_]$/)
    check.doesNotMatch(part,/^(?:aux|com\d|con|lpt\d|prn|nul)(?:\.|$)|\.\.|^__pycache__$/i)
  }
  check.match(name,/\.(?:godot|tscn|gd|gdshader|json|m44|png|blend|py|mjs|ps1|md|log)$/)
  return name
}
export function localDir(dir){
  const stat=lstatSync(dir)
  check.ok(stat.isDirectory()&&!stat.isSymbolicLink(),'发现目录链接')
  check.equal(relative(resolve(dir),realpathSync(dir)),'','目录不在原位')
}
export function list(base) {
  localDir(base)
  const result=[],seen=new Set()
  function scan(prefix) {
    const dir=join(base,prefix)
    localDir(dir)
    for(const part of readdirSync(dir).sort()){
      if(!prefix && part==='ready.json'){
        check.ok(lstatSync(join(dir,part)).isFile())
        continue
      }
      if(!prefix)check.ok(folders.includes(part),'存在清单外顶层项')
      const name=prefix?prefix+'/'+part:part
      const file=join(base,name)
      const stat=lstatSync(file)
      check.ok(!stat.isSymbolicLink() && !seen.has(name.toLowerCase()),'链接或同名文件')
      seen.add(name.toLowerCase())
      if(stat.isDirectory()) {
        check.match(part,/^[a-zA-Z0-9_]+$/)
        check.ok(part!=='__pycache__')
        scan(name)
      } else {
        nameCheck(name)
        check.ok(stat.isFile()&&stat.size>0 && stat.size<=cap,name)
        result.push({path:name,bytes:stat.size,sha256:hash(readFileSync(file))})
      }
    }
  }
  scan('')
  for(const f of folders)check.ok(result.some(i=>i.path.startsWith(f+'/')),f+' 为空')
  return result.sort(sortNames)
}
const payload=files=>files.filter(f=>f.path!==volumeIndex && f.path!==volumeLog)
function layout(files){
  const parts=[]
  const unique=new Set()
  for (const f of payload(files).slice().sort(sortNames)){
    nameCheck(f.path)
    check.ok(!unique.has(f.path.toLowerCase()),'卷内重名')
    unique.add(f.path.toLowerCase())
    check.ok(Number.isSafeInteger(f.bytes)&&f.bytes>0&&f.bytes<=cap)
    check.match(f.sha256,/^[0-9a-f]{64}$/)
    let v=parts.at(-1)
    if(!v||v.bytes+f.bytes>cap){
      v={id:'44_'+String(parts.length+1).padStart(2,'0'),bytes:0,files:[]}
      parts.push(v)
    }
    v.files.push({path:f.path,bytes:f.bytes,sha256:f.sha256,offset:v.bytes})
    v.bytes+=f.bytes
  }
  check.ok(parts.length>0)
  return parts
}
function group(base,v){
  const raw=Buffer.alloc(v.bytes)
  let cursor=0
  for (const f of v.files) {
    check.equal(f.offset,cursor)
    const name=join(base,nameCheck(f.path))
    check.ok(lstatSync(name).isFile())
    const fd=openSync(name,'r')
    try {
      check.equal(fstatSync(fd).size,f.bytes)
      const end=cursor+f.bytes
      while (cursor<end) {
        const n=readSync(fd,raw,cursor,Math.min(65536,end-cursor),null)
        check.ok(n>0,'卷件不足 '+f.path)
        cursor+=n
      }
    }finally{closeSync(fd)}
  }
  check.equal(cursor,raw.length)
  return raw
}
function split(raw,v,emit) {
  check.equal(raw.length,v.bytes)
  check.equal(hash(raw),v.sha256,'卷流校验不符 '+v.id)
  let n=0
  for (const f of v.files){
    check.equal(f.offset,n)
    const member=raw.subarray(n,n+f.bytes)
    check.equal(member.length,f.bytes)
    check.equal(hash(member),f.sha256,'回组校验不符 '+f.path)
    if(emit)emit(f.path,member)
    n+=f.bytes
  }
  check.equal(n,raw.length)
}
export function makeIndex(base,files) {
  const parts=layout(files), seq=sha()
  let bytes=0
  for (const v of parts) {
    const b=group(base,v)
    v.sha256=hash(b)
    seq.update(b)
    bytes+=b.length
  }
  return {owner,version,
    method:'按下列原路径分卷，同一文件只归一卷。依 offset 递增拼接原字节，整卷及拆回单件均核对 SHA-256。',
    control:['ready.json',volumeIndex,volumeLog],
    controlNote:'三份控制文件随卷目录一起保留。卷表和回读日志由 ready.json 校验，清单自身摘要在交件外另记。',
    max_bytes:cap,files:payload(files).length,bytes,sha256:seq.digest('hex'),parts}
}
export function verifyVolumes(base,files,index,emit) {
  // 从真实目录独立重建布局。拒绝卷号错位、偏移重叠、遗漏、重名和未登记条目。
  check.deepEqual(index,makeIndex(base,files),'卷表与原文件不符')
  const lines=[],combined=sha()
  let count=0, bytes=0
  for (const v of index.parts) {
    const b=group(base,v)
    split(b,v,emit)
    combined.update(b)
    count+=v.files.length
    bytes+=b.length
    lines.push(`${v.id}  ${v.files.length} 件  ${v.bytes} 字节  ${v.sha256}`)
    if(!emit && v===index.parts[0]){
      // 只污染内存，先拒收坏卷，再给坏卷重算卷摘要，仍须定位到具体单件。
      b[0]^=1
      check.throws(()=>split(b,v),/卷流校验不符/)
      check.throws(()=>split(b,{...v,sha256:hash(b)}),/回组校验不符/)
      b[0]^=1
      check.throws(()=>split(b.subarray(1),v))
      check.throws(()=>layout([v.files[0],v.files[0]]),/卷内重名/)
      check.throws(()=>nameCheck('project/../outside.gd'))
      check.throws(()=>nameCheck('project/.godot/cache.json'))
      check.throws(()=>nameCheck('proof/aux.log'))
    }
  }
  check.equal(index.sha256,combined.digest('hex'))
  check.equal(count,index.files)
  check.equal(bytes,index.bytes)
  if(!emit)lines.push('内存反例已拦截  单字节改动、重算卷摘要后的坏件、截断、重名、越界、缓存和设备名')
  lines.push(`分卷 ${index.parts.length}  逐件重组 ${count}  字节 ${bytes}  拼接摘要 ${index.sha256}`)
  lines.push('44_VOLUMES_PASS')
  return lines.join('\n')+'\n'
}
export function checkReady(base) {
  const files=list(base)
  const manifest=readFileSync(join(base,'ready.json'))
  const ready=JSON.parse(manifest)
  check.equal(ready.contract,'GT-D1.1-N')
  check.equal(ready.owner,owner)
  check.equal(ready.version,version)
  check.equal(ready.entry,entry)
  check.deepEqual(ready.depends_on,[])
  check.ok(ready.pending.length && ready.tests.length)
  check.deepEqual(ready.files,files,'清单与实际全目录不一致')
  check.equal(ready.payload_bytes,files.reduce((n,f)=>n+f.bytes,0))
  const index=JSON.parse(readFileSync(join(base,volumeIndex)))
  const text=verifyVolumes(base,files,index)
  check.equal(readFileSync(join(base,volumeLog),'utf8'),text)
  return {files,ready,manifest,index,text}
}
function recover(base,data,working) {
  // 仅在本组固定目录下启用。不给调用方传任意目标路径的入口，创建全新目录，只能新建文件。
  const work=resolve(base,'../..')
  check.equal(basename(work),owner)
  check.equal(relative(work,base),['handoff',version].join(sep))
  localDir(work)
  localDir(join(work,'handoff'))
  const scratch=join(work,'_local')
  if(!existsSync(scratch))mkdirSync(scratch)
  localDir(scratch)
  const dest=mkdtempSync(join(scratch,working?'44_edit_':'44_restore_'))
  localDir(dest)
  const save=(name,data)=>{
    if(working && name.startsWith('proof/'))return
    const file=join(dest,nameCheck(name))
    mkdirSync(dirname(file),{recursive:true})
    localDir(dirname(file))
    writeFileSync(file,data,{flag:'wx'})
    check.ok(readFileSync(file).equals(data))
  }
  verifyVolumes(base,data.files,data.index,save)
  if(!working) {
    for(const p of [volumeIndex,volumeLog])save(p,readFileSync(join(base,p)))
    check.deepEqual(list(dest),data.files)
    writeFileSync(join(dest,'ready.json'),data.manifest,{flag:'wx'})
    check.ok(checkReady(dest).manifest.equals(data.manifest))
  }
  console.log(working?'已建独立可编辑副本，未带证明和清单':'所有文件及清单已还原并重验',relative(work,dest))
}
if(process.argv[1]&&pathToFileURL(process.argv[1]).href===import.meta.url){
  const arg=process.argv.slice(2)
  check.ok(arg.length===0 || arg.length===1&&['--restore','--work-copy'].includes(arg[0]))
  const data=checkReady(root)
  process.stdout.write(data.text)
  console.log('清单逐件核验',data.files.length,'总字节',data.ready.payload_bytes,'清单自身摘要',hash(data.manifest))
  if(arg.length)recover(root,data,arg[0]==='--work-copy')
  console.log('44_READY_PASS')
}
