// 从母件的独立记录和各段原始 PCM 计算去重数。只在制作根显式写台账。
import {readFileSync,writeFileSync,existsSync} from 'node:fs';
import {join,basename} from 'node:path';
import {fileURLToPath} from 'node:url';
import {readVolumes,sha} from './20_volumes.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));
const directory='project/districts/glass_deep/20_saffron';
const base=join(root,directory);
const catalog=JSON.parse(readFileSync(join(base,'20_saffron_sound.json'),'utf8'));
const audio=readVolumes(base,'sound');
const botany=JSON.parse(readFileSync(join(root,'sources/mothers/20_botany.json'),'utf8'));
const originals=[];
for(const [id,item] of Object.entries(botany)){
 originals.push({id:'20_saffron_'+id,title:id==='crocus'?'番红花':'拢焰灯',kind:'网格母件',source:'sources/mothers/20_saffron.blend',record:'sources/mothers/20_botany.json',key:id,
  vertices:item.v.length,triangles:item.f.length,scope:'UTF-8 JSON.stringify 直接序列化该键的原始单件数据',sha256:sha(Buffer.from(JSON.stringify(item))),stream:directory+'/20_saffron_mesh_volumes.json'});
}
const names={market:'集场',water:'染泉',song:'共桌木弦',harvest:'采蕊',dry:'摊筛和收筛',mill:'研磨',blend:'缝囊',taste:'试味',trade:'换货',story:'走访',return:'归灯',cancel:'收手',foot:'脚步',ready:'收干铃',wind:'风廊',salt:'盐脉',post:'驿灯'};
for(const [key,q] of Object.entries(catalog)){
 const block=audio.subarray(q.offset,q.offset+q.size);
 if(!names[key]||block.length!==q.size)throw Error(key);
 originals.push({id:'20_saffron_'+key,title:names[key],kind:'合成声音',source:'sources/20_timbre.mjs',record:directory+'/20_saffron_sound.json',key,offset:q.offset,bytes:q.size,loop:q.loop,hz:q.hz,scope:'独立单声道 16 位小端 PCM',sha256:sha(block),stream:directory+'/20_saffron_sound_volumes.json'});
}
if(originals.length!==19||new Set(originals.map(a=>a.sha256)).size!==19)throw Error('原件数或摘要重复');
const doc={owner:'20_saffron',version:'R5.20.1',authorship:'本组委托制作',terms:'licenses/20_rights.md',
 counts:{local_meshes:2,local_pcm:17,independent_game_data_loaded:19,external_catalog_entries_reviewed:1,external_files_obtained:0,external_files_instantiated:0,verified_in_assembled_game:0},originals};
const target=join(root,'licenses/20_assets.json');
const text=JSON.stringify(doc,null,2)+'\n';
if(process.argv.includes('--write')){
 if(basename(root)!=='20_saffron'||!existsSync(join(root,'R5_START.md'))||existsSync(target))throw Error('只能在制作根新建本次台账');
 writeFileSync(target,text,{flag:'wx'});
}
if(readFileSync(target,'utf8')!==text)throw Error('台账与资产不符');
console.log('20_saffron 原件摘要复核通过。母件 2，原创 PCM 17，外部取得与实例化 0，正式总装确认 0。');
