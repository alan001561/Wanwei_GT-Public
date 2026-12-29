// Blender 4.5 的母件仅清除文件选择器的目录历史。输入原件不写入。
const fs=require('node:fs')
const path=require('node:path')
const z=require('node:zlib')
const crypto=require('node:crypto')
const a=require('node:assert/strict')
const home=path.resolve(__dirname,'../..')
const digest=b=>crypto.createHash('sha256').update(b).digest('hex')
function inspect(bytes) {
  const raw=bytes.readUInt32LE(0)===0xfd2fb528 ?
    z.zstdDecompressSync(bytes,{maxOutputLength:64*1024*1024}) : bytes
  a.equal(raw.toString('ascii',0,12),'BLENDER-v405')
  const blocks=[]
  let i=12
  while(i+24<=raw.length) {
    const tag=raw.toString('ascii',i,i+4).replace(/\x00+$/,'')
    const len=raw.readUInt32LE(i+4)
    a(i+24+len<=raw.length && blocks.length<50000)
    blocks.push({tag,len,schema:raw.readUInt32LE(i+16),start:i,body:raw.subarray(i+24,i+24+len)})
    i+=24+len
    if(tag==='ENDB')break
  }
  a.equal(raw.length,i)
  a.equal(blocks.at(-1).tag,'ENDB')
  // 对齐基准是 DNA1 的内容起点，所有计数及字段长度都先限界。
  const dna=blocks.find(b=>b.tag==='DNA1').body
  let cursor=0
  function next(n) {
    a(n>=0 && cursor+n<=dna.length)
    cursor+=n
    return dna.toString('ascii',cursor-n,cursor)
  }
  function count(){
    const size=dna.readUInt32LE(cursor)
    a(size<60000)
    cursor+=4
    return size
  }
  function word(){
    const x=dna.readUInt16LE(cursor)
    cursor+=2
    return x
  }
  function table(){
    const entries=Array.from({length:count()},()=>{
      const end=dna.indexOf(0,cursor)
      a(end>=cursor && end-cursor<4096)
      const val=next(end-cursor)
      cursor++
      return val
    })
    cursor=(cursor+3)&~3
    return entries
  }
  a.equal(next(8),'SDNANAME')
  const fields=table()
  a.equal(next(4),'TYPE')
  const types=table()
  a.equal(next(4),'TLEN')
  const lengths=types.map(word)
  cursor=(cursor+3)&~3
  a.equal(next(4),'STRC')
  const size=count()
  let selector=-1
  for(let n=0;n<size;n++){
    const id=word(), total=word()
    a(total<1024 && id<types.length)
    const first=[]
    for(let j=0;j<total;j++) {
      const kind=word(), key=word()
      a(kind<types.length && key<fields.length)
      if(j<2) first.push([types[kind],fields[key]])
    }
    if(types[id]==='FileSelectParams') {
      a.equal(lengths[id],2088)
      a.deepEqual(first,[['char','title[96]'],['char','dir[1090]']])
      selector=n
    }
  }
  a(selector>=0)
  const dirs=blocks.filter(x=>x.tag==='DATA' && x.schema===selector).map(x=>{
    a.equal(x.len,2088)
    return x.start+24+96
  })
  a(dirs.length>=1)
  const tags={}
  for(const b of blocks) tags[b.tag]=(tags[b.tag]||0)+1
  a.equal(tags.ME,69)
  a.equal(tags.OB,69)
  return {dirs,blocks,raw,tags}
}
function clean(bytes,log=()=>{}) {
  const before=inspect(bytes)
  const result=Buffer.from(before.raw)
  let changed=0
  for(const start of before.dirs) {
    const data=result.subarray(start,start+1090)
    if(!/^[a-z]:[\\/]/i.test(data.toString('latin1',0,3))) continue
    data.fill(0)
    data.write('//')
    changed++
  }
  const after=inspect(result)
  a.deepEqual(before.tags,after.tags)
  a.deepEqual(before.dirs,after.dirs)
  let different=0
  const compareHash=crypto.createHash('sha256')
  before.blocks.forEach((b,i)=>{
    const dst=after.blocks[i]
    a(b.start===dst.start && b.len===dst.len && b.schema===dst.schema)
    if(b.body.equals(dst.body))return compareHash.update(dst.body)
    const pos=b.start+24+96
    a(after.dirs.includes(pos))
    a(b.body.subarray(0,96).equals(dst.body.subarray(0,96)))
    a(b.body.subarray(1186).equals(dst.body.subarray(1186)))
    different++
  })
  a.equal(different,changed)
  const source=result.toString('latin1')
  a(!/[A-Z]:[\\/](Users|Documents|Program Files|Windows|Temp)[\\/]/i.test(source))
  a(!source.includes('\\\\Users\\\\') && !source.includes('/Users/'))
  for(const token of [process.env.USERNAME,home]) {
    if(!token || token.length<2 || /^[a-zA-Z]{1,5}$/.test(token))continue
    for(const encoding of ['utf8','utf16le'])a(result.indexOf(Buffer.from(token,encoding))===-1,'仍有工作路径信息')
  }
  log('28 母件输入 SHA256 '+digest(bytes))
  log(`28 文件浏览器目录历史清理 ${changed} 处。原样保留 ${before.blocks.length-different} 个块，逐字节比较通过。`)
  log(`28 对象 ${after.tags.OB}，网格 ${after.tags.ME}，材质 ${after.tags.MA}，未改块正文摘要 ${compareHash.digest('hex')}`)
  log('28 交付母件为无压缩 BLENDER-v405，清理后仅做块结构复读，未据此认定 Blender 再开通过。')
  log('28 交付母件 SHA256 '+digest(result))
  return result
}
module.exports={inspect,clean}
if(require.main===module) {
  const dir=path.join(home,'.lab/clean')
  fs.mkdirSync(dir,{recursive:true})
  const target=path.join(dir,'28_oven.blend')
  const b=clean(fs.readFileSync(path.join(home,'sources/studio/28_oven.blend')),console.log)
  fs.writeFileSync(target,b)
  a(fs.readFileSync(target).equals(b))
  console.log('28 清理副本回读通过，原母件保持原状。')
}
