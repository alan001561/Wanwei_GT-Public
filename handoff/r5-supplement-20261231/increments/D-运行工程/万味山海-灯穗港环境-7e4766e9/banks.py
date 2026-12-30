from prepare import ROOT,PLAY,guard,M,mem
import array,os,math
from functools import lru_cache
@lru_cache(maxsize=22)
def tile(x,z):
 p=PLAY/('tiles/x%03d_z%03d/height_mm.i32'%(x+64,z+64))
 return array.array('i',p.read_bytes()) if p.exists() else None
def height(x,z):
 t=tile(x//256,z//256);return t[(x%256)+257*(z%256)]*.001 if t else -14.
if __name__=='__main__':
 guard(512*M);print(mem())
 print('x/z',*(f'{z:4d}' for z in range(-320,401,40)))
 for x in range(-860,-99,40):
  print(f'{x:4d}',*(f'{height(x,z):4.1f}' if height(x,z)>0. else '   ~' for z in range(-320,401,40)))
 for x in [-105,-118,-133,-142,-164,-175,-190,-219,-260,-310,-375,-430,-470,-556,-610,-668,-730]:
  banks=[]
  for ofs in [-1,1]:
   bank=next((z for z in range(round(64+min(0,x+192)*.25),ofs*390,ofs) if height(x,z)>0.65),None); banks.append(bank)
  print('bank',x,banks)