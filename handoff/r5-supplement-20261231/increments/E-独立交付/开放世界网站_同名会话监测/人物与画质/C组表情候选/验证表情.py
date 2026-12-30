"""只在内存里复核五组面部曲面、逐顶点权重和闭眼位移。无模型导出或渲染。"""
from pathlib import Path
import json, math, sys, hashlib, types, collections, os, shutil, importlib.util, datetime
sys.dont_write_bytecode=True
ROOT=Path(__file__).resolve().parent
SRC=ROOT/'atelier';NAMES=['tangyuan','hetao','xueli','tuanzi','tangou']
PROJ=Path.home()/'Documents'/'ChatGPT'/'开放世界网站'/'.worktrees'/'gt-candidate'/'jobs'/'17_characters'

def require(expr,text):
 if not expr:raise AssertionError(text)

def origin_check():
 info=json.loads((ROOT/'输入与候选.json').read_text('utf-8'))
 for fname,d in info.items():
  require(hashlib.sha256((SRC/fname).read_bytes()).hexdigest()==d['candidate'],fname+' 候选已变')
  if d['base']:
   p=PROJ/fname if fname=='expressions.py' else PROJ/'c'/fname
   require(hashlib.sha256(p.read_bytes()).hexdigest()==d['base'],fname+' 源件已变，重新比对')

# 标准库的向量运算只用于本项目面部建模公式，不能代替引擎和 Blender。
class Vector:
 __slots__=('x','y','z')
 def __init__(self,xyz):self.x,self.y,self.z=xyz
 def __iter__(self):return iter((self.x,self.y,self.z))
 def __getitem__(self,i):return (self.x,self.y,self.z)[i]
 def __mul__(self,k):return Vector((self.x*k,self.y*k,self.z*k))
 __rmul__=__mul__
 def __add__(self,q):return Vector((self.x+q.x,self.y+q.y,self.z+q.z))
 def __sub__(self,q):return Vector((self.x-q.x,self.y-q.y,self.z-q.z))
 def __neg__(self):return self*(-1)
 def dot(self,q):return self.x*q.x+self.y*q.y+self.z*q.z
 def cross(self,q):return Vector((self.y*q.z-self.z*q.y,self.z*q.x-self.x*q.z,self.x*q.y-self.y*q.x))
 @property
 def length(self):return math.sqrt(self.dot(self))
 def normalized(self):return self*(1./self.length)
 def copy(self):return Vector(self)
class Quaternion:
 def __init__(self,f,t):self.f=f;self.t=t
 def __matmul__(self,a):
  f=self.f;t=self.t
  return a*math.cos(t)+f.cross(a)*math.sin(t)+f*(f.dot(a)*(1.-math.cos(t)))

def load():
 origin_check();sys.path.insert(0,str(SRC))
 if 'bpy' not in sys.modules:
  sys.modules['bpy']=types.ModuleType('bpy');vm=types.ModuleType('mathutils');vm.Vector=Vector;vm.Quaternion=Quaternion;sys.modules['mathutils']=vm
 import cast,facial_c,visage,loom
 oldspec=importlib.util.spec_from_file_location('old_c_face',PROJ/'c'/'visage.py');old=importlib.util.module_from_spec(oldspec);oldspec.loader.exec_module(old)
 return cast,facial_c,visage,loom,old

def check_bind(binding):
 b={binding:1.} if isinstance(binding,str) else binding
 require(1<=len(b)<=4 and abs(sum(b.values())-1.)<1e-5 and min(b.values())>=-1e-8 and all(math.isfinite(v) for v in b.values()),'权重无效')
 return b

def verify(name,mods):
 cast,f,visage,loom,old=mods;c=cast.cast(name);source=loom.Loom();old.face(source,c);candidate=loom.Loom();visage.face(candidate,c)
 require(len(source.points)==len(candidate.points) and source.faces==candidate.faces and source.colors==candidate.colors and source.surfaces==candidate.surfaces,'初始拓扑、顶点色或材质变化')
 require(all((a-b).length<1e-8 for a,b in zip(candidate.points,source.points)),'初始姿态改变')
 joints={}
 def add(k,a,b,parent):
  require((b-a).length>1e-6 and k not in joints and parent=='head','关节父子关系');joints[k]=tuple(a)
 f.add_bones(add,c);require(set(joints)==set(f.TRAVEL)|{'iris.L','iris.R','lipUp','lipDown'},'面部控制命名')
 cnt=collections.Counter();eye=collections.Counter();dif=0;count=0;maxerr=0.;masked=0
 for before,after in zip(source.bindings,candidate.bindings):
  b=check_bind(after);require(set(b)<=(set(joints)|{'head'}),'未声明的骨骼');maxerr=max(maxerr,abs(sum(round(w,5) for w in b.values())-1.))
  for k,w in b.items():
   if w>1e-6:cnt[k]+=1
  if isinstance(before,str) and before.startswith('blink.'):
   require(any(k in b for k in f.TRAVEL),'旧眼部区域未重新绑定');count+=1
   for k in ('iris.L','iris.R'):
    if k in b:require(k[-1]==before[-1],'左右眼串绑');eye[k]+=1
   if 'lidMask' in b:masked+=1
  if before!=after:dif+=1
 require(min(cnt[k] for k in joints)>0 and cnt['iris.L']==cnt['iris.R'] and cnt['iris.L']>100 and masked>0,'面部控制没有有效权重')
 require(maxerr<=.000021,'权重量化偏差过高')
 blink={}
 for label,duration in [('idle',96),('greet',60)]:
  seq=[f.amount(label,t,duration) for t in range(0,duration+1,2)];top=seq.index(max(seq));require(seq[0]==seq[-1]==0 and seq[top]==1 and seq.count(1)==1 and seq[:top]==sorted(seq[:top]) and seq[top:]==sorted(seq[top:],reverse=True),'眨眼曲线');blink[label]=2*top
 # 直接调取每人的真实眼睑边缘参数。闭合后，上下睑中心线应汇合且有适量前后层次。
 pairs=[];capture=f.closing
 def probe(mid,half,limits,depth,s,*args,**kw):
  regions=capture(mid,half,limits,depth,s,*args,**kw);pairs.append((mid,half,limits,depth,s,regions));return regions
 f.closing=probe
 try:visage.face(loom.Loom(),c)
 finally:f.closing=capture
 require(len(pairs)==2,'未正确采到两眼');maxgap=0.;mingap=1e9;occluded=0;total=0
 for mid,half,limits,depth,s,regions in pairs:
  for j in range(101):
   a=(2*j/100-1)*.999;x=(mid+a*half)*s;lo,hi=limits(a);result=[]
   for k,z in [('lower',lo),('upper',hi)]:
    d=depth(x,z)+.093+.88*max(0,1-a*a-((z-146.21)/2.6)**2)+.146
    b=check_bind(regions(k)(Vector((x,d,z))));dz=sum(f.TRAVEL[bone][2]*w for bone,w in b.items() if bone in f.TRAVEL);dd=sum(f.TRAVEL[bone][1]*w for bone,w in b.items() if bone in f.TRAVEL);result.append((z+dz,d+dd))
   maxgap=max(maxgap,abs(result[0][0]-result[1][0])*10*c.hz*c.scale);mingap=min(mingap,(result[1][1]-result[0][1])*10*c.hx*c.scale)
   for t in (0.,.25,.5,.75,1.):
    z=lo+(hi-lo)*t;d=depth(x,z)+.093+.88*max(0,1-a*a-((z-146.21)/2.6)**2);b=check_bind(regions('white')(Vector((x,d,z))));dd=sum(f.TRAVEL[bone][1]*w for bone,w in b.items() if bone in f.TRAVEL);occluded+=int(d+dd<depth(x,z));total+=1
 require(maxgap<.001 and mingap>0 and occluded==total,'全闭点眼睑或眼白遮盖不足')
 return {'id':name,'face_vertices':len(candidate.points),'modified_bindings':dif,'eye_region':count,'weights':dict(cnt),'blink_peak_frame':blink,'max_quantization_error':round(maxerr,8),'max_closed_lid_gap_mm':round(maxgap,8),'min_lid_depth_delta_mm':round(mingap,5),'occluded_white_samples':occluded,'white_samples':total,'lid_pairs':202}

def main():
 models=load();rows=[]
 for name in NAMES:
  result=verify(name,models);rows.append(result);print(name,result['face_vertices'],result['modified_bindings'],result['max_closed_lid_gap_mm'],result['occluded_white_samples'],result['min_lid_depth_delta_mm'])
 examples=0
 for b in [{'head':0.},{'head':1.1,'lipUp':-.1},{k:.2 for k in ['head','iris.R','iris.L','lipDown','lipUp']},{'head':float('nan')}]:
  try:check_bind(b)
  except AssertionError:examples+=1
 require(examples==4,'反例未能被拦截');disk=shutil.disk_usage(ROOT);require(ROOT.drive.upper()=='E:' and disk.free-max(50*2**30,disk.total*.15)>16*2**20,'E 盘保留空间不足')
 output=ROOT/'表情数值核验.json';tmp=output.with_suffix('.tmp');require(not tmp.exists() and not output.is_symlink(),'结果路径异常');tmp.write_text(json.dumps({'tested':datetime.datetime.now().astimezone().isoformat(timespec='seconds'),'mode':'标准库曲面与绑定数值复核','negative_cases':examples,'rows':rows},ensure_ascii=False,indent=2)+'\n',encoding='utf-8');os.replace(tmp,output);print('PASS',len(rows),sum(r['white_samples'] for r in rows),examples)
if __name__=='__main__':main()
