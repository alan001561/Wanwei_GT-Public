// 独立回读每档模型与地景，核对材质槽、旋转后边界、材质源通道和图集环边。
import {readFileSync,writeFileSync,existsSync} from 'node:fs'
import {strict as check} from 'node:assert'
import {inflateSync,crc32} from 'node:zlib'
import {createHash} from 'node:crypto'
import {stage,blob,decode,collision,transform} from './44_geometry.mjs'
import {len,sub} from '../workshop/44_carve.mjs'

const sha=b=>createHash('sha256').update(b).digest('hex')
const {land,catalog,tide}=stage()
const root=new URL('../../',import.meta.url)
const source=name=>readFileSync(new URL('sources/workshop/maps/44_'+name,root))
const channels=JSON.parse(source('fields.json'))
const fieldNames=channels.map(a=>a[0])
function png(data,width,n) {
  check.equal(data.subarray(0,8).toString('hex'),'89504e470d0a1a0a')
  let i=8,done=false,parts=[]
  while(i<data.length) {
    check.ok(!done)
    const l=data.readUInt32BE(i),tag=data.toString('ascii',i+4,i+8),b=data.subarray(i+8,i+8+l)
    check.equal(crc32(data.subarray(i+4,i+8+l)),data.readUInt32BE(i+8+l))
    if(tag==='IHDR') {
      check.equal(b.readUInt32BE(0),width);check.equal(b.readUInt32BE(4),width)
      check.deepEqual([...b.slice(8)],[8,n===4?6:2,0,0,0])
    } else if(tag==='IDAT')parts.push(b)
    else if(tag==='IEND')done=true
    else check.fail('未登记图像块 '+tag)
    i+=12+l
  }
  check.ok(done)
  const pixels=inflateSync(Buffer.concat(parts)),stride=1+width*n
  check.equal(pixels.length,stride*width)
  for(let i=0;i<width;i++)check.equal(pixels[i*stride],0)
  return pixels
}
function textureRead() {
  const data=blob('fields'),hashes=new Set()
  check.equal(channels.length,16)
  const atlas=[]
  let at=4
  for(const n of [3,4]){
    const bytes=data.readUInt32LE(at)
    at+=4;atlas.push(png(data.subarray(at,at+bytes),1088,n));at+=bytes
  }
  check.equal(at,data.length)
  let compared=0
  for(const [j,field] of fieldNames.entries()) {
    const maps=['base','rm','nrm'].map((kind,k)=>{
      const bytes=source(field+'_'+kind+'.png')
      hashes.add(sha(bytes))
      return png(bytes,256,k===1?4:3)
    })
    for(const [k,c] of [3,4].entries()){
      const h=atlas[k],b=maps[k]
      for(let y=0;y<272;y++){
        const sourceY=(y+248)%256,dy=Math.floor(j/4)*272+y
        for(let x=0;x<272;x++){
          const src=sourceY*(1+256*c)+1+((x+248)%256)*c
          const dst=dy*(1+1088*c)+1+((j%4)*272+x)*c
          for(let ch=0;ch<c;ch++)check.equal(h[dst+ch],b[src+ch])
          compared++
        }
      }
    }
    for(let y=0;y<256;y++)for(let x=0;x<256;x++){
      const q=y*1025+1+4*x,p=y*769+1+3*x
      for(let ch=0;ch<2;ch++)check.equal(maps[1][q+ch],maps[2][p+ch])
      check.equal(maps[1][q+3],Math.round(255*channels[j][5]))
      const normal=[0,1,2].map(k=>maps[2][p+k]/127.5-1)
      check.ok(Math.abs(len(normal)-1)<.009 && normal[2]>0)
    }
  }
  console.log('周期材质',channels.length,'组，源图 48 张，文件摘要去重',hashes.size,'图集含 8 像素环边逐像素一致',compared,'法线和金属度回读一致')
}
textureRead()
const records=[]
const total={vertices:0,forms:0,land:0,indices:0}
const models=new Set(),materials=new Set(),spans=new Map()
const floorMin=[Infinity,Infinity,Infinity],floorMax=[-Infinity,-Infinity,-Infinity]
function within(p,reason) {
  check.ok(p.every(Number.isFinite) && Math.abs(p[0])<=2048 && p[1]>=-452 && p[1]<132 && Math.abs(p[2])<=2048,reason)
  for(let i=0;i<3;i++){floorMin[i]=Math.min(floorMin[i],p[i]);floorMax[i]=Math.max(floorMax[i],p[i])}
}
function piece(key,b,rec,form) {
  const {xyz,normal,uv,color,count,indices}=decode(b,rec)
  const low=[Infinity,Infinity,Infinity],high=[-Infinity,-Infinity,-Infinity]
  const slots=new Set()
  const tolerance=form?2e-6:1.4e-4
  for(let i=0;i<count;i++) {
    for(let j=0;j<3;j++){
      const x=xyz[3*i+j]
      check.ok(Number.isFinite(x),key)
      low[j]=Math.min(low[j],x);high[j]=Math.max(high[j],x)
    }
    const k=3*i
    check.ok(Math.abs(Math.hypot(normal[k],normal[k+1],normal[k+2])-1)<.00002,key)
    check.ok(Number.isFinite(uv[2*i]) && Number.isFinite(uv[2*i+1]),key)
    const id=color[4*i+3]*15
    check.ok(id>=0 && id<=15 && Math.abs(id-Math.round(id))<1e-5,key)
    materials.add(fieldNames[Math.round(id)])
    slots.add(fieldNames[Math.round(id)])
    for(let j=0;j<3;j++)check.ok(color[i*4+j]>=0 && color[i*4+j]<=1,key)
  }
  for(let i=0;i<indices.length;i+=3){
    const a=indices[i],b=indices[i+1],c=indices[i+2]
    check.ok(a<count && b<count && c<count && a!==b && b!==c && a!==c,key)
    check.ok(color[4*a+3]===color[4*b+3] && color[4*b+3]===color[4*c+3],key+' 跨材质三角')
  }
  check.ok(len(sub(low,rec.min))<tolerance && len(sub(high,rec.max))<tolerance,key+' 包围异常')
  if(form)check.ok(sub(high,low).every(x=>x>.0001),key)
  else {within(low,key);within(high,key)}
  total.vertices+=count
  total.indices+=indices.length
  total[form?'forms':'land']+=indices.length/3
  return [...slots].sort()
}
const forms=blob('forms'), fine=blob('inlay'), ground=blob('ground'), edge=blob('tide')
const addRange=(buf,o,z)=>{
  if(!spans.has(buf))spans.set(buf,[])
  spans.get(buf).push([o,o+z])
}
const round=x=>+x.toFixed(6)
const masters=['44_pod','44_cake','44_casement']
for(const [key,row] of Object.entries(catalog)) {
  check.match(key,/^44_[a-z0-9_]+$/)
  check.ok(row.name && row.use && row.groups.length && row.materials.length && Object.keys(row.sockets).length,key)
  check.equal(row.lod.length,3)
  for(const str of row.materials)check.ok(fieldNames.includes(str.split('/')[0]) && /\/[a-f0-9]{6}$/.test(str),key)
  for(const [p,v] of Object.values(row.sockets)){
    check.ok(p.length===3 && p.every(Number.isFinite) && v.length===3 && Math.abs(len(v)-1)<.0001,key)
  }
  let previous=Infinity
  const levels=row.lod.map((r,i)=>{
    check.ok(r.triangles>0 && r.triangles<previous,key)
    previous=r.triangles
    const data=r.inlay?fine:forms
    const used=piece(key+'_'+i,data,r,true)
    addRange(data,r.offset,r.compressed)
    if(i===0) {
      check.deepEqual(used,[...new Set(row.materials.map(m=>m.split('/')[0]))].sort(),key)
      const hash=sha(data.subarray(r.offset,r.offset+r.compressed))
      check.ok(!models.has(hash),key)
      models.add(hash)
    }
    return {triangles:r.triangles,dimensions:sub(r.max,r.min).map(round),fields:used}
  })
  records.push({id:key,name:row.name,use:row.use,master:masters.includes(key)?'sources/masters/'+key+'.blend':null,
    source:row.lod[0].inlay?'sources/workshop/44_inlay.mjs':'sources/workshop/'+sourceFile(key),levels,
    materials:row.materials,sockets:row.sockets,placements:land.props.filter(x=>x.m===key).length})
}
function sourceFile(key) {
  for(const name of ['hero44.py','house44.py','table44.py','garden44.py']){
    const src=readFileSync(new URL('sources/workshop/'+name,root),'utf8')
    if(src.includes(`@model('${key}',`))return name
  }
  check.fail('没有对应的原始造型程序 '+key)
}
for(const c of land.chunks) {
  const data=c.tide?edge:ground
  piece(c.kind,data,c,false)
  check.equal(c.water,c.kind==='water')
  addRange(data,c.offset,c.compressed)
}
let walk=0,walls=0
for(const [i,c] of [...land.collision,tide.contact].entries()){
  const data=i===2?edge:ground
  const tri=collision(data,c)
  addRange(data,c[0],c[2])
  for(let j=0;j<tri.length;j+=3)within(tri.subarray(j,j+3),'物理界外')
  if(i===1)walls+=tri.length/9
  else walk+=tri.length/9
}
for(const [data,ranges] of spans){
  let offset=4
  for(const [a,b] of ranges.sort((a,b)=>a[0]-b[0])){check.equal(a,offset);offset=b}
  check.equal(offset,data.length)
}
for(const r of land.props) {
  check.ok(catalog[r.m] && r.s.length===3 && r.s.every(x=>x>0 && Number.isFinite(x)) && Number.isFinite(r.a))
  check.ok(r.col===undefined || Number.isInteger(r.col) && r.col>=0 && r.col<8)
  for(const {min,max} of catalog[r.m].lod)for(let mask=0;mask<8;mask++){
    const v=transform(r,min.map((x,k)=>mask&(1<<k)?max[k]:x))
    within(v,'旋转后包围越出 '+r.m+' '+r.p)
  }
}
for(const [p,d,a,key] of land.boxes) {
  check.ok(d.every(x=>x>0 && Number.isFinite(x)) && Number.isFinite(a),key)
  for(let mask=0;mask<8;mask++)within(transform({p,s:d,a},d.map((_,j)=>mask&(1<<j)?.5:-.5)),key)
}
check.equal(materials.size,channels.length)
check.equal(models.size,records.length)
check.ok(models.size>=36 && walk>=8000 && land.courts.length===8 && land.stories.length>=12)
const data=JSON.stringify({owner:'44_mirrorcourt',version:'44.1.0',units:'岛内米，X 东，Y 上，Z 南。单件初始位移与旋转为零，缩放为一。依次为近、中、远档。挂点依次为单件内坐标与方向。',
  origin:'本组参数造型与材质，无外取条目。各档简化、烘入顶点的材料色、重复摆放及三份母件不再另计。使用范围见同目录 44_rights.md。',
  textures:'sources/workshop/maps/44_fields.json',models:records},null,1)+'\n'
const list=new URL('licenses/44_assets.json',root)
if(process.argv.includes('--inventory')){
  check.ok(!existsSync(new URL('ready.json',root)))
  writeFileSync(list,data)
}else check.equal(readFileSync(list,'utf8')===data,true,'逐款材料与几何明细过期')
console.log('独立模型',models.size,'三档',models.size*3,'三角数',total.forms,'地景',land.chunks.length,'块，三角数',total.land)
console.log('合计顶点',total.vertices,'索引',total.indices,'法线、UV、材料、偏移、三档简化与包围均已回读')
console.log('陈设记录',land.props.length,'固定碰撞盒',land.boxes.length,'可行三角',walk,'立面及底面碰撞三角',walls)
console.log('可见及物理边界含接缝端点，岛内米',floorMin.map((x,i)=>x+land.start[i]),floorMax.map((x,i)=>x+land.start[i]))
console.log(process.argv.includes('--inventory')?'44_INVENTORY_WRITTEN':'44_AUDIT_PASS')
