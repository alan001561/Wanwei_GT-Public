/* 固定版分卷。卷数据按相对路径引用已有字节，一字节只占一次磁盘。
 * 核验会逐卷回读、重组每个文件并注入错字节反例。只有显式的独立接收操作会物化副本。
 */
'use strict'
const fs=require('node:fs')
const path=require('node:path')
const assert=require('node:assert/strict')
const crypto=require('node:crypto')
const PART=2*1024*1024
const INDEX='proof/42_volumes'
const ROOT=path.resolve(__dirname,'../..')
const sha=raw=>crypto.createHash('sha256').update(raw).digest('hex')
const roots=['project','sources','licenses','proof']
const format=n=>String(n).padStart(2,'0')

function valid(file) {
  assert(typeof file==='string' && /^[A-Za-z0-9_.\/-]+$/.test(file))
  const parts=file.split('/')
  assert(roots.includes(parts[0]) && parts.every(p=>p.length && !p.startsWith('.')))
  assert(!file.startsWith(INDEX+'/'))
  return file
}
function readRange(root,entry) {
  const disk=path.join(root,valid(entry.path))
  assert(Number.isSafeInteger(entry.offset) && entry.offset>=0)
  assert(Number.isSafeInteger(entry.bytes) && entry.bytes>0 && entry.bytes<=PART)
  assert(!fs.lstatSync(disk).isSymbolicLink() && fs.realpathSync(disk).startsWith(fs.realpathSync(root)+path.sep))
  const buf=Buffer.alloc(entry.bytes)
  const fd=fs.openSync(disk,'r')
  try {
    let got=0
    while(got<entry.bytes) {
      const amount=fs.readSync(fd,buf,got,entry.bytes-got,entry.offset+got)
      assert(amount>0,'卷数据不足')
      got+=amount
    }
  } finally {fs.closeSync(fd)}
  return buf
}
function build(root,records,version) {
  const output=path.join(root,INDEX)
  assert(!fs.existsSync(output) && !fs.existsSync(path.join(root,'ready.json')))
  fs.mkdirSync(output)
  const volumes=[]
  let entries=[],cursor=0,total=0
  function finish() {
    if(!cursor) return
    const name='42_v'+format(volumes.length+1)
    const bin=Buffer.concat(entries.map(item=>readRange(root,item)))
    assert.equal(bin.length,cursor)
    const book={version,name,bytes:cursor,sha256:sha(bin),entries}
    const ref=INDEX+'/'+name+'.json'
    const data=JSON.stringify(book,null,2)+'\n'
    fs.writeFileSync(path.join(root,ref),data,{flag:'wx'})
    volumes.push({name,bytes:cursor,sha256:book.sha256,index:ref,index_sha256:sha(data)})
    total+=cursor
    cursor=0
    entries=[]
  }
  for(const row of records) {
    valid(row.path)
    let offset=0
    assert(row.bytes>0)
    while(offset<row.bytes) {
      const bytes=Math.min(PART-cursor,row.bytes-offset)
      const item={path:row.path,offset,bytes,start:cursor}
      item.sha256=sha(readRange(root,item))
      entries.push(item)
      offset+=bytes
      cursor+=bytes
      if(cursor===PART) finish()
    }
  }
  finish()
  const index={version,mode:'独立分卷索引，数据为已有文件的连续字节区间，未另存等体积归档',limit:PART,bytes:total,
    excludes:['ready.json',INDEX+'/'],volumes}
  fs.writeFileSync(path.join(output,'42_index.json'),JSON.stringify(index,null,2)+'\n',{flag:'wx'})
  const result=check(root,records,version)
  fs.writeFileSync(path.join(output,'42_readback.json'),JSON.stringify(result,null,2)+'\n',{flag:'wx'})
  return result
}
function readBooks(root,version) {
  const index=JSON.parse(fs.readFileSync(path.join(root,INDEX,'42_index.json'),'utf8'))
  assert(index.version===version && index.limit===PART && index.volumes.length>1)
  let n=0
  const books=index.volumes.map((v,i)=>{
    const name='42_v'+format(i+1)
    assert(v.name===name && v.index===INDEX+'/'+name+'.json')
    const raw=fs.readFileSync(path.join(root,v.index))
    assert.equal(sha(raw),v.index_sha256)
    const book=JSON.parse(raw.toString('utf8'))
    assert(book.version===version && book.name===v.name && book.bytes===v.bytes && book.sha256===v.sha256)
    assert(v.bytes>0 && v.bytes<=PART && (i===index.volumes.length-1 || v.bytes===PART))
    n+=v.bytes
    return book
  })
  assert.equal(n,index.bytes)
  return books
}
function check(root,records,version,mode='verify') {
  const books=readBooks(root,version)
  const active=records.filter(r=>!r.path.startsWith(INDEX+'/'))
  const dir=mode==='receive' && fs.existsSync(path.join(root,'42_v01.part'))?root:path.join(root,'.local','42_transfer')
  const target=path.join(root,'.local','42_recovered')
  // 仅供接收方另外授权的显式写盘。默认校验完全在内存内重组。
  if(mode==='write') {
    assert(!fs.existsSync(dir),'已有分卷，保留')
    fs.mkdirSync(dir,{recursive:true})
  }
  if(mode==='receive') {
    assert(!fs.existsSync(target),'已有恢复目录，保留')
    fs.mkdirSync(target,{recursive:true})
  }
  let series=0,offset=0,hash=crypto.createHash('sha256'),bytes=0,spans=0,corrupt=0
  const all=crypto.createHash('sha256')
  for(const book of books) {
    const filename=path.join(dir,book.name+'.part')
    const data=mode==='receive'?fs.readFileSync(filename):Buffer.concat(book.entries.map(e=>readRange(root,e)))
    assert(data.length===book.bytes && sha(data)===book.sha256,book.name+' 总摘要不符')
    all.update(data)
    bytes+=data.length
    if(mode==='write') fs.writeFileSync(filename,data,{flag:'wx'})
    if(!corrupt) {
      const example=Buffer.from(data)
      example[example.length>>1]^=1
      assert.notEqual(sha(example),book.sha256)
      const item=book.entries.find(e=>e.start<=example.length/2 && e.start+e.bytes>example.length/2)
      assert.notEqual(sha(example.subarray(item.start,item.start+item.bytes)),item.sha256)
      corrupt++
    }
    let cursor=0
    for(const entry of book.entries) {
      const row=active[series]
      assert(row && valid(entry.path)===row.path && entry.offset===offset && entry.start===cursor)
      assert(entry.bytes>0 && entry.bytes+entry.start<=data.length)
      const slice=data.subarray(entry.start,entry.start+entry.bytes)
      assert.equal(sha(slice),entry.sha256)
      hash.update(slice)
      if(mode==='receive') {
        const destination=path.join(target,row.path)
        fs.mkdirSync(path.dirname(destination),{recursive:true})
        if(offset===0) fs.writeFileSync(destination,slice,{flag:'wx'})
        else fs.appendFileSync(destination,slice)
      }
      cursor+=entry.bytes
      offset+=entry.bytes
      spans++
      if(offset===row.bytes) {
        assert.equal(hash.digest('hex'),row.sha256,row.path+' 重组摘要不符')
        if(mode==='receive') assert.equal(sha(fs.readFileSync(path.join(target,row.path))),row.sha256)
        series++
        offset=0
        hash=crypto.createHash('sha256')
      }
    }
    assert.equal(cursor,book.bytes)
  }
  assert(offset===0 && series===active.length)
  if (mode==='write' || mode==='receive') {
    // 实体卷目录自身带恢复入口、卷表与清单。收件人不需要另备工程原件。
    const location=mode==='write'?dir:target
    const bootstrap=records.filter(r=>r.path.startsWith(INDEX+'/') ||
      (mode==='write' && r.path==='sources/tools/42_volumes.cjs'))
    for(const row of bootstrap) {
      assert(row.path==='sources/tools/42_volumes.cjs' || /^proof\/42_volumes\/42_[a-z0-9_]+\.json$/.test(row.path))
      const payload=fs.readFileSync(path.join(root,row.path))
      assert(payload.length===row.bytes && sha(payload)===row.sha256)
      const destination=path.join(location,row.path)
      fs.mkdirSync(path.dirname(destination),{recursive:true})
      fs.writeFileSync(destination,payload,{flag:'wx'})
    }
    const ready=fs.readFileSync(path.join(root,'ready.json'))
    assert.deepEqual(JSON.parse(ready.toString('utf8')).files,records)
    fs.writeFileSync(path.join(location,'ready.json'),ready,{flag:'wx'})
  }
  return {version,volumes:books.length,reassembled_files:series,spans,bytes,stream_sha256:all.digest('hex'),corrupt_example_rejected:corrupt===1}
}

if(require.main===module) {
  const manifest=JSON.parse(fs.readFileSync(path.join(ROOT,'ready.json'),'utf8'))
  assert(manifest.owner==='42_inkreef' && manifest.contract==='GT-D1.1-N')
  const mode=process.argv.includes('--materialize42')?'write':process.argv.includes('--receive42')?'receive':'verify'
  const result=check(ROOT,manifest.files,manifest.version,mode)
  assert.deepEqual(result,JSON.parse(fs.readFileSync(path.join(ROOT,INDEX,'42_readback.json'),'utf8')))
  console.log('42 分卷回读',JSON.stringify(result))
}
module.exports={build,check}
