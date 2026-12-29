// 顺序启动本组无窗口脚本。每项都检查实际引擎退出状态、标准错误和流程末尾标记。
const fs=require('node:fs')
const path=require('node:path')
const {spawnSync}=require('node:child_process')
const {createHash}=require('node:crypto')
const assert=require('node:assert/strict')
const {catalogue}=require('./28_review.cjs')
const home=path.resolve(__dirname,'../..')
const tests=[
  ['28_capture_check','错峰采集器只查语法',/Godot Engine v4\.8/,['--script','res://tests/28_capture.gd','--check-only']],
  ['28_boot','独立访客主场景',/28 独立主场景已就绪 · 访客 true，测试隔离 true.*无阻碍 true/,['--quit-after','16','--','--guest','--28-test']],
  ['28_forms','逐件读取网格',/28 无窗口读取 69 网格 \/ 126454 三角面/],
  ['28_module','区块实例与八室',/28 区块结构 · 失败 0/],
  ['28_strata','地形分段碰撞',/28 地形专项 · 失败 0/],
  ['28_structures','全部构件及两种楼梯',/28 建筑实放 28 种，断言 \d+，失败 0/],
  ['28_house_check','穿门上楼、转镜与回收',/28 两层通行 true，断言 \d+，问题 0/],
  ['28_risks','三坡换阶、连楼退路与异常档',/28 坡地与坏档 · 断言 \d+，失败 0/],
  ['28_story','谷车起步至带饼归门',/28 入口实走 .*实物交互 10 次，断言 \d+，问题 0/],
  ['28_reentry','自建全套器具与五次销毁重建',/28 自建全工序 · 重建 5 次.*失败 0/],
  ['28_visits','连续登堂、旧物与歇脚处',/28 全区寻访 · 断言 \d+，失败 0/],
  ['28_controls','输入事件和音频路由',/28 操作与分路 · 断言 \d+，失败 0/],
  ['28_sight','三十八个机位和空挂点的无窗口检查',/28 无窗口机位 38.*失败 0/],
  ['28_cpu','逻辑与内存采样',/28 无窗口逻辑采样 180，异常 0/],
  ['verify','九接口、四口往返、长短回路、分层和全流程',/28 总验 通过 · 断言 \d+，失败 0/]
]
function envFor(base){
  const env={...process.env}
  const work=path.join(base,'.lab')
  for(const [name,dir] of Object.entries({APPDATA:'user',LOCALAPPDATA:'local',TMP:'temp',TEMP:'temp'})){
    env[name]=path.join(work,dir)
    fs.mkdirSync(env[name],{recursive:true})
  }
  fs.mkdirSync(path.join(work,'logs'),{recursive:true})
  return env
}
function callGodot(base,exe,args) {
  const run=spawnSync(exe,args,{cwd:base,env:envFor(base),windowsHide:true,encoding:'utf8',timeout:120000,maxBuffer:4*1024*1024})
  if(run.error)throw new Error('引擎没有正常终止 '+(run.error.code||''))
  const lines=(run.stdout+run.stderr).replaceAll('\r\n','\n').replaceAll(base,'<28组根>').replaceAll(base.replaceAll('\\','/'),'<28组根>')
  assert(!/\b[A-Z]:[\\/](?:Users|Documents|Windows)[\\/]/i.test(lines),'控制台包含本机路径，证据未写入')
  if(run.status!==0 || /(?:SCRIPT ERROR|^ERROR:|^WARNING:|Parse Error|ObjectDB instances leaked|EXCEPTION)/mi.test(lines)){
    throw new Error('引擎异常，退出 '+run.status+'\n'+lines.slice(-2500))
  }
  return lines
}
function runOne(base,exe,test) {
  const [name,purpose,ok,params]=test
  const args=['--headless','--path','project','--log-file',path.join(base,'.lab/logs',name+'.log'),
    ...(params||['--script','res://tests/'+name+'.gd'])]
  const text=callGodot(base,exe,args)
  if(!ok.test(text))throw new Error(name+' 未见完整结束标识\n'+text.slice(-900))
  return {text,result:{id:name,description:purpose,success:true,log:'proof/run/'+name+'.log',
    sha256:createHash('sha256').update(text).digest('hex')}}
}
function main(){
  const exe=process.argv[2]
  assert(exe && fs.existsSync(exe),'请传入本机 Godot 控制台程序')
  const record=process.argv.includes('--record')
  const version=callGodot(home,exe,['--version']).trim()
  const target=record?path.join(home,'proof/run'):fs.mkdtempSync(path.join(home,'.lab/recheck-'))
  fs.mkdirSync(target,{recursive:true})
  const results=[]
  for(const test of tests) {
    const {text,result}=runOne(home,exe,test)
    fs.writeFileSync(path.join(target,test[0]+'.log'),text)
    if(test[0]==='28_sight')fs.writeFileSync(path.join(target,'28_positions.json'),JSON.stringify(catalogue(text),null,2)+'\n')
    results.push(result)
    console.log(test[0],test[1],'通过')
  }
  fs.writeFileSync(path.join(target,'28_run.json'),JSON.stringify({contract:'GT-D1.0',owner:'28_oldoven',
    engine:version,node:process.version,mode:'headless',date_utc:new Date().toISOString(),tests:results},null,2)+'\n')
  console.log('28 串行无窗口检查完成',results.length,'项，Godot',version)
}
module.exports={tests,callGodot,runOne}
if(require.main===module)main()
