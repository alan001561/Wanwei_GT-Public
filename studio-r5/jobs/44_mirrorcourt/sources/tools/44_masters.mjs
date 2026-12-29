// 只处理 Blender 文件浏览器的历史目录。已解压主数据的其余字节必须完全一致。
import {readFileSync} from 'node:fs'
import {strict as check} from 'node:assert'
import {createHash} from 'node:crypto'
import {zstdCompressSync,zstdDecompressSync} from 'node:zlib'
import {pathToFileURL} from 'node:url'
export const digest=input=>createHash('sha256').update(input).digest('hex')
const masterNames=['44_cake','44_casement','44_pod']
function structure(b) {
  check.equal(b.toString('ascii',0,12),'BLENDER-v405')
  const blocks=[]
  let ended=false
  for(let i=12;i<b.length;) {
    const type=b.toString('ascii',i,i+4), size=b.readUInt32LE(i+4)
    const schema=b.readUInt32LE(i+16),instances=b.readUInt32LE(i+20)
    blocks.push({type,offset:i+24,size,schema,instances})
    i+=size+24
    check.ok(i<=b.length && (!ended))
    if(type==='ENDB')ended=true
  }
  check.ok(ended)
  const dna=blocks.find(r=>r.type==='DNA1')
  check.ok(dna)
  const s=b.subarray(dna.offset,dna.offset+dna.size)
  let k=0
  function mark(tag) {
    k=(k+3)&~3
    check.equal(s.toString('ascii',k,k+4),tag)
    k+=4
  }
  function string() {
    const end=s.indexOf(0,k)
    check.ok(end>k)
    const text=s.toString('utf8',k,end)
    k=end+1
    return text
  }
  function int(){const v=s.readUInt32LE(k);k+=4;return v}
  function short(){const v=s.readUInt16LE(k);k+=2;return v}
  mark('SDNA');mark('NAME')
  const names=Array.from({length:int()},string)
  mark('TYPE')
  const types=Array.from({length:int()},string)
  mark('TLEN')
  const sizes=Array.from({length:types.length},short)
  mark('STRC')
  const defs=Array.from({length:int()},()=>{
    const t=short(),count=short()
    const fields=Array.from({length:count},()=>[types[short()],names[short()]].join(' '))
    return {name:types[t],size:sizes[t],fields}
  })
  const id=defs.findIndex(d=>d.name==='FileSelectParams')
  check.notEqual(id,-1)
  check.deepEqual(defs[id].fields.slice(0,2),['char title[96]','char dir[1090]'])
  const slots=blocks.filter(r=>r.type==='DATA' && r.schema===id)
  check.ok(slots.length>0)
  const ranges=slots.map(r=>{
    check.equal(r.instances,1)
    check.equal(r.size,defs[id].size)
    return [r.offset+96,r.offset+96+1090]
  })
  return {ranges,blocks,defs}
}
export function cleanedMaster(file) {
  const raw=zstdDecompressSync(file)
  const {ranges,blocks,defs}=structure(raw)
  const result=Buffer.from(raw)
  let adjusted=0
  for(const [start,end] of ranges){
    const dir=raw.subarray(start,end)
    if(!dir.some(x=>x!==0))continue
    result.fill(0,start,end)
    adjusted++
  }
  const compressed=adjusted?zstdCompressSync(result):file
  const fresh=zstdDecompressSync(compressed)
  check.ok(fresh.equals(result))
  check.deepEqual(structure(fresh).ranges,ranges)
  // 将目录字段还原到内存副本后，校验包含嵌入图像和 SDNA 在内的所有字节。
  const restored=Buffer.from(fresh)
  for(const [start,end] of ranges)raw.copy(restored,start,start,end)
  check.ok(restored.equals(raw))
  const text=fresh.toString('latin1')
  check.doesNotMatch(text,/(?:[a-zA-Z]:[\\/][a-zA-Z0-9_ -]{2,}[\\/]|\/(?:home|Users|mnt|tmp)\/[\w-]+\/|\\Users\\|file:\/\/\/)/i)
  const maps=new Set(text.match(/\/\/\.\.\/workshop\/maps\/44_[a-z0-9_]+\.png/g))
  const meshCount=blocks.filter(r=>r.type.startsWith('ME') && defs[r.schema]?.name==='Mesh').length
  check.ok(meshCount>0 && maps.size>=9)
  const relativeNames=[...maps].map(s=>s.split('/').at(-1))
  for(const name of relativeNames) {
    const pixels=readFileSync(new URL('../workshop/maps/'+name,import.meta.url))
    check.ok(fresh.includes(pixels),name+' 嵌入纹理与源件不符')
  }
  return {compressed,adjusted,meshCount,maps:maps.size,expanded:digest(fresh),fileHash:digest(compressed)}
}
if(process.argv[1] && pathToFileURL(process.argv[1]).href===import.meta.url){
  for(const id of masterNames) {
    const input=readFileSync(new URL('../masters/'+id+'.blend',import.meta.url))
    const info=cleanedMaster(input)
    if(process.argv.includes('--sealed'))check.equal(info.adjusted,0)
    console.log(id,'网格',info.meshCount,'嵌入图逐字节一致',info.maps,'待清空目录字段',info.adjusted,
      '清理后主数据摘要',info.expanded,'清理后文件摘要',info.fileHash)
  }
  console.log('44_MASTER_PASS')
}
