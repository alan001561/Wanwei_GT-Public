from face_pack46 import *
from eye_depth_check import Face,geometry,records
from collections import Counter
import math,statistics as st

def open_layer(key):
 p=BASE/'双装核验'/'hawthorn-1227'/'studio'/'cast'/(key+'.glb')
 assert checksum(p)==read(ROOM/(key+'-局部动作.json'))['model']['model']
 with p.open('rb') as f,mmap.mmap(f.fileno(),0,access=mmap.ACCESS_READ) as source:
  g=gl.Binary(source);surface=Face();iris=[];glint=[];white=[];corners=[];colors=[];segments=[]
  for pr in g.doc['meshes'][0]['primitives']:
   name=g.doc['materials'][pr['material']]['name']
   if name not in ('06_PorcelainInk','08_IrisLight'):continue
   pts={};is_glint=name=='08_IrisLight'
   for i,((x,y,z),w) in enumerate(records(g,pr)):
    if 'lidMask' not in w:continue
    assert len(w)==2
    if 'head' in w:
     pts[i]=(x,y,z);continue
    label='iris.L' if x>0 else 'iris.R';assert label in w
    q=(x,y,z,w[label]);(glint if is_glint else iris).append(q)
   for tri in triangles(g,pr):
    if all(i in pts for i in tri):
     surf=[pts[i] for i in tri];surface.add(surf);white.append(surf)
  _,v,c=geometry(g)
  for group in [v,c]:
   for name,x,y,z,w,follow in group:
    if name!='white':colors.append([name,x,y,z,follow])
  assert len(iris)+len(glint)==len([i for i in v if i[0]!='white'])
  assert len(white)>1400
 return surface,colors,white

def compare(surface,samples,dx,dy,move):
 row={}
 for name,x,y,z,weight in samples:
  sign=1 if x>0 else -1;key=(name,sign);data=row.setdefault(key,[[],0,[]]);u,v,d=move(x,y,z,weight,dx,dy)
  try:distance=d-surface.depth(u,v)
  except ValueError:data[1]+=1;continue
  data[0].append(distance)
  if distance<-.01:data[2].append((x,y,z,weight,distance))
 return row

def baseline(x,y,z,w,dx,dy):return x+dx*w,y+dy*w,z

def test():
 assert ready();surface,pt,white=open_layer(KEYS[0]);print('点',len(pt),'三角面',len(white))
 for x,y in [(0,0),(1.9,-1.2),(1.9,0),(0,-1.2),(1.9,1.2)]:
  row=compare(surface,pt,x,y,baseline)
  for (name,k),(v,out,h) in sorted(row.items()):
   print(name,k,x,y,'齐',len(v),'越界',out,'低于眼白',len(h),'最深/最高',round(min(v),3),round(max(v),3), '均值',round(st.mean(v),4))
 print(now())
if __name__=='__main__':test()
