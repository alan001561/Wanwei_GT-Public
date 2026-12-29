/* 仅针对 42 组 4.5.16 源件。输出外链贴图的独立可编辑工作室。
 * 整个转换在内存中完成，不对原件写入，不生成中间图、临时归档或解压文件。
 * 固定版内不需要有本机原始母件。无参数只回读交付工作室与 22 张相对图。
 */
'use strict'
const fs = require('node:fs')
const path = require('node:path')
const z = require('node:zlib')
const crypto = require('node:crypto')
const assert = require('node:assert/strict')
const home = path.resolve(__dirname, '..', 'atelier')
const original = path.join(home, '42_atelier.blend')
const portable = path.join(home, '42_editable.blend')
const fingerprint = 'ccb99518f753ba7b6236404197cd0c4eec4e476df74163a31a671442d0dd4cf7'
const hash = bytes => crypto.createHash('sha256').update(bytes).digest('hex')
const catalog = JSON.parse(fs.readFileSync(path.join(home, '42_catalog.json'), 'utf8'))
const images = new Map()
for (const mat of Object.values(catalog.materials)) {
  images.set(mat.base,mat.sha256[0])
  images.set(mat.detail,mat.sha256[1])
}

function parse(all) {
  assert.equal(all.toString('ascii',0,12),'BLENDER-v405')
  const blocks=[]
  let offset=12
  while (offset+24<=all.length) {
    const length=all.readUInt32LE(offset+4)
    assert(offset+24+length<=all.length)
    blocks.push({
      tag:all.toString('ascii',offset,offset+4).replaceAll('\0',''),
      type:all.readUInt32LE(offset+16),
      address:all.readBigUInt64LE(offset+8),
      header:all.subarray(offset,offset+24),
      data:all.subarray(offset+24,offset+24+length)
    })
    offset+=24+length
  }
  assert.equal(offset,all.length)
  assert.equal(blocks.at(-1).tag,'ENDB')
  assert.equal(blocks.at(-2).tag,'DNA1')
  return blocks
}

function schema(dna) {
  assert.equal(dna.toString('ascii',0,4),'SDNA')
  let cursor=4
  const u32=()=>{cursor+=4;return dna.readUInt32LE(cursor-4)}
  const u16=()=>{cursor+=2;return dna.readUInt16LE(cursor-2)}
  const tag=name=>{assert.equal(dna.toString('ascii',cursor,cursor+4),name);cursor+=4}
  function list(label) {
    tag(label)
    const count=u32(), entries=[]
    for(let i=0;i<count;i++) {
      const end=dna.indexOf(0,cursor)
      assert(end>cursor)
      entries.push(dna.toString('ascii',cursor,end))
      cursor=end+1
    }
    cursor=(cursor+3)&~3
    return entries
  }
  const names=list('NAME'), types=list('TYPE')
  tag('TLEN')
  const sizes=types.map(u16)
  cursor=(cursor+3)&~3
  tag('STRC')
  const count=u32(), structs=[]
  for (let i=0;i<count;i++) {
    const ti=u16(), amount=u16()
    const fields={}
    let start=0
    for (let j=0;j<amount;j++) {
      const type=u16(), name=names[u16()]
      let n=name.includes('*')?8:sizes[type]
      for(const match of name.matchAll(/\[(\d+)\]/g)) n*=Number(match[1])
      fields[name]=[start,n]
      start+=n
    }
    structs.push({title:types[ti],size:sizes[ti],fields})
  }
  // 碰到结构变化就停止，绝不套用到别的文件版本。
  assert.equal(structs[244].title,'Image')
  assert.deepEqual(structs[244].fields['name[1024]'],[232,1024])
  assert.deepEqual(structs[244].fields['*packedfile'],[1384,8])
  assert.deepEqual(structs[244].fields.packedfiles,[1392,16])
  assert.equal(structs[240].title,'ImagePackedFile')
  assert.deepEqual(structs[240].fields['*packedfile'],[16,8])
  assert.equal(structs[681].title,'PackedFile')
  assert.deepEqual(structs[681].fields['*data'],[8,8])
  assert.equal(structs[822].title,'FileSelectParams')
  assert.deepEqual(structs[822].fields['dir[1090]'],[96,1090])
  return structs
}

function picture(block) {
  const raw=block.data
  assert.equal(raw.length,1576)
  const end=raw.indexOf(0,232)
  assert(end>=232 && end<1256)
  const rel=raw.toString('utf8',232,end)
  if (!rel) return ''
  assert(rel.startsWith('//42_maps/'))
  const key=rel.slice(10)
  assert(images.has(key) && path.basename(key)===key)
  assert.equal(hash(fs.readFileSync(path.join(home,'42_maps',key))),images.get(key))
  return key
}

function validate(packed) {
  const all=z.zstdDecompressSync(packed)
  const blocks=parse(all)
  const types=schema(blocks.at(-2).data)
  const relative=new Set()
  const meshBlocks=[]
  let geometry=false
  for(const b of blocks) {
    if(b.type===244) {
      const name=picture(b)
      if (name) {
        assert(b.data.subarray(1384,1408).every(x=>x===0))
        assert(b.data.subarray(b.data.indexOf(0,232),1256).every(x=>x===0))
        relative.add(name)
      }
    }
    if(b.type===822) assert(b.data.subarray(96,1186).every(x=>x===0))
    assert(!['ImagePackedFile','PackedFile'].includes(types[b.type].title))
    if (b.tag!=='DATA') geometry=b.tag==='ME'
    if (geometry) meshBlocks.push(b.header,b.data)
  }
  assert.equal(relative.size,22)
  assert.equal(blocks.filter(b=>b.tag==='ME').length,70)
  assert(!/(?:[a-zA-Z]:[\\/][A-Za-z0-9_ .-]{3,}[\\/]|Users[\\/]|AppData[\\/]|[.]worktrees|[.]codex[\\/])/i.test(all.toString('latin1')))
  const meshHash=crypto.createHash('sha256')
  for(const chunk of meshBlocks) meshHash.update(chunk)
  return {bytes:packed.length,sha256:hash(packed),logical_bytes:all.length,blocks:blocks.length,
    mesh_objects:70,external_images:relative.size,mesh_and_data_sha256:meshHash.digest('hex'),
    dna_sha256:hash(blocks.at(-2).data),private_paths:0}
}

function make() {
  assert(!fs.existsSync(portable),'交付工作室已存在，保留原文件')
  assert(!fs.existsSync(path.resolve(home,'../../ready.json')),'封版目录不制件')
  const source=fs.readFileSync(original)
  assert.equal(hash(source),fingerprint,'只允许本组此前已回读的原件')
  const raw=z.zstdDecompressSync(source)
  const blocks=parse(raw)
  schema(blocks.at(-2).data)
  const chunks=[raw.subarray(0,12)], removed=new Set()
  const oldGeometry=crypto.createHash('sha256')
  let geometry=false
  for(let i=0;i<blocks.length;i++) {
    const b=blocks[i]
    if (b.tag!=='DATA') geometry=b.tag==='ME'
    if (geometry) oldGeometry.update(b.header).update(b.data)
    if (b.type===822) b.data.fill(0,96,1186)
    if (b.type===244) {
      const key=picture(b)
      if(key) {
        const [image,payload,blob]=blocks.slice(i+1,i+4)
        assert.deepEqual([image.type,payload.type,blob.type],[240,681,0])
        assert([image,payload,blob].every(x=>x.tag==='DATA'))
        assert.equal(b.data.readBigUInt64LE(1384),payload.address)
        assert.equal(b.data.readBigUInt64LE(1392),image.address)
        assert.equal(b.data.readBigUInt64LE(1400),image.address)
        assert.equal(image.data.readBigUInt64LE(16),payload.address)
        assert.equal(payload.data.readBigUInt64LE(8),blob.address)
        assert.equal(payload.data.readUInt32LE(0),blob.data.length)
        assert.equal(hash(blob.data),images.get(key))
        for(const packet of [image,payload,blob]) removed.add(packet.address)
        b.data.fill(0,b.data.indexOf(0,232),1256)
        b.data.fill(0,1384,1408)
        i+=3
      }
    }
    chunks.push(b.header,b.data)
  }
  assert.equal(removed.size,66)
  const normalized=Buffer.concat(chunks)
  const ref=Buffer.alloc(8)
  for (const id of removed) {
    ref.writeBigUInt64LE(id)
    assert.equal(normalized.indexOf(ref),-1,'仍有引用留在文件中')
  }
  // 原生 .blend 的 Zstandard 分帧。顺序写入内存，输出单件，不落盘中间副本。
  const frames=[]
  for (let p=0;p<normalized.length;p+=2097152) {
    frames.push(z.zstdCompressSync(normalized.subarray(p,p+2097152),{params:{[z.constants.ZSTD_c_compressionLevel]:7}}))
  }
  const product=Buffer.concat(frames)
  const proof=validate(product)
  assert.equal(oldGeometry.digest('hex'),proof.mesh_and_data_sha256,'几何和从属属性有变')
  assert(z.zstdDecompressSync(product).equals(normalized))
  assert(product.length<4*1024*1024,'未取得小体积外链版')
  if(process.argv.includes('--make42')) fs.writeFileSync(portable,product,{flag:'wx'})
  return {...proof,source_sha256:fingerprint,identical_geometry:true,removed_embedded_blocks:removed.size}
}
if(require.main===module) {
  const info=process.argv.includes('--make42') || process.argv.includes('--memory42')?make():validate(fs.readFileSync(portable))
  console.log(JSON.stringify(info,null,2))
}
module.exports={validate}
