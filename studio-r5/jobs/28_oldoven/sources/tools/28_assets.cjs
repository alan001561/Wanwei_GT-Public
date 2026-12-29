const fs=require('node:fs')
const path=require('node:path')
const crypto=require('node:crypto')
const a=require('node:assert/strict')
const home=path.resolve(__dirname,'../..')
const hash=b=>crypto.createHash('sha256').update(b).digest('hex')
const dir='project/districts/glass_deep/28_oldoven/'
function audit(root=home){
  const data=p=>fs.readFileSync(path.join(root,p))
  const text=p=>data(p).toString('utf8')
  const read=p=>JSON.parse(text(p))
  const groups=read('proof/run/28_run.json')
  a.equal(groups.tests.length,15)
  for(const row of groups.tests){
    a(row.success)
    a.equal(hash(data(row.log)),row.sha256)
  }
  const log=k=>text('proof/run/28_'+k+'.log')
  const init=JSON.parse(log('module').match(/初始实例网格 (\[.*\])/)[1])
  const placed=JSON.parse(log('structures').match(/实放使用网格 (\[.*\])/)[1])
  const sounds=JSON.parse(log('controls').match(/音频已赋流 (\[.*\])/)[1])
  const forms=read('sources/studio/28_forms.json')
  const clips=read('sources/studio/28_sound.json')
  const index=[],meshes=new Map(),unique=new Set(),pcm=new Set()
  let triangles=0
  for(const f of forms){
    const rel=dir+'forms/28_'+f.key+'.m28'
    const bytes=data(rel)
    a.equal(hash(bytes),f.sha256)
    a.equal(bytes.length,f.bytes)
    a.equal(bytes.toString('ascii',0,4),'OV28')
    const n=bytes.readUInt32LE(4),tri=bytes.readUInt32LE(8)/3
    a.equal(n,f.vertices)
    a.equal(tri,f.triangles)
    a.equal(bytes.length,12+56*n+12*tri)
    const geometry=hash(Buffer.concat([bytes.subarray(0,12+n*12),bytes.subarray(12+n*56)]))
    if(!meshes.has(geometry))meshes.set(geometry,f.key)
    a(init.includes(f.key)||placed.includes(f.key),'未有网格实例 '+f.key)
    index.push({key:f.key,title:f.title,category:f.group,path:rel,bytes:bytes.length,sha256:f.sha256,
      triangles:tri,geometry_sha256:geometry,geometry_primary:meshes.get(geometry),
      evidence:[init.includes(f.key)?'28_module':null,placed.includes(f.key)?'28_structures':null].filter(Boolean)})
    triangles+=tri
    unique.add(f.sha256)
  }
  for(const c of clips){
    const rel=dir+'sound/28_'+c.key+'.a28'
    const bytes=data(rel)
    a.equal(hash(bytes),c.sha256)
    a.equal(bytes.toString('ascii',0,4),'WA28')
    a.equal(bytes.readUInt32LE(4),24000)
    a.equal(bytes.readUInt32LE(8),c.frames)
    a.equal(bytes.length,16+c.frames*2)
    a.equal(Boolean(bytes.readUInt32LE(12)),c.loop)
    a(sounds.includes(c.key),'没有赋流记录 '+c.key)
    const signal=hash(bytes.subarray(16))
    pcm.add(signal)
    unique.add(c.sha256)
    index.push({key:c.key,title:c.title,category:c.loop?'循环':'单次',path:rel,bytes:bytes.length,sha256:c.sha256,
      pcm_sha256:signal,hz:24000,channels:1,frames:c.frames,evidence:['28_controls']})
  }
  a.equal(meshes.size,68)
  a.equal(pcm.size,18)
  a.equal(unique.size,87)
  a.equal(triangles,126454)
  const summary={contract:'GT-D1.0',owner:'28_oldoven',version:'5.1.0',
    authority:'本委托原创制作，适用边界见 28_来源与使用.md。清单不含第三方原件。',
    external_files_obtained:0,external_files_used:0,actor_files:0,embedded_fonts:0,
    authored_unique_files:unique.size,mesh_files:forms.length,mesh_triangles:triangles,unique_position_index:meshes.size,
    sound_files:clips.length,unique_pcm:pcm.size,initial_mesh_keys:init.length,
    combined_mesh_instances_by_key:new Set([...init,...placed]).size,assigned_audio:sounds.length,
    distinct_geometry_and_sound:meshes.size+pcm.size,formal_integration_confirmed:0,
    evidence_note:'初始及实放是引擎实例并集，声音是单声道赋流。未核真绘、设备出声和总装可体验数量。',items:index}
  return summary
}
module.exports={audit}
if(require.main===module) {
  const report=audit()
  if(process.argv.includes('--record'))fs.writeFileSync(path.join(home,'licenses/28_assets.json'),JSON.stringify(report,null,2)+'\n')
  console.log(`28 已核字节摘要的自制文件 ${report.authored_unique_files}，其中网格 ${report.mesh_files}，位置索引去重 ${report.unique_position_index}，独立 PCM ${report.unique_pcm}。`)
  console.log(`28 初态网格 ${report.initial_mesh_keys}，并集实例键 ${report.combined_mesh_instances_by_key}，声音赋流 ${report.assigned_audio}。`)
  console.log('28 共享基础几何',report.items.filter(i=>i.geometry_primary && i.geometry_primary!==i.key).map(i=>i.key+' → '+i.geometry_primary))
}
