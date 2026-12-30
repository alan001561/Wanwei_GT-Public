"""仅检查本项目导出的 GLB。逐个读取，静态数据和游戏实测分开。"""
from pathlib import Path
import struct, json, math, hashlib, collections, mmap, datetime, os, sys, shutil
ROOT=Path(__file__).resolve().parent
PROJ=Path.home()/'Documents'/'ChatGPT'/'开放世界网站'/'.worktrees'/'gt-candidate'
CENTRE=Path(r'E:\AI总控中心')
R5=CENTRE/'项目'/'独立交付'/'万味山海'/'R5'
FOLDERS={'开发源件':PROJ/'jobs'/'17_characters','旧组装':PROJ/'play'/'voyage','R5 交付副本':R5/'release-84dbbd3'/'ship'/'play'/'voyage','写实版副本':CENTRE/'项目'/'画质实验'/'万味山海-写实版'/'play'/'voyage'}
ACTORS='油条 烤红薯 锅盔烧饼 粽叶粽 绿豆糕 桃花酥 红糖糍粑 桂花糕 芝麻汤圆 红枣核桃 冰糖雪梨 抹茶团子 桂花糖藕 糖葫芦冬装 糖葫芦双髻红裙'.split()
KEYS='youtiao hongshu guokui zongzi lvdou taohua ciba guihua tangyuan hetao xueli tuanzi tangou tanghulu_winter tanghulu_spring'.split()
BATCH='aaaabbbbcccccdd';FACE=('lidRise','lidFall','lidDepth','lidMask','iris.L','iris.R','lipUp','lipDown');EYE=('blink.L','blink.R');CORE=('head','neck','chest','spine')
def require(cond,msg):
 if not cond:raise ValueError(msg)
def getpath(index,version):
 root=FOLDERS[version];p=root/BATCH[index]/'models' if version=='开发源件' else root/'characters'
 return p/(KEYS[index]+'.glb')
def surface(keys):
 s=set(keys)
 if set(FACE)<=s:return '眼睑、虹膜、唇部'
 if set(FACE[:4])<=s:return '四骨眼睑'
 if set(EYE)<=s:return '双侧眨眼'
 return '无上述专骨'
class Binary:
 def __init__(self,data):
  self.data=data
  require(len(data)>28,'文件截断');magic,v,length,s,tag=struct.unpack_from('<4sIII4s',data,0)
  require(magic==b'glTF' and v==2 and length==len(data) and tag==b'JSON' and 0<s<len(data)-27,'GLB 文件头')
  self.doc=json.loads(data[20:20+s]);self.off=28+s;self.length,kind=struct.unpack_from('<I4s',data,20+s)
  require(kind==b'BIN\0' and self.off+self.length==length,'二进制段边界')
  require(len(self.doc['buffers'])==1 and 'uri' not in self.doc['buffers'][0] and self.doc['buffers'][0]['byteLength']<=self.length,'外部资源或缓冲区越界')
 def fetch(self,k):
  a=self.doc['accessors'][k];view=self.doc['bufferViews'][a['bufferView']];require('sparse' not in a and not a.get('normalized') and view['buffer']==0,'不支持的访问格式')
  dim={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];fmt=struct.Struct('<'+str(dim)+{5121:'B',5123:'H',5125:'I',5126:'f'}[a['componentType']]);step=view.get('byteStride',fmt.size);length=a['count'];offset=a.get('byteOffset',0);base=view.get('byteOffset',0)
  require(step>=fmt.size and offset>=0 and length>0 and base>=0 and offset+step*(length-1)+fmt.size<=view['byteLength'] and base+view['byteLength']<=self.doc['buffers'][0]['byteLength'],'访问器越界')
  start=self.off+base+offset
  if step==fmt.size:return fmt.iter_unpack(self.data[start:start+step*length])
  return (fmt.unpack_from(self.data,start+j*step) for j in range(length))
 def check(self,deep=True):
  m=self.doc;nodes=m['nodes'];require(len(m['skins'])==1,'蒙皮数量');skin=m['skins'][0];bones=[nodes[i]['name'] for i in skin['joints']];require(len(set(bones))==len(bones) and set(CORE)<=set(bones),'核心骨架缺失或重名');require(m['accessors'][skin['inverseBindMatrices']]['count']==len(bones),'绑定矩阵数量')
  actor,=[n for n in nodes if 'mesh' in n];require(actor.get('skin')==0,'模型未蒙皮');prims=m['meshes'][actor['mesh']]['primitives'];names=[a['name'] for a in m['animations']];require(len(names)==len(set(names)) and 'greet' in names and bool({'idle','idle-loop'}&set(names)),'缺动作')
  result={'joints':len(bones),'face':surface(bones),'bones':[s for s in FACE+EYE if s in bones],'actions':names,'triangles':0,'vertices':0,'materials':len(m['materials']),'minimum':None,'maximum':None,'primitives':len(prims),'has_color':True}
  active=[0]*len(bones);error=0.
  for part in prims:
   attrs=part['attributes'];a=m['accessors'];pos=a[attrs['POSITION']];np=pos['count'];require(part.get('mode',4)==4 and a[part['indices']]['count']%3==0 and 0<=part['material']<len(m['materials']),'三角形或材质')
   require({'NORMAL','JOINTS_0','WEIGHTS_0'}<=attrs.keys() and all(a[k]['count']==np for k in attrs.values()) and 'WEIGHTS_1' not in attrs,'顶点属性数量或蒙皮格式');result['has_color']&='COLOR_0' in attrs
   result['vertices']+=np;result['triangles']+=a[part['indices']]['count']//3;result['minimum']=min(float('inf') if result['minimum'] is None else result['minimum'],pos['min'][1]);result['maximum']=max(-float('inf') if result['maximum'] is None else result['maximum'],pos['max'][1]);
   if not deep:continue
   for js,ws in zip(self.fetch(attrs['JOINTS_0']),self.fetch(attrs['WEIGHTS_0']),strict=True):
    total=sum(ws);delta=abs(total-1.);require(delta<1e-4 and min(ws)>=0 and max(js)<len(bones),'蒙皮权重或关节索引异常');error=max(error,delta)
    for j,w in zip(js,ws):
     if w>1e-6:active[j]+=1
   require(max(self.fetch(part['indices']))[0]<np,'三角面索引越界')
  if deep:
   result['affected']={k:active[i] for i,k in enumerate(bones) if k in FACE+EYE};result['max_weight_error']=error;result['clips']={}
   for clip in m['animations']:
    changes=set();start=1e30;end=-1e30;has=set();seen=set()
    for c in clip['channels']:
     n=nodes[c['target']['node']]['name'];path=c['target']['path'];key=(n,path);require(key not in seen,'重复动作通道');seen.add(key);s=clip['samplers'][c['sampler']];times=[x for x, in self.fetch(s['input'])];results=list(self.fetch(s['output']));require(len(times)==len(results) and all(math.isfinite(x) for x in times) and all(a<b for a,b in zip(times,times[1:])),'关键帧时间异常');require(all(all(math.isfinite(x) for x in v) for v in results),'动作数值非法');start=min(start,times[0]);end=max(end,times[-1]);has.add(n)
     if n in FACE+EYE and any(any(abs(x-y)>1e-6 for x,y in zip(v,results[0])) for v in results[1:]):changes.add(n)
    result['clips'][clip['name']]={'length':round(end-start,5),'moving_face':sorted(changes)}
  return result

def inspect_path(p,deep=True):
 with p.open('rb') as f,mmap.mmap(f.fileno(),0,access=mmap.ACCESS_READ) as data:
  r=Binary(data).check(deep);r['bytes']=len(data);r['sha256']=hashlib.sha256(data).hexdigest() if deep else None;return r

def safe_save(name,data):
 disk=shutil.disk_usage(ROOT);require(ROOT.is_relative_to(CENTRE/'项目'/'独立交付'/'开放世界网站_同名会话监测') and disk.free-max(disk.total*.15,50*2**30)>16*2**20,'只允许项目 E 盘，且需保留空间');p=ROOT/name;temp=ROOT/(name+'.'+str(os.getpid())+'.tmp');require(p.resolve().parent==ROOT and not temp.exists(),'路径异常');temp.write_text(data,encoding='utf-8',newline='\n');os.replace(temp,p)

def main():
 runs={};now=datetime.datetime.now().astimezone().isoformat(timespec='seconds')
 for i,key in enumerate(KEYS):
  runs[key]={};
  for ver in FOLDERS:
   p=getpath(i,ver);r=inspect_path(p,ver=='开发源件');runs[key][ver]=r
 scripts={version:(root/'attention.gd').exists() for version,root in FOLDERS.items()};scripts['开发源件']=(PROJ/'jobs'/'01_assembly'/'project'/'voyage'/'attention.gd').exists()
 overview={'time':now,'models':runs,'attention':scripts};safe_save('模型核验.json',json.dumps(overview,ensure_ascii=False,indent=2)+'\n')
 summary=['# 万味山海 · 人物模型核验','',now+' 本机时间。仅据本机模型和脚本判断，未以本报告代替实际画面、冷导入和游戏验收。','', '## 版本差异','', '| 样本 | 数量 | 具有完整眼睑、虹膜和唇骨 | 双侧眨眼骨 | 仅四眼睑骨 | 不含这些专用骨 | 有独立追视脚本 |','| --- | --- | --- | --- | --- | --- | --- |']
 for v in FOLDERS:
  counts=collections.Counter(row[v]['face'] for row in runs.values());print(v,dict(counts),'追视脚本',scripts[v]);summary.append('| '+v+' | 15 | '+' | '.join(str(counts[k]) for k in ['眼睑、虹膜、唇部','双侧眨眼','四骨眼睑','无上述专骨'])+' | '+('有' if scripts[v] else '未见')+' |')
 summary+=['','模型专骨表示具备相应控制接口。未见专骨并不排除其他动画方案。旧组装及两个交付样本只查模型结构，逐顶点检查限于开发源件。','', '## 开发源件逐套结果','','| 造型 | 骨骼 | 材质 | 三角面 | 网格局部最低点 mm | 虹膜受影响顶点 左 / 右 | 唇部受影响顶点 上 / 下 | 两动作均有变化的面部控制 |','| --- | --- | --- | --- | --- | --- | --- | --- |']
 for key,label in zip(KEYS,ACTORS):
  r=runs[key]['开发源件'];a=r['affected'];moving=sorted(set.intersection(*(set(c['moving_face']) for c in r['clips'].values())))
  def pair(x,y):return str(a[x])+' / '+str(a[y]) if x in a and y in a else '—'
  summary+=[f"| {label} | {r['joints']} | {r['materials']} | {r['triangles']:,} | {r['minimum']*1000:.3f} | {pair('iris.L','iris.R')} | {pair('lipUp','lipDown')} | {', '.join(moving) or '未见'} |"]
 summary+=['', '受影响顶点以导出网格每个图元的顶点条目计数，权重大于百万分之一，可能含接缝处的重复顶点。动作统计检查烘焙通道，游戏运行时还会另外施加追视和口型。最低点是局部坐标包围盒信息，无法说明动态落脚。','', '## 复核方法','', '从 `gt-candidate/jobs/17_characters` 逐组读取开发源件，另对照 `gt-candidate/play`、`release-84dbbd3/ship/play` 和写实版副本。检查模型结构、必需骨架、动作名、关节索引、权重、顶点色属性、索引范围和动作采样。`idle-loop` 的引擎重命名及循环效果另验。','', '在本目录运行 `python -I -B -X utf8 核对角色.py`。详细证据见[逐件数据](模型核验.json)。不要把候选源件等同于已发布的游戏内容。','']
 safe_save('人物模型核验.md','\n'.join(summary));print('深检',len(runs),'最大权重偏差',max(v['开发源件']['max_weight_error'] for v in runs.values()))
if __name__=='__main__':main()
