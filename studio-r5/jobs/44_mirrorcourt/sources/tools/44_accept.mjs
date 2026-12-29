// 离线独立回读。以发出的场景、物理实走日志、逐款源表相互核对。
import { readFileSync, lstatSync, readdirSync } from 'node:fs'
import { strict as check } from 'node:assert'
import { posix } from 'node:path'
import { pathToFileURL } from 'node:url'

const base = new URL('../../', import.meta.url)
const here = 'districts/glass_deep/44_mirrorcourt/'
const read = p => readFileSync(new URL(p, base), 'utf8')
const json = p => JSON.parse(read(p))
const truth = p => lstatSync(new URL(p, base)).isFile()
const project = p => read('project/'+p)
const note = p => read('proof/'+p)
const sets = {
  All:'seal floor tide inlay contact boundaries audit masters boot models verify map poses sound records exit read courts feast loops traverse',
  Smoke:'audit masters boot models verify'
}

export function suite(label,part) {
  check.match(label,/^44_[a-z0-9_]{1,50}$/)
  const report = json(`proof/${label}_suite.json`)
  check.equal(report.label, label)
  check.equal(report.part,part)
  check.equal(report.packaged,part==='Smoke')
  check.deepEqual(report.tests.map(t=>t.id),sets[part].split(' '))
  const logs={}
  for (const t of report.tests) {
    check.equal(t.log,`${label}_${t.id}.log`)
    const s = note(t.log)
    check.ok(t.ok===true && t.marker && s.includes(t.marker),t.log)
    check.doesNotMatch(s,/^\s*(?:SCRIPT ERROR|SHADER ERROR|ERROR|WARNING|FATAL)\b|^44 [^ \n]*失败\s|检查\s*\d+\s*项?\s*失败\s*[1-9]/im)
    logs[t.id]=s
  }
  check.match(logs.boot,/44_独立试玩已就绪\s+出生 \(4096\.0, -228\.0, -8192\.0\)/)
  check.match(logs.verify,/D43_44\.deck\[2\].*true/)
  check.match(logs.verify,/windows 缺字段.*原窗扇与席案恢复 true/)
  if(part==='Smoke'){
    check.equal((logs.masters.match(/待清空目录字段 0/g)||[]).length,3)
  }else{
    const snapshot=logs.courts.match(/完整归席快照 ([0-9a-f]{64})/)[1]
    check.ok(logs.courts.includes('44_FEAST_EXIT_REQUESTED'))
    check.ok(logs.feast.includes(`完整归席快照 ${snapshot}`))
    check.match(logs.courts,/摇杆事件与按键/)
    check.match(logs.feast,/八味 8\s+读物 13\s+开窗 8\s+夜雨 1\.0 \/ 1\.0/)
  }
  return {report,logs}
}

// 从两处入口分别遍历资源。区体不得反向依赖演示、测试或其他区。
function trace(entry,isModule) {
  const visited=new Set()
  function visit(path) {
    check.ok(!path.startsWith('/')&&!path.includes('..')&&!path.includes(':')&&!path.includes('\\'))
    check.ok(path.startsWith(here)||(!isModule&&path.startsWith('demo/')),path)
    if(visited.has(path))return
    check.ok(truth('project/'+path),path)
    visited.add(path)
    if(/\.(?:json|m44)$/.test(path))return
    const code=project(path)
    for(const match of code.matchAll(/(?:\bpath=|\b(?:preload|load)\(\s*)["']([^"']+)["']/g)){
      const name=match[1]
      visit(name.startsWith('res://')?name.slice(6):posix.join(posix.dirname(path),name))
    }
    if(path===here+'44_library.gd'){
      check.ok(code.includes(`"${'res://'+here}"`))
      for(const m of code.matchAll(/\bDIR\s*\+\s*"([a-z0-9_]+\.(?:json|m44))"/g))visit(here+'library/'+m[1])
    }
  }
  visit(entry)
  const lib=[...visited].filter(p=>p.startsWith(here+'library/'))
  check.equal(lib.length,9)
  check.deepEqual(lib.map(p=>posix.basename(p)).sort(),readdirSync(new URL('project/'+here+'library/',base)).sort())
  return visited
}

// 平面投影单调的折线不自交。跨干道线段先检查交叉，再求两线段间最近距离。
function near(p,a,b) {
  const x=b[0]-a[0],z=b[2]-a[2]
  const t=Math.min(1,Math.max(0,((p[0]-a[0])*x+(p[2]-a[2])*z)/(x*x+z*z)))
  return Math.hypot(p[0]-a[0]-x*t,p[2]-a[2]-z*t)
}
const side=(a,b,c)=>(b[0]-a[0])*(c[2]-a[2])-(c[0]-a[0])*(b[2]-a[2])
function gap(a,b,c,d) {
  if(side(a,b,c)*side(a,b,d)<0 && side(c,d,a)*side(c,d,b)<0)return 0
  return Math.min(near(a,c,d),near(b,c,d),near(c,a,b),near(d,a,b))
}
function roads(paths,log) {
  const done=[]
  let min=Infinity, comparisons=0, sum=0, horizontal=0
  check.equal(gap([0,0,0],[10,0,0],[2,0,0],[6,0,0]),0)
  check.equal(gap([0,0,0],[10,0,0],[1,1,-1],[1,1,1]),0)
  for(const [id,axis,sign] of [['D43_44',0,-1],['D44_45',0,1],['D39_44',2,-1]]){
    const points=paths[id], pairs=[]
    let len=0,plan=0
    for(let i=1;i<points.length;i++){
      const a=points[i-1],b=points[i]
      check.ok((b[axis]-a[axis])*sign>0,id+' 干道发生折返')
      const dx=b[0]-a[0],dy=b[1]-a[1],dz=b[2]-a[2]
      len+=Math.hypot(dx,dy,dz)
      plan+=Math.hypot(dx,dz)
      pairs.push([a,b])
      for(const [c,d] of done){
        min=Math.min(min,gap(a,b,c,d))
        comparisons++
      }
    }
    done.push(...pairs)
    const l=log.split(/\r?\n/).filter(s=>s.startsWith(id+' '))
    check.equal(l.length,2)
    check.match(l[0],/净高射线 20\s+.*不计去重/)
    const balance=l[1].match(/计入米 ([0-9.]+)\s+返程误差米 ([0-9.]+)/)
    const actual=Number(balance[1])
    check.ok(Number(balance[2])<=.012)
    check.ok(actual<=len+.01 && actual>=len-.012*pairs.length-.01,id+' 里程与实际路线不符')
    sum+=actual
    horizontal+=plan
    console.log(id,'向外单调段',pairs.length,'平面米',plan.toFixed(2),'三维折线米',len.toFixed(2),'实走计入米',actual.toFixed(2))
  }
  check.ok(min>12 && comparisons>0)
  const measured=Number(log.match(/连续往返 3\/3 .*仅三个独立干道正向去重米 ([0-9.]+)/)[1])
  check.ok(Math.abs(measured-sum)<=.021 && measured>=6000 && horizontal>=6000)
  console.log('跨干道线段对',comparisons,'最小平面距离米',min.toFixed(3),'局部重合及交叉反例已检出')
  console.log('去重实走米',measured.toFixed(2),'独立平面复算米',horizontal.toFixed(2),'不计联络、回程和通口附加段')
}
function accept() {
  const {report,logs}=suite('44_r5','All')
  check.doesNotMatch(project('project.godot'),/^\[autoload\]/m)
  check.match(project('project.godot'),/run\/main_scene="res:\/\/demo\/44_guest\.tscn"/)
  const area=trace(here+'module.tscn',true),demo=trace('demo/44_guest.tscn',false)
  check.ok(area.has(here+'44_court.gd')&&demo.has('demo/44_guest.gd')&&[...area].every(p=>demo.has(p)))
  console.log('两入口直接引用和递归依赖齐备，含各自入口，区体文件',area.size,'试玩文件',demo.size,'含九个原样运行数据文件')
  const route=json('project/'+here+'library/44_plan.json')
  const models=json('licenses/44_assets.json').models
  const expected=models.map(m=>m.id).sort()
  check.equal(models.length,61)
  for(const m of models) {
    check.equal(m.levels.length,3)
    check.ok(truth(m.source))
    if(m.master)check.ok(truth(m.master))
  }
  const from=s=>new Set(JSON.parse(s.match(/^44_实路造型 (\[.+\])$/m)[1]))
  const core=from(logs.courts),long=from(logs.traverse)
  const all=new Set([...core,...long])
  check.deepEqual([...all].sort(),expected)
  console.log('八园实例化',core.size,'长路实例化',long.size,'重合',core.size+long.size-all.size,'合并逐款去重',all.size,'与源件目录完全一致')
  roads(route.paths,logs.traverse)
  console.log('原串行记录',report.tests.length,'项均检出完成标记和独立输出，八味跨进程快照相同')
  console.log('44_ACCEPT_PASS')
}
if(process.argv[1]&&pathToFileURL(process.argv[1]).href===import.meta.url)accept()
