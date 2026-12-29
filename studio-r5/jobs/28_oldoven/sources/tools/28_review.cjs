// 只读。无参数核实无窗口坐标记录，指定总控的实拍目录时另核 PNG、机位和帧时原始记录。
const fs=require('node:fs')
const path=require('node:path')
const a=require('node:assert/strict')
const zlib=require('node:zlib')
const {owner,contract,version,digest}=require('./28_restore.cjs')
const home=path.resolve(__dirname,'../..')
const viewsWithTimes=new Set(['28_02_open','28_04_lite','28_22_table','28_24_roof','28_26_roof_lite'])
const sameView=[['01_arrive','02_open','03_night','04_lite'],['06_fold','07_fold_dusk'],['19_oven','20_baked'],
  ['21_table','22_table'],['24_roof','25_roof_night','26_roof_lite'],['27_face','28_face_night']]
const xyz=['eye','look','feet','up']
function local(root,file,limit=2097152){
  const parts=file.split('/')
  let current=root
  for(const part of parts){
    a(/^[A-Za-z0-9_.]+$/.test(part) && part!=='.' && part!=='..','目录名不合规')
    current=path.join(current,part)
    const stats=fs.lstatSync(current)
    a(!stats.isSymbolicLink(),'不跟随目录链接')
    if(stats.isFile())a(stats.size>0 && stats.size<=limit,'文件大小不合理 '+part)
    else a(stats.isDirectory())
  }
  return fs.readFileSync(current)
}
function projection(row,base,eps=.00065){
  for(const key of xyz){
    a(Array.isArray(row[key]) && row[key].length===3,row.key+' '+key+' 坐标格式')
    for(const [axis,num] of row[key].entries())a(Number.isFinite(num)&&Math.abs(num-base[key][axis])<=eps,row.key+' '+key+' 偏移')
  }
  a(Number.isFinite(row.fov) && Math.abs(row.fov-base.fov)<=.0002,row.key+' 视角不符')
}
function catalogue(text){
  const rows=text.split(/\r?\n/).filter(s=>s.startsWith('28 机位 ')).map(s=>JSON.parse(s.slice('28 机位 '.length)))
  a.equal(rows.length,38)
  const records=new Map()
  for(const row of rows){
    a(/^28_\d\d_[A-Za-z0-9_]+$/.test(row.key) && !records.has(row.key),'机位编号重复或无效')
    projection(row,row)
    a(row.fov>0 && row.fov<145 && Math.abs(Math.hypot(...row.up)-1)<.0002,'镜头参数异常')
    a(typeof row.actor_view==='boolean' && Number.isFinite(row.actor_yaw),'演员挂点或朝向缺失')
    a(Number.isInteger(row.phase) && row.phase>=0 && row.phase<=11,'工序不完整')
    records.set(row.key,row)
  }
  for(const group of sameView){
    const base=records.get('28_'+group[0])
    for(const key of group)projection(records.get('28_'+key),base)
  }
  a.equal(rows.filter(v=>v.actor_view).length,16)
  a.equal(rows.filter(v=>v.stage===9).length,8)
  a.deepEqual(rows.filter(v=>v.step).map(v=>v.step),[1,8,16])
  for(const k of viewsWithTimes)a(records.has(k))
  a(text.includes('28 无窗口机位 38') && text.includes('失败 0。仅投影'))
  return {contract,owner,version,mode:'headless',pixels_collected:false,views:rows}
}
function auditPositions(root=home){
  const raw=local(root,'proof/run/28_sight.log')
  const plan=JSON.parse(local(root,'proof/run/28_positions.json'))
  a.deepEqual(plan,catalogue(raw.toString('utf8')),'机位表与无窗口实测不一致')
  const run=JSON.parse(local(root,'proof/run/28_run.json'))
  a.equal(run.tests.find(t=>t.id==='28_sight').sha256,digest(raw))
  return plan.views
}
function png(bytes,dims){
  a.equal(bytes.subarray(0,8).toString('hex'),'89504e470d0a1a0a','视窗文件缺 PNG 标志')
  let index=8,count=0,data=0,ended=false
  while(index<bytes.length){
    a(!ended && index+12<=bytes.length && ++count<100000,'PNG 块布局不完整')
    const size=bytes.readUInt32BE(index),next=index+size+12
    const kind=bytes.toString('ascii',index+4,index+8)
    a(next<=bytes.length)
    a.equal(zlib.crc32(bytes.subarray(index+4,next-4)),bytes.readUInt32BE(next-4),'PNG 块 CRC 错误 '+kind)
    if(count===1){
      a(kind==='IHDR' && size===13)
      a.deepEqual([bytes.readUInt32BE(index+8),bytes.readUInt32BE(index+12)],dims)
      a(dims[0]>=320 && dims[1]>=180,'设备画面过小')
    } else a(kind!=='IHDR')
    if(kind==='IDAT')data+=size
    if(kind==='IEND'){a.equal(size,0);ended=true}
    index=next
  }
  a(ended && data>0,'视窗未写完')
}
function frames(csv,report){
  a.equal(digest(csv),report.csv_sha256,'帧时原始文件摘要不符')
  const rows=csv.toString('utf8').trimEnd().split(/\r?\n/)
  a.equal(rows.shift(),'frame,post_draw_us,reported_calls,reported_primitives')
  a.equal(rows.length,600)
  a.equal(report.count,600)
  const times=[],calls=[],triangles=[]
  rows.forEach((line,i)=>{
    a(/^\d+,\d+,\d+,\d+$/.test(line),'帧时字段格式异常')
    const [n,time,draw,tri]=line.split(',').map(Number)
    a(n===i && time>0 && Number.isSafeInteger(time),'帧号遗漏或间隔无效')
    times.push(time)
    calls.push(draw)
    triangles.push(tri)
  })
  times.sort((a,b)=>a-b)
  for(const q of [50,95,99,100])a(Math.abs(report['p'+q+'_ms']-times[6*q-1]/1000)<.00001,'帧时分位与原始记录不符')
  a.equal(report.max_calls,Math.max(...calls))
  a.equal(report.max_primitives,Math.max(...triangles))
  a(Math.abs(report.mean_ms-times.reduce((n,t)=>n+t,0)/600000)<.00001,'帧时均值与原始记录不符')
}
function device(name,plan){
  a(/^take_\d+_\d+$/.test(name),'只接受本副本 project/.28_review 下的 take_时间_进程号 目录名')
  const dir='project/.28_review/'+name+'/'
  const report=JSON.parse(local(home,dir+'28_review.json'))
  a.equal(report.contract,contract)
  a.equal(report.owner,owner)
  a.equal(report.version,version)
  a.equal(report.method,'gl_compatibility')
  a(typeof report.device==='string' && report.device.trim() && typeof report.engine==='string')
  const actor=report.actor_supplied,bench=report.benchmark
  a(typeof actor==='boolean' && typeof bench==='boolean' && !(actor&&bench))
  const expected=plan.filter(v=>!actor||v.actor_view)
  a.equal(report.views.length,expected.length,'机位数量不完整')
  let samples=0
  const hashes=new Map()
  for(const [i,row] of report.views.entries()){
    const base=expected[i]
    for(const k of ['key','name','stage','step','phase','night','low','hud','actor_view'])a.equal(row[k],base[k],base.key+' '+k+' 不符')
    a.equal(row.actor_attached,actor)
    projection(row,base)
    a(Number.isFinite(row.actor_yaw) && Math.abs(Math.sin((row.actor_yaw-base.actor_yaw)*.5))<.0002,base.key+' 挂点朝向')
    a.equal(row.file,base.key+(actor?'_actor':'_empty')+'.png')
    const content=local(home,dir+row.file,128*1024*1024)
    a.equal(digest(content),row.sha256,row.file+' 文件摘要不符')
    png(content,row.pixels)
    if(hashes.has(row.sha256))console.warn('28 需看片核实重复输出',hashes.get(row.sha256),row.key)
    hashes.set(row.sha256,row.key)
    if(bench && viewsWithTimes.has(row.key)){
      frames(local(home,dir+row.key+'_frame_us.csv'),row.post_draw)
      samples+=600
    }else a(!row.post_draw)
  }
  a.equal(samples,bench?3000:0)
  console.log('28 实拍目录结构与摘要已核',name,actor?'挂入参考演员':'空景',expected.length,'张，帧间隔',samples,'条。仍需人工逐张看片。')
  return report
}
function main(){
  const plan=auditPositions()
  const names=process.argv.slice(2)
  console.log('28 已核无窗口机位',plan.length,'个，挂点对照',plan.filter(v=>v.actor_view).length,'个。')
  if(!names.length){console.log('28 未指定设备采集目录，本次未读取任何真绘画面或 GPU 帧时。');return}
  a(names.length<=2,'可核一批，或依次指定空景及演员批次')
  const [plain,actor]=names.map(name=>device(name,plan))
  if(actor){
    a(!plain.actor_supplied && actor.actor_supplied,'依次提供空景及演员批次')
    a.equal(plain.engine,actor.engine,'引擎版本不同')
    a.equal(plain.device,actor.device,'两批采集设备不同')
    for(const row of actor.views){
      const ref=plain.views.find(v=>v.key===row.key)
      projection(row,ref)
      a.deepEqual(row.pixels,ref.pixels,row.key+' 分辨率不一致')
      if(row.sha256===ref.sha256)console.warn('28 空景和演员像素文件完全相同，需检查身位',row.key)
    }
    console.log('28 已逐一配对 16 个机位。头发、足底、窗沿、门楣和台阶接触需人工复核。')
  }
}
module.exports={catalogue,auditPositions}
if(require.main===module)main()
