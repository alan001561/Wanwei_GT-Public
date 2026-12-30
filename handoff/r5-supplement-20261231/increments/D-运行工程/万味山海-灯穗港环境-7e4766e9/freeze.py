from prepare import ROOT,PLAY,guard,check,digest,M
import os,json,struct,shutil
G=PLAY/'districts/glass_tide/modules'
guard(460*M)
for k in ['Copse','Canopy','Pine','Fir','Shrub','Boulder','Frond']:
 f=G/'03_streets/wharf'/(k+'.glb')
 with f.open('rb') as b:
  b.seek(12);l,t=struct.unpack('<II',b.read(8));obj=json.loads(b.read(l))
 for m in obj['meshes'][:3]:
  p=m['primitives'][0];a=obj['accessors'][p['attributes']['POSITION']]; print(k,m.get('name'),len(m['primitives']),sum(obj['accessors'][v['indices']]['count']//3 for v in m['primitives']),[round(x,2) for x in a['min']],[round(x,2) for x in a['max']])
for name in ['02_harbor/harbor_module.gd','02_harbor/terrain_profile.gd','02_harbor/tidal_stone.gdshader','03_streets/orchard.gd']:
 src=G/name;dst=ROOT/'farsource/districts/glass_tide/modules'/name;dst.parent.mkdir(exist_ok=True,parents=True)
 if not dst.exists():shutil.copyfile(src,dst)
 check(digest(src)==digest(dst),name)
for n in ['probe.gd','harbor.patch','launch.py','compare.py','verify.py','play.cmd']:
 dst=ROOT/'farsource'/n
 if not dst.exists():shutil.copyfile(ROOT/n,dst)
print('Near milestone frozen')