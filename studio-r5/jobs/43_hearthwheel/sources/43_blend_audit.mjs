// 只读本版本 Blender 文件的自描述结构、数据块和内嵌图集。无需启动 Blender 或执行文件中的代码。
import fs from 'node:fs'
import path from 'node:path'
import {strict as assert} from 'node:assert'
import {zstdDecompressSync} from 'node:zlib'
import {createHash} from 'node:crypto'
import {fileURLToPath} from 'node:url'

const here=path.resolve(fileURLToPath(new URL('../',import.meta.url)))
const root=path.basename(path.dirname(here))==='handoff'?here:path.join(here,'handoff','R5.1')
const get=p=>fs.readFileSync(path.join(root,p))
const art='project/districts/glass_deep/43_hearthwheel/art43/'
const index=JSON.parse(get(art+'43_models.json'))
const expected=JSON.parse(get('proof/43_blend_readback.json'))
const cleaned=JSON.parse(get('proof/43_blend_hygiene.json'))
const bytes=zstdDecompressSync(get('sources/43_masters.blend'),{maxOutputLength:40*1024*1024})
assert.equal(bytes.subarray(0,12).toString(),'BLENDER-v405')
assert.equal(bytes.length,cleaned.raw_bytes)
assert.equal(createHash('sha256').update(bytes).digest('hex'),cleaned.normalized_sha256)
const string=(b,k,n)=>b.subarray(k,k+n).toString('utf8').split('\0')[0]
const blocks=[],map=new Map()
let offset=12
while(offset<bytes.length){
  const p=offset
  const kind=string(bytes,p,4),size=bytes.readUInt32LE(p+4)
  const address=bytes.readBigUInt64LE(p+8)
  const sdna=bytes.readUInt32LE(p+16),count=bytes.readUInt32LE(p+20)
  offset=p+24+size
  assert.ok(offset<=bytes.length)
  const block={kind,size,sdna,count,address,b:bytes.subarray(p+24,offset)}
  blocks.push(block)
  if(address!==0n)map.set(address,block)
}
assert.equal(blocks.at(-1).kind,'ENDB')
const dna=blocks.find(b=>b.kind==='DNA1').b
assert.equal(dna.subarray(0,8).toString(),'SDNANAME')
let i=8
const u16=()=>{i+=2;return dna.readUInt16LE(i-2)}
const u32=()=>{i+=4;return dna.readUInt32LE(i-4)}
function section(id){
  i=(i+3)&~3
  assert.equal(dna.subarray(i,i+4).toString(),id)
  i+=4
}
function list(){
  const n=u32(),a=[]
  assert.ok(n<40000)
  for(let j=0;j<n;j++){
    const end=dna.indexOf(0,i)
    assert.ok(end>=i)
    a.push(dna.subarray(i,end).toString())
    i=end+1
  }
  return a
}
const names=list()
section('TYPE')
const kinds=list()
section('TLEN')
const lengths=kinds.map(()=>u16())
section('STRC')
const types={},ids=[],n=u32()
for(let j=0;j<n;j++){
  const t=u16(),fields=u16(),row={length:lengths[t],name:kinds[t],fields:{}}
  let cursor=0
  for(let q=0;q<fields;q++){
    const kind=u16(),name=names[u16()]
    const dim=[...name.matchAll(/\[(\d+)\]/g)].reduce((a,m)=>a*Number(m[1]),1)
    const size=dim*(name.includes('*')?8:lengths[kind])
    const key=name.replace(/^\*+/,'').split('[')[0]
    row.fields[key]={offset:cursor,size,type:kinds[kind]}
    cursor+=size
  }
  row.actual=cursor
  ids.push(row)
  types[row.name]=row
}
function at(type,key){
  const row=types[type]
  assert.equal(row.actual,row.length,'结构长度 '+type)
  assert.ok(row.fields[key],type+'.'+key)
  return row.fields[key].offset
}
const named=(b,type,key)=>string(b,at(type,key),types[type].fields[key].size)
const floats=(b,type,key,count=3)=>Array.from({length:count},(_,j)=>b.readFloatLE(at(type,key)+j*4))
const point=(b,type,key)=>b.readBigUInt64LE(at(type,key))
const typed=name=>blocks.filter(b=>ids[b.sdna]?.name===name&&b.kind!=='DNA1')
const group=tag=>new Map(blocks.filter(b=>b.kind===tag).map(b=>[named(b.b,'ID','name').slice(2),b]))
const objects=group('OB'),meshes=group('ME'),materials=group('MA')
const scene=blocks.find(b=>b.kind==='SC').b
const units=scene.subarray(at('Scene','unit'))
assert.equal(units.readFloatLE(at('UnitSettings','scale_length')),1)
assert.equal(units[at('UnitSettings','system')],1)
assert.equal(objects.size,317)
assert.equal(meshes.size,138)
assert.equal(materials.size,16)
for(const [k,name] of index.materials.entries()){
  assert.ok(materials.has('43_'+String(k).padStart(2,'0')+'_'+name),name)
}
const images=typed('PackedFile')
assert.equal(images.length,2)
for(const name of ['43_grip.png','43_tones.png']){
  const pixels=get(art+name)
  const packed=images.find(b=>b.b.readInt32LE(at('PackedFile','size'))===pixels.length)
  const data=map.get(point(packed.b,'PackedFile','data')).b
  assert.ok(data.subarray(0,pixels.length).equals(pixels),'内嵌图集不符 '+name)
}
for(const p of typed('FileSelectParams'))assert.equal(named(p.b,'FileSelectParams','dir'),'')
const transform=([x,y,z])=>[x,-z,y]
const gap=(a,b)=>Math.hypot(...a.map((d,j)=>d-b[j]))
function meshFields(mesh,id){
  const table={}
  for(const domain of ['vdata','ldata','pdata']){
    const data=mesh.b.subarray(at('Mesh',domain))
    const layers=map.get(point(data,'CustomData','layers'))
    assert.ok(layers,id+' 角属性')
    table[domain]={}
    for(let j=0;j<data.readInt32LE(at('CustomData','totlayer'));j++){
      const layer=layers.b.subarray(j*types.CustomDataLayer.length)
      const name=named(layer,'CustomDataLayer','name')
      table[domain][name]=map.get(point(layer,'CustomDataLayer','data'))?.b
    }
  }
  return table
}
const bin=fs.openSync(path.join(root,art,'43_models.bin'),'r')
let totalH=0,totalL=0,hooks=0,maxLoc=0,maxDir=0,corners=0,maxVertex=0,maxUV=0,maxWear=0,byFace=0
for(const item of expected){
  const key=item.id,m=index.models[key]
  const center=objects.get(key+'_安装心')
  assert.ok(center,key)
  for(const hook of m.hooks){
    const object=objects.get(key+'_'+hook.name)?.b
    assert.ok(object,key+hook.name)
    assert.equal(point(object,'Object','parent'),center.address)
    const loc=floats(object,'Object','loc')
    const [w,x,y,z]=floats(object,'Object','quat',4)
    const axis=[2*(x*z+w*y),2*(y*z-w*x),1-2*(x*x+y*y)]
    maxLoc=Math.max(maxLoc,gap(loc,transform(hook.p)))
    maxDir=Math.max(maxDir,gap(axis,transform(hook.axis)))
    hooks++
  }
  for(const level of ['H','L']){
    const id=key+'_'+level
    const object=objects.get(id).b,mesh=meshes.get(id)
    assert.equal(point(object,'Object','parent'),center.address)
    assert.equal(point(object,'Object','data'),mesh.address)
    assert.equal(gap(floats(object,'Object','loc'),[0,0,0]),0)
    assert.equal(gap(floats(object,'Object','rot'),[0,0,0]),0)
    assert.deepEqual(floats(object,'Object','size'),[1,1,1])
    const tri=mesh.b.readInt32LE(at('Mesh','totpoly'))
    const loop=mesh.b.readInt32LE(at('Mesh','totloop'))
    assert.equal(tri,m[level].t)
    assert.equal(tri,item[level]['面'])
    assert.equal(loop,tri*3)
    assert.equal(mesh.b.readInt32LE(at('Mesh','totvert')),item[level]['顶点'])
    const slots=mesh.b.readInt16LE(at('Mesh','totcol'))
    assert.equal(slots,item[level]['材质槽'])
    const entries=map.get(point(mesh.b,'Mesh','mat')).b
    const globalIDs=[]
    for(let s=0;s<slots;s++){
      const source=map.get(entries.readBigUInt64LE(s*8))
      assert.equal(source.kind,'MA')
      const title=named(source.b,'ID','name')
      assert.ok(title.startsWith('MA43_'))
      globalIDs.push(Number(title.slice(5,7)))
    }
    const table=meshFields(mesh,id)
    if(!corners&&process.argv.includes('--fields')){
      for(const d in table)console.log(d,Object.keys(table[d]))
    }
    const pos=table.vdata.position,vertex=table.ldata['.corner_vert']
    const uv=table.ldata['43_米制展开'],wear=table.ldata['43_磨耗']
    const byMaterial=table.pdata.material_index
    assert.equal(uv.length,loop*8)
    assert.equal(wear.length,loop*4)
    assert.equal(pos.length,item[level]['顶点']*12)
    assert.equal(vertex.length,loop*4)
    const info=m[level],start=info.n*40
    const part=Buffer.allocUnsafe(start+loop*4)
    assert.equal(fs.readSync(bin,part,0,part.length,info.offset),part.length)
    // 变长数据块可令后续位置流不再按四字节对齐，按小端逐项读取。
    const runtime=new Float32Array(part.buffer,part.byteOffset,info.n*10)
    for(let j=0;j<loop;j++){
      const v=vertex.readUInt32LE(j*4)*12
      const s=part.readUInt32LE(start+j*4)*10
      maxVertex=Math.max(maxVertex,Math.abs(pos.readFloatLE(v)-runtime[s]),Math.abs(pos.readFloatLE(v+4)+runtime[s+2]),Math.abs(pos.readFloatLE(v+8)-runtime[s+1]))
      maxUV=Math.max(maxUV,Math.abs(uv.readFloatLE(j*8)-runtime[s+6]),Math.abs(uv.readFloatLE(j*8+4)-Math.fround(1-runtime[s+7])))
      maxWear=Math.max(maxWear,Math.abs(wear.readFloatLE(j*4)-runtime[s+9]))
      if(j%3===0){
        const slot=byMaterial?byMaterial.readInt32LE(j/3*4):0
        if(globalIDs[slot]!==runtime[s+8])throw Error(id+' 面材质不符 '+(j/3))
        byFace++
      }
    }
    if(level==='H')totalH+=tri
    else totalL+=tri
    corners+=loop
  }
}
fs.closeSync(bin)
assert.ok(maxLoc<.00001&&maxDir<.0001&&hooks===110)
assert.ok(maxVertex<.000003&&maxUV<.000001&&maxWear<.000001&&byFace===totalH+totalL)
console.log('43 交件二进制只读核验  Blender 405 文件  数据块',blocks.length,'  米制 1  对象',objects.size)
console.log('43 安装心',expected.length,'  双档网格',meshes.size,'  H/L 面',totalH,totalL,'  材质',materials.size,'  UV 与磨耗角点',corners)
console.log('43 挂点',hooks,'  最大位置差米',maxLoc.toExponential(5),'  最大方向差',maxDir.toExponential(5))
console.log('43 运行网格逐角对照  最大位置差米',maxVertex.toExponential(5),'  最大 UV 差',maxUV,'  最大磨耗差',maxWear,'  逐面材质',byFace)
console.log('43 内嵌两图逐字节一致，安装关系、变换、网格、单位、材质与原回读记录一致。未启动原生应用。失败 0')
