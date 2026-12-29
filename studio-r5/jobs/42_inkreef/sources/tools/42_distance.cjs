/* 二次计量完全基于无窗口实走的原始输出，不加载路线生成器。 */
'use strict'
const fs=require('node:fs')
const path=require('node:path')
const assert=require('node:assert/strict')
const crypto=require('node:crypto')
const home=path.resolve(__dirname,'../..')
const proof=path.join(home,'proof','42_final')
const sha=b=>crypto.createHash('sha256').update(b).digest('hex')
const dist=(a,b)=>Math.hypot(a[0]-b[0],a[1]-b[1],a[2]-b[2])
const legs=['ochre','quarry','wind','conch','ebb','ice']
const full=legs.concat(['salt','ink','wglass','eglass','bridge','wbluff','ebluff','wshelf','eshelf'])
function audit(source) {
  const text=source.toString('utf8')
  const raw=text.split(/\r?\n/)
  const rows=label=>raw.filter(s=>s.startsWith(label+'　')).map(s=>JSON.parse(s.slice(label.length+1)))
  const reports=rows('42 路网汇总'),points=rows('42 轨迹'),edges=rows('42 计程')
  assert.equal(reports.length,1)
  const report=reports[0]
  assert.deepEqual(report.errors,[])
  assert.equal(report.emergency_resets,0)
  assert.equal(report.max_air_ticks,0)
  assert(report.max_path_deviation_m<.75 && report.max_step_m<.235 && report.max_floor_delta_m<.135)
  assert(report.unique_m>6000 && report.unique_edges===edges.length)
  assert.equal(Object.keys(report.gates).length,3)
  for(const id of ['D41_42','D42_43','D37_42']) {
    const end=report.gates[id]
    assert(end.distance_to_gate_m>=10 && end.distance_to_gate_m<10.58)
    assert(end.open_margin_m>=.42 && end.open_margin_m<=.83 && end.spawn_error_m<.5)
    assert.equal(report.stations['end_'+id],1)
  }
  for(const k of full) assert(report.route_counts[k+'+']>0 && report.route_counts[k+'-']>0)
  for(const k of ['west_north_east','east_north_west','bridge_and_gallery','reverse_gallery']) assert.equal(report.route_counts[k],1)
  for(let i=0;i<points.length;i++) {
    const now=points[i],prev=points[i-1]
    assert(now.length===6 && now[2]>=-6144000 && now[2]<-2048000 && now[3]>=-680000 && now[3]<-96000 && now[4]>=-10240000 && now[4]<-6144000)
    if (prev) {
      const length=now[1]-prev[1]
      assert(length>=19998 && length<20242 && now[0]>prev[0])
      assert(dist(now.slice(2,5),prev.slice(2,5))<=length+4)
      assert(length<=(now[0]-prev[0])*report.max_step_m*1000+4)
    }
  }
  assert(report.actual_m*1000-points.at(-1)[1]<20242)
  const keys=new Set(),indexes=new Set(),metres=new Map(),totals={},counts={}
  let last=0, sum=0, separate=0
  function addCenter(p) {
    const cell=p.map(v=>Math.floor(v/1000))
    for (let x=cell[0]-1;x<=cell[0]+1;x++)
      for(let y=cell[1]-1;y<=cell[1]+1;y++)
        for(let z=cell[2]-1;z<=cell[2]+1;z++) {
          const list=metres.get(x+','+y+','+z)
          if(list && list.some(q=>dist(q,p)<1000.2)) return false
        }
    const key=cell.join(',')
    if(!metres.has(key)) metres.set(key,[])
    metres.get(key).push(p)
    return true
  }
  for(const edge of edges) {
    assert.equal(edge.length,12)
    const [name,i,lo,hi,mm,tick]=edge
    const road=name.slice(0,-1)
    const a=edge.slice(6,9),b=edge.slice(9,12)
    const key=[a.join(','),b.join(',')].sort().join('/')
    const id=road+'/'+i
    assert(full.includes(road) && !keys.has(key) && !indexes.has(id))
    keys.add(key)
    indexes.add(id)
    const len=dist(a,b)
    assert(tick>last && tick<=report.steps && hi<=len+3 && lo>=0 && mm<=hi-lo+1 && mm>=0)
    last=tick
    totals[road]=(totals[road]||0)+mm
    counts[road]=(counts[road]||0)+1
    sum+=mm
    // 两端额外舍弃 3 毫米，按 1.003 米步幅只取完整的 1 米。任意两段中点至少相隔一米。
    for(let t=503;t+503<=mm;t+=1003) {
      const mid=a.map((v,k)=>v+(b[k]-v)*(lo+t)/len)
      if(addCenter(mid)) separate++
    }
  }
  const metricDelta=Math.round(report.unique_m*1000)-sum
  assert(metricDelta>=0 && metricDelta<=edges.length)
  assert(separate>=6000)
  for(const id of full) {
    const route=report.roads.filter(r=>r.road.slice(0,-1)===id)
    assert.equal(route.reduce((n,r)=>n+r.edges,0),counts[id])
    assert.equal(route.filter(r=>r.new_m>0).length,1)
    assert(Math.abs(route.reduce((m,r)=>m+r.new_m,0)*1000-totals[id])<=counts[id]+1)
  }
  const direct=legs.reduce((length,id)=>length+totals[id],0)
  return {trace_sha256:sha(source),sample_count:points.length,step_count:report.steps,
    step_distance_m:report.actual_m,engine_unique_m:report.unique_m,
    unique_undirected_edges:keys.size,lower_bound_mm:sum,direct_six_legs_mm:direct,
    disjoint_whole_metres:separate,by_road_mm:totals,per_edge_floor_loss_mm:metricDelta,
    method:'每条实走边的非负投影取与实走量中的较小值，剔除接头，反向同键，逐边舍去不足毫米。再剔除不满整米的残段和中点过近的整米。'}
}

function inspect() {
  const result=audit(fs.readFileSync(path.join(proof,'42_trace.txt')))
  const dest=path.join(proof,'42_distance.json')
  if(process.argv.includes('--record42')) {
    assert.equal(path.basename(home),'42_inkreef')
    fs.writeFileSync(dest,JSON.stringify(result,null,2)+'\n',{flag:'wx'})
  }else assert.deepEqual(JSON.parse(fs.readFileSync(dest,'utf8')),result)
  return result
}
if(require.main===module) console.log(JSON.stringify(inspect(),null,2))
module.exports={audit,inspect}
