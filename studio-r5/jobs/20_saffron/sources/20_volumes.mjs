// 分卷本身就是运行资源。按固定字节切开，不再产生一个整包或磁盘上的重组副本。
import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {resolve} from 'node:path';
export const slab=1048576;
export const sha=data=>createHash('sha256').update(data).digest('hex');
const root=fileURLToPath(new URL('../project/districts/glass_deep/20_saffron/',import.meta.url));
function prefix(kind){
 if(!['mesh','sound'].includes(kind))throw Error('分卷类型越界');
 return `20_saffron_${kind}`;
}
const filename=(kind,i)=>prefix(kind)+(i===0?'':`_${String(i+1).padStart(2,'0')}`)+'.bin';
export function writeVolumes(base,kind,blocks){
 const all=Buffer.concat(blocks),parts=[];
 for(let start=0;start<all.length;start+=slab){
  const data=all.subarray(start,start+slab);
  const path=filename(kind,parts.length);
  writeFileSync(join(base,path),data);
  parts.push({path,offset:start,bytes:data.length,sha256:sha(data)});
 }
 const meta={stream:prefix(kind),span:slab,bytes:all.length,sha256:sha(all),parts};
 writeFileSync(join(base,`${prefix(kind)}_volumes.json`),JSON.stringify(meta,null,2)+'\n');
 if(!readVolumes(base,kind).equals(all))throw Error(kind+' 分卷回读与建模原字节不同');
}
export function readVolumes(base,kind){
 const meta=JSON.parse(readFileSync(join(base,`${prefix(kind)}_volumes.json`),'utf8'));
 if(meta.stream!==prefix(kind)||meta.span!==slab||meta.parts.length!==Math.ceil(meta.bytes/slab))throw Error(kind+' 卷表尺寸不符');
 const blocks=[];
 for(const [i,part] of meta.parts.entries()){
  if(part.path!==filename(kind,i)||part.offset!==i*slab)throw Error(kind+' 卷名或偏移错误 '+i);
  const data=readFileSync(join(base,part.path));
  if(data.length!==part.bytes||data.length!==Math.min(slab,meta.bytes-part.offset)||sha(data)!==part.sha256)throw Error('分卷校验未通过 '+part.path);
  blocks.push(data);
 }
 const all=Buffer.concat(blocks);
 if(all.length!==meta.bytes||sha(all)!==meta.sha256)throw Error(kind+' 重组字节或摘要不符');
 return all;
}
if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
 for(const kind of ['mesh','sound']){
  const data=readVolumes(root,kind);
  console.log(kind,'实卷',Math.ceil(data.length/slab),'重组字节',data.length,'SHA-256',sha(data));
 }
}
