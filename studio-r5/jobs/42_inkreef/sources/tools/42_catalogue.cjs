/* 逐件账目来自本组运行包、工作室目录和本轮独立引擎记录。只处理本组已知、定长的静态条目。 */
'use strict'
const fs=require('node:fs')
const path=require('node:path')
const zlib=require('node:zlib')
const assert=require('node:assert/strict')
const crypto=require('node:crypto')
const home=path.resolve(__dirname,'../..')
const sha=data=>crypto.createHash('sha256').update(data).digest('hex')
const file=rel=>fs.readFileSync(path.join(home,rel))
const asText=rel=>file(rel).toString('utf8').replace(/^\uFEFF/,'')
const asJSON=rel=>JSON.parse(asText(rel))
const district='project/districts/glass_deep/42_inkreef'

function atelier() {
  const catalog=asJSON('sources/atelier/42_catalog.json')
  const bytes=file(district+'/art/42_atelier.reef')
  const items=new Map()
  let ptr=0
  while(bytes.readUInt32LE(ptr)===0x04034b50) {
    assert.equal(bytes.readUInt16LE(ptr+6),0)
    const method=bytes.readUInt16LE(ptr+8)
    const size=bytes.readUInt32LE(ptr+18),full=bytes.readUInt32LE(ptr+22)
    const n=bytes.readUInt16LE(ptr+26),extra=bytes.readUInt16LE(ptr+28)
    const label=bytes.toString('ascii',ptr+30,ptr+30+n)
    assert(/^42_[a-zA-Z0-9_]+\.(bin|png|json)$/.test(label))
    assert(!items.has(label) && full<2*1024*1024 && [0,8].includes(method))
    ptr+=30+n+extra
    const data=method===0?bytes.subarray(ptr,ptr+size):zlib.inflateRawSync(bytes.subarray(ptr,ptr+size),{maxOutputLength:2097152})
    assert.equal(data.length,full)
    items.set(label,data)
    ptr+=size
  }
  assert.equal(bytes.readUInt32LE(ptr),0x02014b50)
  assert.equal(items.size,93)
  assert.deepEqual(JSON.parse(items.get('42_catalog.json')),catalog)
  const materials=[]
  for(const [name,mat] of Object.entries(catalog.materials)) {
    for(const [idx,key] of ['base','detail'].entries()) {
      const label=mat[key], raw=items.get(label)
      const rel='sources/atelier/42_maps/'+label
      assert.equal(sha(raw),mat.sha256[idx])
      assert(file(rel).equals(raw))
      assert.equal(raw.toString('ascii',1,4),'PNG')
      materials.push({id:name,kind:key,space:idx===0?'sRGB':'Non-Color',path:rel,width:raw.readUInt32BE(16),
        height:raw.readUInt32BE(20),bytes:raw.length,sha256:sha(raw),source:'sources/atelier/42_materials.py'})
    }
  }
  const unique=new Set(), models=[]
  const counts={shell:0,stone:0,fan:0,kelp:0,craft:0}
  for(const [id,m] of Object.entries(catalog.models)) {
    const family=['shell','stone','fan','kelp'].find(k=>id.startsWith(k))||'craft'
    counts[family]++
    const parts={}
    for(const lod of ['high','low']) {
      const record=m[lod],raw=items.get(record.file)
      const digest=sha(raw)
      assert.equal(digest,record.sha256)
      assert(!unique.has(digest))
      unique.add(digest)
      const needed=record.surfaces.reduce((n,s)=>n+44*s[1]+4*s[2],0)
      assert.equal(needed,raw.length)
      assert(record.surfaces.every(s=>catalog.materials[s[0]]))
      assert(Math.abs(record.min_xyz[1])<=.00001)
      assert(Object.keys(record.sockets).length>0)
      parts[lod]={entry:record.file,bytes:raw.length,sha256:digest,triangles:record.triangles,
        size_m:record.dimensions_m.map(x=>Math.round(x*100000)/100000),materials:record.surfaces.map(s=>s[0]),sockets:record.sockets}
    }
    assert(parts.high.triangles>parts.low.triangles)
    models.push({id,title:m.title,purpose:m.role,family,source:'sources/atelier/42_'+(family==='craft'?'craft':'littoral')+'.py',...parts})
  }
  assert.deepEqual(counts,{shell:8,stone:8,fan:8,kelp:1,craft:10})
  assert.equal(unique.size,70)
  assert.equal(new Set(materials.map(m=>m.sha256)).size,22)
  return {models,materials,counts,archive:{path:district+'/art/42_atelier.reef',bytes:bytes.length,sha256:sha(bytes),entries:items.size}}
}

function rows(log,prefix) {
  return asText('proof/42_final/'+log+'.txt').split(/\r?\n/).filter(t=>t.startsWith(prefix+'　')).map(t=>JSON.parse(t.slice(prefix.length+1)))
}
function ledger() {
  const result=atelier()
  const seen=rows('42_depart','42 庭访汇总')[0]
  assert.deepEqual(seen.errors,[])
  assert.deepEqual([...seen.models_seen].sort(),result.models.map(m=>m.id).sort())
  const kit=asText('proof/42_final/42_models.txt')
  assert(kit.includes('70 件次，唯一母件 35') && kit.includes('纹理 22') && kit.includes('异常 []'))
  const sounds=rows('42_audio','42 采样')
  const soundSummary=rows('42_audio','42 音频汇总')[0]
  assert.deepEqual(soundSummary.issues,[])
  assert.equal(sounds.length,16)
  assert.equal(new Set(sounds.map(entry=>entry.sha256)).size,16)
  const played=new Set(Object.keys(seen.cues))
  assert(sounds.filter(entry=>entry.id!=='gate').every(entry=>played.has(entry.id)))
  const proof=asJSON('proof/42_portable.json')
  assert.equal(sha(file('sources/atelier/42_editable.blend')),proof.sha256)
  const info={owner:'42_inkreef',contract:'GT-D1.1-N',author:'42_inkreef 本组原创制作',license:'licenses/42_rights.md',
    project_use:'本项目内编辑、组装、离线移交，随原委托约定。未授予公共素材库许可。',
    count_by_unique_source:{models:35,core:24,maps:22,audio:16,external_copied:0,confirmed_in_host:0},
    engine:{instantiated_model_keys:seen.models_seen,instantiated_mesh_variants:70,deployed_textures:22,pcm_decoded:16,local_life_audio_ids:[...played],visual_device_tested:false},
    editable:{path:'sources/atelier/42_editable.blend',sha256:proof.sha256,validation:'结构回读，待 Blender 再打开'},
    ...result,audio_source:district+'/42_score.gd',audio:sounds.map(s=>({id:s.id,title:s.title,sha256:s.sha256,samples:s.samples,bytes:s.samples*2,rate:s.rate,loop:s.loop}))}
  const output=path.join(home,'licenses','42_assets.json')
  if(process.argv.includes('--record42')) {
    assert.equal(path.basename(home),'42_inkreef')
    assert(!fs.existsSync(path.join(home,'ready.json')))
    fs.writeFileSync(output,JSON.stringify(info,null,2)+'\n',{flag:'wx'})
  } else assert.deepEqual(JSON.parse(fs.readFileSync(output,'utf8')),info)
  return info.count_by_unique_source
}
if(require.main===module) {
  const result=process.argv.includes('--source42')?atelier().counts:ledger()
  console.log('42 本组原作核验',JSON.stringify(result))
}
module.exports={atelier,ledger}
