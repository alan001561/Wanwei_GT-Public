// 用 Node.js 24 内置模块检查和复原标准 ZIP 字节分卷，不调用外部解压程序。
const fs=require('node:fs')
const path=require('node:path')
const z=require('node:zlib')
const a=require('node:assert/strict')
const crypto=require('node:crypto')
const home=path.resolve(__dirname,'../..')
const version='5.1.0'
const owner='28_oldoven'
const contract='GT-D1.0'
const digest=b=>crypto.createHash('sha256').update(b).digest('hex')
const json=o=>Buffer.from(JSON.stringify(o,null,2)+'\n','utf8')
const read=(root,rel)=>fs.readFileSync(path.join(root,rel))
function legal(rel){
  a(typeof rel==='string' && /^(project|proof|sources|licenses)\//.test(rel))
  a(!/[\\:\x00-\x1f<>"|?*]/.test(rel))
  for(const s of rel.split('/'))a(s && !s.startsWith('.') && !s.endsWith(' ') && !s.endsWith('.'))
  return rel
}
function inventory(items){
  const paths=new Set()
  let sum=0
  a(items.length>0 && items.length<2000)
  for(const item of items){
    const key=legal(item.path).toLowerCase()
    a(!paths.has(key),'卷内重名')
    paths.add(key)
    a(/^[0-9a-f]{64}$/.test(item.sha256))
    a(Number.isSafeInteger(item.bytes) && item.bytes>=1 && item.bytes<40*1024*1024)
    sum+=item.bytes
  }
  a(sum<96*1024*1024)
  return sum
}
function checkReady(root=home){
  const ready=JSON.parse(read(root,'ready.json'))
  a.equal(ready.owner,owner)
  a.equal(ready.contract,contract)
  a.equal(ready.version,version)
  a.equal(ready.entry,'res://districts/glass_deep/28_oldoven/module.tscn')
  a.deepEqual(ready.depends_on,[])
  a(ready.tests.length>=15 && ready.pending.length>0)
  inventory(ready.files)
  for(const row of ready.files){
    const file=path.join(root,row.path)
    a(!fs.lstatSync(file).isSymbolicLink())
    const b=fs.readFileSync(file)
    a.equal(b.length,row.bytes,row.path)
    a.equal(digest(b),row.sha256,row.path)
  }
  return ready
}
function restore(root=home,extractAt=null){
  const vroot=path.join(root,'proof/volumes')
  const man=JSON.parse(read(vroot,'28_volumes.json'))
  a.equal(man.version,version)
  a.equal(man.owner,owner)
  a.equal(man.contract,contract)
  a(man.parts.length>0 && man.parts.length<64)
  const unpacked=inventory(man.contents)
  let total=0
  const parts=man.parts.map((row,n)=>{
    a.equal(row.name,owner+'-'+version+'.zip.'+String(n+1).padStart(3,'0'))
    a(row.bytes>0 && row.bytes<=4194304 && total+row.bytes<96*1024*1024)
    a.equal(fs.statSync(path.join(vroot,row.name)).size,row.bytes)
    const data=read(vroot,row.name)
    a.equal(digest(data),row.sha256,row.name)
    total+=row.bytes
    return data
  })
  const whole=Buffer.concat(parts)
  a.equal(total,man.archive_bytes)
  a.equal(digest(whole),man.archive_sha256)
  // 只接受本组生成的无额外字段、无跨盘目录的 UTF-8 ZIP32 布局。
  const u16=i=>whole.readUInt16LE(i),u32=i=>whole.readUInt32LE(i)
  const end=whole.length-22
  a.equal(u32(end),0x06054b50)
  a.equal(u16(end+10),man.contents.length)
  const central=u32(end+16)
  a.equal(u32(end+12)+central,end)
  let output=null
  if(extractAt){
    const sub=path.join(extractAt,'.lab')
    fs.mkdirSync(sub,{recursive:true})
    a(!fs.lstatSync(sub).isSymbolicLink())
    output=fs.mkdtempSync(path.join(sub,'28_replay_'))
  }
  let p=0,cp=central
  for(const row of man.contents){
    a.equal(u32(cp),0x02014b50)
    a.equal(u32(cp+42),p)
    a.equal(u32(p),0x04034b50)
    a.equal(u16(p+6),0x800)
    a.equal(u16(p+8),8)
    a.equal(u32(p+22),row.bytes)
    const len=u16(p+26),name=whole.toString('utf8',p+30,p+30+len)
    a.equal(name,row.path)
    a.equal(u16(p+28),0)
    a.equal(whole.toString('utf8',cp+46,cp+46+len),name)
    a.equal(u16(cp+28),len)
    a.equal(u16(cp+30)+u16(cp+32),0)
    const count=u32(p+18)
    a.equal(count,u32(cp+20))
    a.equal(row.bytes,u32(cp+24))
    const next=p+30+len+count
    a(next<=central)
    const b=z.inflateRawSync(whole.subarray(p+30+len,next),{maxOutputLength:row.bytes})
    a.equal(z.crc32(b),u32(p+14))
    a.equal(u32(cp+16),u32(p+14))
    a.equal(b.length,row.bytes)
    a.equal(digest(b),row.sha256,name)
    if(output){
      const file=path.resolve(output,name)
      a(file.startsWith(output+path.sep))
      fs.mkdirSync(path.dirname(file),{recursive:true})
      fs.writeFileSync(file,b,{flag:'wx'})
      a.equal(digest(fs.readFileSync(file)),row.sha256,name)
    }
    p=next
    cp+=46+len
  }
  a.equal(p,central)
  a.equal(cp,end)
  return {output,unpacked,archive:man.archive_sha256,bytes:total,parts:parts.length,files:man.contents.length}
}
module.exports={restore,digest,json,checkReady,inventory,contract,owner,version,legal}
if(require.main===module){
  if(fs.existsSync(path.join(home,'ready.json'))){
    const ready=checkReady(home)
    console.log('28 清单复核通过',ready.files.length,'个文件')
  }
  const result=restore(home,process.argv.includes('--extract')?home:null)
  console.log('28 分卷重组与校验通过',result.parts,'卷',result.files,'文件',result.bytes,'字节，ZIP SHA256',result.archive)
  if(result.output)console.log('28 已写入新的隔离副本',path.relative(home,result.output))
}
