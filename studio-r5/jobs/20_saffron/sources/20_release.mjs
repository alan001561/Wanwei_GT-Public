// 固定目录的只读校验器，亦用于本组唯一一次准备与落单。没有覆盖、清空、远程或发布功能。
import {readFileSync,writeFileSync,existsSync,readdirSync,lstatSync,realpathSync,mkdirSync,copyFileSync,constants,rmdirSync,statfsSync} from 'node:fs';
import {join,resolve,basename,dirname} from 'node:path';
import {fileURLToPath} from 'node:url';
import {freemem} from 'node:os';
import {readVolumes,sha} from './20_volumes.mjs';
const version='R5.20.1',owner='20_saffron',contract='GT-D1.0';
const entry='res://districts/glass_deep/20_saffron/module.tscn',demo='res://demo/20_saffron_demo.tscn';
const here=resolve(fileURLToPath(new URL('..',import.meta.url)));
const maker=basename(here)===owner&&existsSync(join(here,'R5_START.md'));
const dest=maker?join(here,'handoff',version):here;
const job=process.argv[2]??'--verify';
const manifest=join(dest,'ready.json');
const prefixes=['project','sources','licenses','proof'];
const previous='8c9b3736350f36b7d2e61f66dbbf4b087fc86d8de742bc4b7a3f92a64f249938';
const history=['R5_START.md','R5_IMPROVEMENT.md','R5_FLOWER_LAMP_PROMPT.md','R5_HANDOFF.md'];
const need=(flag,message)=>{if(!flag)throw Error(message)};
const text=file=>readFileSync(file,'utf8');
const json=file=>JSON.parse(text(file));
const fingerprint=file=>{const data=readFileSync(file);return{bytes:data.length,sha256:sha(data)}};
const sort=list=>list.sort((a,b)=>a.path<b.path?-1:a.path>b.path?1:0);
const identical=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
function safeName(path){
 need(typeof path==='string'&&prefixes.includes(path.split('/')[0])&&!path.includes('\\')&&
  path.split('/').every(s=>/^[A-Za-z0-9_][A-Za-z0-9_.-]*$/.test(s)),'清单路径无效 '+path);
 need(!/\.(sav|log|tmp|zip|uid|import|bak|env|pem|key|cfg|pck)$/i.test(path),'禁止交付 '+path);
}
function clean(path,bytes){
 if(/\.(bin|blend)$/.test(path))return;
 const raw=new TextDecoder('utf-8',{fatal:true}).decode(bytes);
 need(!/(?:^|[^a-zA-Z_])[a-zA-Z]:[\\/]|(?:^|\s)\/(?:home|Users|mnt|tmp)\/|\\{2}[^\\\s]+\\(?:users|home)\\/im.test(raw),path+' 含本机绝对路径');
 need(!/BEGIN [A-Z ]*PRIVATE KEY|(?:^|\s)(?:access_token|api_key|password)\s*=\s*\S+/im.test(raw),path+' 可能含私人凭据');
}
function scan(root,dirs=prefixes,source=false){
 const records=[];
 function each(folder){
  const abs=join(root,folder);
  need(!lstatSync(abs).isSymbolicLink(),folder+' 含替代路径');
  for(const d of readdirSync(abs,{withFileTypes:true})){
   const path=folder+'/'+d.name;
   if(source&&(d.name.startsWith('.')||/\.(uid|import|log|sav|tmp|bak)$/i.test(d.name)))continue;
   safeName(path);
   need(!d.isSymbolicLink(),path+' 含替代路径');
   if(d.isDirectory()){each(path);continue}
   const ok=folder.startsWith('project')?/\.(gd|gdshader|tscn|bin|json|godot)$/.test(path):
    folder.startsWith('sources')?/\.(md|mjs|py|ps1|blend|json)$/.test(path):/\.(md|txt|json)$/.test(path);
   need(d.isFile()&&ok,path+' 不是允许的本区交件类型');
   const data=readFileSync(join(root,path));
   clean(path,data);
   need(data.length>0,path+' 不可为空');
   records.push({path,bytes:data.length,sha256:sha(data)});
  }
 }
 for(const dir of dirs)each(dir);
 return sort(records);
}
function place(path,original){
 safeName(path);
 const target=join(dest,path);
 need(!existsSync(target),'固定文件已经存在，保留现场 '+path);
 mkdirSync(dirname(target),{recursive:true});
 need(realpathSync(dirname(target))===dirname(target),'目标父目录含连接 '+path);
 copyFileSync(original,target,constants.COPYFILE_EXCL);
 need(sha(readFileSync(original))===sha(readFileSync(target)),'复制回读不符 '+path);
}
function volumeReports(){
 const base='project/districts/glass_deep/20_saffron';
 return ['mesh','sound'].map(kind=>{
  const index=base+'/20_saffron_'+kind+'_volumes.json';
  const stream=readVolumes(join(dest,base),kind),meta=json(join(dest,index));
  return {index,count:meta.parts.length,bytes:stream.length,sha256:sha(stream)};
 });
}
function trials(){
 const spec=[
  ['guest','独立主场景直启','','独立试玩已就绪'],
  ['verify','入口、两关、异常注入和存退','','验证结束'],
  ['flower_lamp','母件实物、同帧到点和坏档','-FlowerLamp','花灯专项完成'],
  ['district','商道双向去重、门店、风干、换铺和驿记','-District','全区复核完成'],
  ['survey','空间、镜头及四种禁用绘制视口','-Survey','取景复核完成'],
  ['capture_guard','采证脚本解析及无窗口保护','-Survey','采证入口只读检查，未运行真绘'],
  ['exit','归灯实键退出首进程','-Restart','首进程归灯退出完成'],
  ['reenter','新进程双槽恢复','-Restart','新进程读回完成'],
  ['structure','解卷、逐面、接缝裁切和音频采样','20_audit.mjs','结构复核完成'],
  ['volumes','卷组及完整流摘要','20_volumes.mjs','sound 实卷 5'],
  ['credits','独立原件重算','20_credits.mjs','原件摘要复核通过']
 ];
 return spec.map(([id,name,option,match])=>{
  const proof=`proof/20_r5_${id}.txt`,data=text(join(dest,proof));
  const js=option.endsWith('.mjs');
  need(data.includes(match)&&!/(?:^|\n)\s*(?:ERROR:|SCRIPT ERROR:|WARNING:|FATAL:|未通过 ·)/.test(data),proof+' 缺完成证据');
  const item={id,name,scope:js?'本地只读数据':'Godot 独立无窗口',status:'passed',proof,
   command:js?'node sources/'+option:("& './sources/20_smoke.ps1' "+option).trim()};
  if(!js){
   need(data.includes('4.8.stable.official.6b1d9928d'),proof+' 引擎版本不符');
   const checks=data.match(/断言 (\d+)，失败 0|实际完成 (\d+) 项断言，失败 0/);
   if(!['guest','capture_guard'].includes(id)){
    need(checks,proof+' 缺断言结果');
    item.assertions=Number(checks[1]??checks[2]);
   }
  }
  if(id==='district'){
   const m=data.match(/末 16 米后 ([0-9.]+) 米。独立 XZ 米格最长弦保守复核 ([0-9.]+) 米/);
   need(m&&Number(m[2])>=6000&&data.includes('仅单向 0，缺失 0')&&data.includes('24 次实键选站'),proof+' 长路证据不足');
   item.unique_metres=Number(m[1]);item.lower_bound_metres=Number(m[2]);
  }
  return item;
 });
}
const pending=[
 '总控排期执行重型导入、Compatibility 真绘及真实设备检查，核对材质着色器、中文字体、明暗、远中近、角落遮挡和低配观感。',
 '宿主提供已获准角色、动作和骨骼后做脚底、脸部、衣摆、转身及反光接触对照。',
 'GPU 长行程复测、帧时间分位、显存及进程内存、设备触控、手柄与手机扬声器外放、循环听感。',
 '宿主双侧接缝集成、总装验收、正式收件和发布均未执行，由总控独占。'
];
function verify(){
 need(identical(readdirSync(dest).sort(),[...prefixes,'ready.json'].sort()),'固定目录顶层有额外文件或缺件');
 const doc=json(manifest);
 need(doc.version===version&&doc.owner===owner&&doc.contract===contract&&doc.entry===entry&&doc.depends_on.length===0,'交付归属或入口不符');
 need(existsSync(join(dest,'project',entry.slice(6)))&&existsSync(join(dest,'project',demo.slice(6))),'场景文件缺失');
 const actual=scan(dest);
 for(const item of doc.files)safeName(item.path);
 need(identical(doc.files,actual),'文件、大小或摘要不符');
 need(identical(doc.volumes,volumeReports())&&identical(doc.tests,trials()),'分卷或实测证据不一致');
 need(identical(doc.pending,pending)&&doc.accepted===false,'未验清单或收件状态异常');
 const sum=actual.reduce((a,f)=>a+f.bytes,0);
 need(sum===doc.bytes,'合计字节不符');
 console.log(version,'相对路径文件',actual.length,'有效字节',sum,'实卷',doc.volumes.map(q=>q.count).join('+'),'测试记录',doc.tests.length,'待验',doc.pending.length);
 console.log('ready.json 单独 SHA-256',sha(readFileSync(manifest)));
 console.log('20_saffron 清单逐文件回读通过，未包含清单自身。');
}
if(job==='--verify'){
 verify();
}else{
 need(maker&&['--prepare','--seal'].includes(job),'仅制作根可准备固定版。取回副本使用 --verify。');
 need(realpathSync(here)===here&&!existsSync(manifest),'交件已固定或路径异常，停止写入');
 need(sha(readFileSync(join(here,'R5_HANDOFF.md')).subarray(0,11980))===previous,'前序交接发生变化');
 const primary=scan(here,prefixes.slice(0,3),true);
 if(job==='--prepare'){
  const disk=statfsSync(here);
  need(disk.bsize*disk.bavail>=110*1024**3,'当前磁盘余量不足，保留制作源件');
  need(freemem()>1024**3&&primary.reduce((a,f)=>a+f.bytes,0)<16*1024**2,'资源不足或内容超出轻量范围');
  need(!existsSync(dest),'已有同版，保留断点');
  if(!existsSync(dirname(dest)))mkdirSync(dirname(dest));
  need(realpathSync(dirname(dest))===dirname(dest),'交付位置存在目录连接');
  mkdirSync(dest);
  for(const dir of prefixes)mkdirSync(join(dest,dir));
  for(const f of primary)place(f.path,join(here,f.path));
  need(identical(primary,scan(dest,prefixes.slice(0,3))),'主件准备回读不符');
  console.log('准备完毕',version,'主件',primary.length,'待固定目录复测与证明。未生成清单。');
 }else{
  need(realpathSync(dest)===dest,'交付目录发生变化');
  const trial=join(dest,'project','.20_saffron_tests');
  if(existsSync(trial)){
   need(realpathSync(trial)===trial&&readdirSync(trial).length===0,'测试槽未空或路径异常，保留断点');
   rmdirSync(trial);
  }
  need(identical(primary,scan(dest,prefixes.slice(0,3))),'固定版主件与制作版不符，保留断点');
  need(text(join(here,'R5_HANDOFF.md')).includes(version),'没有本版追加交接');
  const proof=scan(here,['proof'],true);
  for(const p of proof)place(p.path,join(here,p.path));
  for(const name of history)place('proof/history/'+name,join(here,name));
  const files=scan(dest);
  const tests=trials(),volumes=volumeReports();
  const result={contract,owner,version,entry,depends_on:[],demo,renderer:'gl_compatibility',engine:'4.8.stable.official.6b1d9928d',
   status:'独立区块与本组无窗口证据已备，待总控实机复验',accepted:false,files,bytes:files.reduce((a,b)=>a+b.bytes,0),
   volumes,tests,pending,rights:'licenses/20_assets.json',handoff:'proof/history/R5_HANDOFF.md'};
  const bytes=Buffer.from(JSON.stringify(result,null,2)+'\n');
  clean('ready.json',bytes);
  writeFileSync(manifest,bytes,{flag:'wx'});
  verify();
 }
}
