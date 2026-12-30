"""独立核对冬装几何。无需 Blender，仅用标准库。原件与候选须与本轮摘要一致。"""
from pathlib import Path
import json, math, hashlib, datetime, sys, types, os, shutil, collections
sys.dont_write_bytecode=True
DROOT=Path(__file__).resolve().parent
WORK=DROOT/'hawthorn-1227'
STAGE=DROOT.parents[2]/'万味山海'/'R5'/'lighting'/'hawthorn-1227'
CAND=DROOT.parent/'C组表情候选'
sys.path.insert(0,str(CAND))
import 验证表情 as geometry

def read(p):return json.loads(p.read_text('utf8'))
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()

class V4(tuple):
 def __add__(self,b):return V4(x+y for x,y in zip(self,b))
 def __sub__(self,b):return V4(x-y for x,y in zip(self,b))
 def __mul__(self,t):return V4(x*t for x in self)
 __rmul__=__mul__
class MixedVector(geometry.Vector):
 def __new__(cls,v):
  if isinstance(v,(list,tuple)) and len(v)==4:return V4(v)
  return super().__new__(cls)

def prepare():
 meta=read(DROOT/'输入摘要.json')
 for path,digest in meta.items():assert hashlib.sha256((STAGE/path).read_bytes()).hexdigest()==digest
 sys.path.insert(0,str(STAGE/'atelier'))
 sys.modules['bpy']=types.ModuleType('bpy');vm=types.ModuleType('mathutils');vm.Vector=MixedVector;vm.Quaternion=geometry.Quaternion;vm.Euler=None;sys.modules['mathutils']=vm
 vm.Vector.lerp=lambda self,other,t:self+(other-self)*t;vm.Vector.__truediv__=lambda self,t:self*(1./t)
 b=types.ModuleType('mathutils.bvhtree');b.BVHTree=None;sys.modules['mathutils.bvhtree']=b
 import atelier,portrait,rigging,filigree,costume
 return atelier,portrait,rigging,filigree,costume

from math import tau,sin,cos,pi
planes=[(cos((k+.5)*tau/18),sin((k+.5)*tau/18)) for k in range(18)];ap=cos(pi/18)

def radius(t):return (1.29+(1.34-1.29)*(t+13)/23)*ap

def signed(p,n):return p[0]*n[0]+p[1]*n[1]-radius(p[2])
def gap(p):return max(signed(p,n) for n in planes)
def collision(poly,threshold):
 for n in planes:
  out=[];a=poly[-1];da=signed(a,n)-threshold
  for b in poly:
   db=signed(b,n)-threshold
   if (da<=0)!=(db<=0):
    t=da/(da-db);out.append(tuple(x+t*(y-x) for x,y in zip(a,b)))
   if db<=0:out.append(b)
   a=b;da=db
  if not out:return False
  poly=out
 return True

def localpoints(hand,atelier,costume):
 axis=costume.SHAFT;b=atelier.orth(axis,atelier.X);f=axis.cross(b)
 def local(p):
  q=atelier.V((p.x*100,-p.y*100,p.z*100))-costume.GRIP
  return (q.dot(b),q.dot(f),q.dot(axis))
 return [local(v) for v in hand.points]

def parts_of(i):
 if i<48:return 'glove'
 if i>=656:return 'thumb'
 return ('finger' if (i-48)%152<104 else 'cuff')+str((i-48)//152)

def inspect_hand(mods,detail=False):
 atelier,_,rigging,_,costume=mods;hand=atelier.Loom();costume.holding(hand,rigging.joints(True,1)[2]);pts=localpoints(hand,atelier,costume);assert min(p[2] for p in pts)>-13 and max(p[2] for p in pts)<10
 stats={}
 for key in sorted(set(map(parts_of,range(len(pts))))):
  indices=[i for i in range(len(pts)) if parts_of(i)==key];faces=[f for f in hand.faces if f[0] in indices];m=min(gap(pts[i]) for i in indices);bad=sum(gap(pts[i])<-.00001 for i in indices);n=0;crit=[]
  for f in faces:
   assert all(i in indices for i in f)
   poly=[pts[i] for i in f]
   if collision(poly,-.0001):n+=1;crit.append(f)
  if detail:
   print(key,len(indices),n,'min',round(m*10,3),'bad',bad,[(i,tuple(round(x,2) for x in pts[i]),round(gap(pts[i])*10,2)) for i in indices if gap(pts[i])<0][:5])
  stats[key]={'vertices':len(indices),'faces':len(faces),'intersecting_hulls':n,'inside':bad,'min_vertex_gap_mm':round(m*10,4)}
 return stats

mods=prepare()
atelier,_,rigging,_,costume=mods
base_holding,base_lance=costume.holding,costume.lance

def set_shape(s):
 env=dict(vars(costume));m=s[s.index('def holding'):s.index('def arms(')];exec(compile(m,'holding.py','exec'),env);costume.holding=env['holding']

def inspect_geometry(verbose=False):
 hand=atelier.Loom();costume.holding(hand,rigging.joints(True,1)[2]);pts=localpoints(hand,atelier,costume);stats=inspect_hand(mods,detail=verbose)
 for key in ('thumb','glove','finger0','finger1','finger2','finger3'):
  faces=[[pts[i] for i in f] for f in hand.faces if parts_of(f[0])==key]
  lo=-1.5;hi=.6
  for _ in range(15):
   mid=(lo+hi)/2
   if any(collision(poly,mid) for poly in faces):hi=mid
   else:lo=mid
  stats[key]['min_hull_gap_mm']=round(10*lo,4)
 return stats

def dot(a,b):return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def sub(a,b):return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def cut(a,b,tri):
 c,d,e=tri;w=sub(b,a);l=sub(d,c);m=sub(e,c);p=cross(w,m);det=dot(p,l)
 if abs(det)<1.e-9:return False
 t=sub(a,c);u=dot(t,p)/det
 if u<0 or u>1:return False
 q=cross(t,l);v=dot(w,q)/det
 return v>=0 and v+u<=1 and 1e-6<dot(m,q)/det<.999999

def triangles(faces,points):
 for face in faces:
  for j in range(1,len(face)-1):
   tri=(points[face[0]],points[face[j]],points[face[j+1]])
   yield (tri,tuple(min(axis) for axis in zip(*tri)),tuple(max(axis) for axis in zip(*tri)))
def overlap(a,b):
 n=0
 for t,lo,hi in a:
  for v,l,h in b:
   if hi[0]<l[0] or hi[1]<l[1] or hi[2]<l[2] or lo[0]>h[0] or lo[1]>h[1] or lo[2]>h[2]:continue
   if any(cut(t[j-1],t[j],v) or cut(v[j-1],v[j],t) for j in range(3)):n+=1
 return n

def measure_shape(s):
 set_shape(s);g=atelier.Loom();costume.holding(g,rigging.joints(True,1)[2]);pts=localpoints(g,atelier,costume);faces=collections.defaultdict(list)
 for f in g.faces:faces[parts_of(f[0])].append(f)
 parts={k:list(triangles(fs,pts)) for k,fs in faces.items()}
 prop=atelier.Loom();costume.lance(prop);q=localpoints(prop,atelier,costume)
 other=list(triangles([f for f in prop.faces if min(f)>=108 and min(q[i][2] for i in f)<6.5 and max(q[i][2] for i in f)>-7],q))
 interactions={k:overlap(parts['thumb'],v) for k,v in parts.items() if k!='thumb'}
 cavity={k:overlap(parts['glove'],v) for k,v in parts.items() if k.startswith('cuff')}
 touching={k:overlap(v,other) for k,v in parts.items()}
 return {'thumb':interactions,'stitch':cavity,'thread':touching}

def sample(text):
 env=dict(vars(costume))
 # Only the two authored functions that form the grip differ between these variants.
 exec(compile(text[text.index('def lance('):text.index('def dress(')],'lance.py','exec'),env)
 costume.lance=env['lance']
 seams=measure_shape(text)
 detail=inspect_geometry()
 held=atelier.Loom()
 shaft=atelier.Loom()
 costume.holding(held,rigging.joints(True,1)[2])
 costume.lance(shaft)
 assert all(b=='hand.L' for b in held.bindings) and all(b=='spear' for b in shaft.bindings)
 assert len(held.points)==773 and len(held.faces)==708
 return {'parts':detail,'near_accessories':seams['thread'],'thumb_vs_fingers':{k:v for k,v in seams['thumb'].items() if k.startswith('finger')},
         'thumb_to_glove':seams['thumb']['glove'],'cuffs_to_glove':seams['stitch'],
         'overlaps':sum(v['intersecting_hulls'] for v in detail.values()),'inside':sum(v['inside'] for v in detail.values()),
         'held_vertices':len(held.points),'held_faces':len(held.faces),'prop_vertices':len(shaft.points),'prop_faces':len(shaft.faces)}, (held,shaft)

def main():
 if not __debug__:raise RuntimeError('请保留断言')
 patch=read(DROOT/'握持摘要.json');key=patch['path']
 assert key=='atelier/costume.py' and patch['patch']==digest(DROOT/'冬装握持.patch')
 for k,value in read(DROOT/'输入摘要.json').items():
  expected=patch['candidate'] if k==key else value
  if k=='atelier/make.py':
   revision=read(DROOT/'简化摘要.json')
   assert revision['source']==value and revision['candidate']=='e0c593b9deb7160e1d3524ebd2f02cfd963a7e3af1f9f58ad8eccb6b4f1c689e' and revision['patch']==digest(DROOT/'保留手部简化.patch')=='8ee21a280771ad6cff93a8023c1534f2fe3a4f3554542855ee1a33afef496831'
   expected=revision['candidate']
  assert digest(STAGE/k)==value and digest(WORK/k)==expected
 a=(STAGE/key).read_text('utf8');b=(WORK/key).read_text('utf8')
 original,old=sample(a);adjusted,new=sample(b)
 intermediate,_=sample(b.replace('(5.6,2.21)','(4.5,3.31)'))
 for x,y in zip(old,new):
  assert x.faces==y.faces and x.bindings==y.bindings and x.surfaces==y.surfaces and x.colors==y.colors
 assert all((a-b).length<1.e-8 for a,b in zip(old[1].points[:108],new[1].points[:108]))
 assert original['overlaps']==31 and original['inside']==15
 assert adjusted['overlaps']==adjusted['inside']==0 and all(not v for v in adjusted['near_accessories'].values())
 assert all(not v for v in adjusted['thumb_vs_fingers'].values())
 assert all(v>0 for v in adjusted['cuffs_to_glove'].values()) and adjusted['thumb_to_glove']>0
 assert intermediate['near_accessories']['thumb']>0
 assert all(.2<p['min_hull_gap_mm']<1 for p in adjusted['parts'].values() if 'min_hull_gap_mm' in p)
 result={'time':datetime.datetime.now().astimezone().isoformat(timespec='seconds'),'source':patch['original'],'candidate':patch['candidate'],
         'original':original,'candidate_result':adjusted,'negative_restore_wrap':intermediate['near_accessories']['thumb'],
         'scope':'源件握持局部。以十八边形截面裁切面片，间隙按截面各边向外平移量估计，单位毫米。局部装饰和指间用三角形边面穿越计数，不含共面或完整内含。手套与指套和拇指根须保留接缝。本结果不含导出简化、完整动作或实拍。'}
 print('主杆交叠面',original['overlaps'],'→',adjusted['overlaps'],'内部顶点',original['inside'],'→',adjusted['inside'],'还原缠线反例',result['negative_restore_wrap'])
 print('几何间隙 mm',[(k,v.get('min_hull_gap_mm')) for k,v in adjusted['parts'].items() if 'min_hull_gap_mm' in v])
 disk=shutil.disk_usage(DROOT)
 assert DROOT.drive.upper()=='E:' and disk.free-max(disk.total*.15,50*2**30)>64*2**20
 t=DROOT/'握持数值复核.json';assert not t.is_symlink() and t.resolve().parent==DROOT
 t.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf8')

if __name__=='__main__':main()
