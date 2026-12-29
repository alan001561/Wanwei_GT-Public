// 检查 Blender 4.5 的可寻址 Zstandard 帧。只清空文件选择器的用户目录偏好。
// 不调用外部命令，不重存场景，不记录原字段值。源文件保持不动。
import fs from 'node:fs'
import zlib from 'node:zlib'
import {strict as assert} from 'node:assert'
import {createHash} from 'node:crypto'
import {fileURLToPath} from 'node:url'
import path from 'node:path'

const root=fileURLToPath(new URL('../',import.meta.url))
const original=path.resolve(root,'sources/43_masters.blend')
const sha=b=>createHash('sha256').update(b).digest('hex')
function take(fd,pos,n){
  const b=Buffer.alloc(n)
  assert.equal(fs.readSync(fd,b,0,n,pos),n)
  return b
}
function inspect(file){
  const fd=fs.openSync(file,'r')
  const bytes=fs.fstatSync(fd).size
  const last=take(fd,bytes-9,9)
  const count=last.readUInt32LE(0)
  assert.equal(last.readUInt32LE(5),0x8f92eab1)
  assert.equal(last[4],0)
  assert.ok(count>0&&count<500)
  const table=take(fd,bytes-17-count*8,17+count*8)
  assert.equal(table.readUInt32LE(0),0x184d2a5e)
  assert.equal(table.readUInt32LE(4),table.length-8)
  let ptr=0,plain=0
  const frames=[]
  for(let i=0;i<count;i++){
    const size=table.readUInt32LE(8+i*8),length=table.readUInt32LE(12+i*8)
    assert.ok(size>0&&length>0&&size<8e6&&length<12e6)
    frames.push({ptr,size,length,plain,i})
    ptr+=size
    plain+=length
  }
  assert.equal(ptr+table.length,bytes)
  const raw=f=>take(fd,f.ptr,f.size)
  function data(f){
    const chunk=zlib.zstdDecompressSync(raw(f),{maxOutputLength:f.length})
    assert.equal(chunk.length,f.length)
    return chunk
  }
  assert.equal(data(frames[0]).subarray(0,12).toString(),'BLENDER-v405')
  return {frames,raw,data,table,plain,close(){fs.closeSync(fd)}}
}
function filePanel(b){
  const p=b.lastIndexOf('SDNANAME')
  assert.ok(p>=0,'缺少 Blender SDNA')
  const dna=b.subarray(p)
  let i=8
  const section=name=>{assert.equal(dna.subarray(i,i+4).toString(),name);i+=4}
  function names(){
    const n=dna.readUInt32LE(i), words=[]
    assert.ok(n>0&&n<40000)
    i+=4
    for(let k=0;k<n;k++){
      const end=dna.indexOf(0,i)
      assert.ok(end>=i)
      words.push(dna.subarray(i,end).toString())
      i=end+1
    }
    i=(i+3)&~3
    return words
  }
  const members=names()
  section('TYPE')
  const types=names()
  section('TLEN')
  const lengths=types.map(()=>{const n=dna.readUInt16LE(i);i+=2;return n})
  i=(i+3)&~3
  section('STRC')
  const total=dna.readUInt32LE(i)
  assert.ok(total<20000)
  i+=4
  for(let k=0;k<total;k++){
    const t=dna.readUInt16LE(i),n=dna.readUInt16LE(i+2)
    i+=4
    if(types[t]==='FileSelectParams'){
      assert.equal(types[dna.readUInt16LE(i)],'char')
      assert.equal(members[dna.readUInt16LE(i+2)],'title[96]')
      assert.equal(members[dna.readUInt16LE(i+6)],'dir[1090]')
      return {type:k,size:lengths[t],offset:96,limit:1090}
    }
    i+=4*n
  }
  throw Error('文件选择器结构不符')
}
function nativePaths(block){
  const s=block.toString('latin1')
  return /(?:[a-z]:[\\/](?:users|program files|windows|documents|temp)|[\\/](?:Users|home)[\\/][^\\/]{1,80}[\\/]|\.worktrees[\\/])/i.test(s)
}
export function prepareBlend(target=null,source=original){
  const src=inspect(source)
  let out=null,changed=0,found=0,missing=0,frame=-1
  const chunks=[],protectedHash=createHash('sha256')
  try{
    const layout=filePanel(src.data(src.frames.at(-1)))
    const index=Buffer.from(src.table)
    if(target){
      assert.equal(path.basename(target),'43_masters.blend')
      assert.ok(path.resolve(target).startsWith(path.resolve(root,'handoff')+path.sep))
      assert.ok(!fs.existsSync(target))
      out=fs.openSync(target,'wx')
    }
    for(const f of src.frames){
      const part=src.data(f)
      let dirty=false
      for(let k=part.indexOf('DATA');k>=0&&k+24<part.length;k=part.indexOf('DATA',k+4)){
        if(part.readUInt32LE(k+4)!==layout.size||part.readUInt32LE(k+16)!==layout.type||part.readUInt32LE(k+20)!==1)continue
        const pos=k+24+layout.offset
        assert.ok(pos+layout.limit<=part.length)
        const end=part.indexOf(0,pos)
        assert.ok(end>=pos&&end<pos+layout.limit)
        found++
        if(end===pos||part.subarray(pos,end).toString().startsWith('//'))continue
        assert.ok(nativePaths(part.subarray(pos,end)),'出现未知非相对目录，停止净化')
        changed+=end-pos
        part.fill(0,pos,end)
        dirty=true
        frame=f.i
      }
      assert.ok(!nativePaths(part),'仍含用户目录')
      const payload=dirty?zlib.zstdCompressSync(part,{params:{[zlib.constants.ZSTD_c_compressionLevel]:5}}):src.raw(f)
      if(dirty)assert.ok(zlib.zstdDecompressSync(payload).equals(part))
      index.writeUInt32LE(payload.length,8+8*f.i)
      chunks.push(sha(part))
      protectedHash.update(part)
      if(out!==null)assert.equal(fs.writeSync(out,payload),payload.length)
      if(!dirty)missing++
    }
    assert.ok(found>0)
    if(out!==null){
      assert.equal(fs.writeSync(out,index),index.length)
      fs.fsyncSync(out)
      fs.closeSync(out)
      out=null
      const check=inspect(target)
      try{
        assert.equal(check.plain,src.plain)
        for(const f of check.frames)assert.equal(sha(check.data(f)),chunks[f.i])
      }finally{check.close()}
    }
    return {field:'FileSelectParams.dir',panels:found,cleared:changed,frame,unchanged:missing,frames:chunks.length,rawBytes:src.plain,cleanSha256:protectedHash.digest('hex')}
  }finally{
    if(out!==null)fs.closeSync(out)
    src.close()
  }
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  const check=prepareBlend()
  console.log('43 母件隐私预检',JSON.stringify(check))
}
