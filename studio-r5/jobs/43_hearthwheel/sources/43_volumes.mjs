// 四个目录各是一卷。原件就是卷内数据，不生成第二套文件或压缩包。
// 每卷按 UTF-8 相对路径排序，先逐块读，再按文件边界重组并独立校验。
import fs from 'node:fs'
import path from 'node:path'
import {createHash} from 'node:crypto'
import {strict as assert} from 'node:assert'
import {fileURLToPath} from 'node:url'

const here=path.resolve(fileURLToPath(new URL('../',import.meta.url)))
export const VOLUMES=['project','sources','licenses','proof']
export const TABLE='proof/43_volumes.json'
export const REPORT='proof/43_volumes.log'
const HEADER=[TABLE,REPORT,'ready.json']
const CHUNK=1024*1024
const hash=()=>createHash('sha256')
export function order(a,b){return Buffer.compare(Buffer.from(a),Buffer.from(b))}
export function relativeSafe(name){
  assert.equal(typeof name,'string')
  assert.ok(!/[\\:\0\r\n]/.test(name)&&name.normalize('NFC')===name,'卷内路径或编码有误')
  const parts=name.split('/')
  assert.ok(VOLUMES.includes(parts[0])&&parts.length>=2&&parts.every(x=>x&&x!=='.'&&x!=='..'&&!x.startsWith('.')&&!/[ .]$/.test(x)),name)
  return name
}
export function regular(dir){
  const st=fs.lstatSync(dir)
  assert.ok(st.isDirectory()&&!st.isSymbolicLink(),'拒绝目录重定向')
}
export function payloads(root){
  regular(root)
  const paths=[]
  function visit(dirname){
    const folder=path.join(root,dirname)
    regular(folder)
    for(const item of fs.readdirSync(folder,{withFileTypes:true})){
      const name=relativeSafe(dirname+'/'+item.name)
      assert.ok(!item.isSymbolicLink(),name)
      if(item.isDirectory())visit(name)
      else{
        assert.ok(item.isFile()&&fs.lstatSync(path.join(root,name)).isFile(),name)
        paths.push(name)
      }
    }
  }
  VOLUMES.forEach(visit)
  assert.equal(new Set(paths.map(x=>x.toLowerCase())).size,paths.length)
  return paths.sort(order)
}
export function digest(file){
  const fd=fs.openSync(file,'r')
  const h=hash()
  try{
    const bytes=fs.fstatSync(fd).size
    const buffer=Buffer.allocUnsafe(Math.min(CHUNK,Math.max(1,bytes)))
    let total=0
    while(total<bytes){
      const n=fs.readSync(fd,buffer,0,Math.min(bytes-total,buffer.length),total)
      assert.ok(n>0)
      h.update(buffer.subarray(0,n))
      total+=n
    }
    return {bytes,sha256:h.digest('hex')}
  }finally{fs.closeSync(fd)}
}
export function catalogue(root){
  return payloads(root).map(p=>({path:p,...digest(path.join(root,p))}))
}
function parts(root,files){
  const chunks=[]
  const buf=Buffer.allocUnsafe(CHUNK)
  const h=hash()
  let bytes=0,pos=0
  function flush(){
    if(!pos)return
    const b=buf.subarray(0,pos)
    h.update(b)
    chunks.push({offset:bytes,bytes:pos,sha256:hash().update(b).digest('hex')})
    bytes+=pos
    pos=0
  }
  for(const file of files){
    const fd=fs.openSync(path.join(root,file.path),'r')
    try{
      let left=file.bytes
      assert.equal(fs.fstatSync(fd).size,left)
      while(left){
        const n=fs.readSync(fd,buf,pos,Math.min(left,CHUNK-pos),null)
        assert.ok(n>0)
        left-=n
        pos+=n
        if(pos===CHUNK)flush()
      }
    }finally{fs.closeSync(fd)}
  }
  flush()
  return {bytes,sha256:h.digest('hex'),chunks}
}
export function createTable(root,version){
  const rows=catalogue(root).filter(f=>!HEADER.includes(f.path))
  const volumes=VOLUMES.map((dir,i)=>{
    let offset=0
    const files=rows.filter(f=>f.path.startsWith(dir+'/')).map(f=>{
      const start=offset
      offset+=f.bytes
      return {...f,offset:start}
    })
    assert.ok(files.length&&offset)
    return {id:i+1,dir,files,...parts(root,files)}
  })
  return {owner:'43_hearthwheel',version,chunk_bytes:CHUNK,header:HEADER,volumes}
}
function consume(root,volume){
  const fileHash=hash(),stream=hash()
  const paths=volume.files
  const pages=volume.chunks
  const piece=Buffer.allocUnsafe(64151)
  let byte=0,block=0,within=0,pageHash=hash()
  for(const file of paths){
    assert.equal(file.offset,byte)
    const current=fileHash.copy()
    const fd=fs.openSync(path.join(root,relativeSafe(file.path)),'r')
    try{
      assert.equal(fs.fstatSync(fd).size,file.bytes)
      let left=file.bytes
      while(left){
        const page=pages[block]
        assert.equal(page.offset+within,byte,'块偏移不连续')
        const n=fs.readSync(fd,piece,0,Math.min(left,page.bytes-within,piece.length),null)
        assert.ok(n>0)
        const buf=piece.subarray(0,n)
        current.update(buf)
        pageHash.update(buf)
        stream.update(buf)
        byte+=n
        within+=n
        left-=n
        if(within===page.bytes){
          assert.equal(pageHash.digest('hex'),page.sha256,'块校验失败 '+volume.dir+' '+block)
          block++
          pageHash=hash()
          within=0
        }
      }
    }finally{fs.closeSync(fd)}
    assert.equal(current.digest('hex'),file.sha256,'重组文件摘要不符 '+file.path)
  }
  assert.equal(block,pages.length)
  assert.equal(within,0)
  assert.equal(byte,volume.bytes)
  assert.equal(stream.digest('hex'),volume.sha256)
  return `43 卷 ${volume.id}  ${volume.dir}  文件 ${paths.length}  块 ${pages.length}  字节 ${byte}  SHA256 ${volume.sha256}`
}
export function verifyVolumes(root,version){
  const files=payloads(root).filter(p=>!HEADER.includes(p))
  const table=JSON.parse(fs.readFileSync(path.join(root,TABLE),'utf8'))
  assert.equal(table.owner,'43_hearthwheel')
  assert.equal(table.version,version)
  assert.equal(table.chunk_bytes,CHUNK)
  assert.deepEqual(table.header,HEADER)
  assert.deepEqual(table.volumes.map(v=>v.dir),VOLUMES)
  const lines=[]
  for(const [i,v] of table.volumes.entries()){
    assert.equal(v.id,i+1)
    assert.deepEqual(v.files.map(f=>f.path),files.filter(p=>p.startsWith(v.dir+'/')))
    assert.ok(v.chunks.every((c,j)=>c.bytes>0&&c.bytes<=CHUNK&&(j===v.chunks.length-1||c.bytes===CHUNK)))
    lines.push(consume(root,v))
  }
  lines.push(`43 分卷按文件边界重组  目录 ${table.volumes.length}  文件 ${files.length}  块 ${table.volumes.reduce((n,v)=>n+v.chunks.length,0)}  失败 0`)
  return lines.join('\n')+'\n'
}
if(process.argv[1]&&fileURLToPath(import.meta.url)===path.resolve(process.argv[1])){
  const root=path.basename(path.dirname(here))==='handoff'?here:path.join(here,'handoff','R5.1')
  process.stdout.write(verifyVolumes(root,'R5.1'))
}
