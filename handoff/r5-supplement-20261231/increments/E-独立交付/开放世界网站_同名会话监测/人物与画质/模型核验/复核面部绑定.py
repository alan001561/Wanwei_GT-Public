"""第 15 组独立复验。读取源件，复核表情控制、通道、顶点色和已知零权重反例。"""
from pathlib import Path
import sys, mmap, json, struct, hashlib, collections, os, datetime
sys.path.insert(0,str(Path(__file__).resolve().parent))
import 核对角色 as gl

def colors(p,g):
 attr=p['attributes']['COLOR_0'];a=g.doc['accessors'][attr];v=g.doc['bufferViews'][a['bufferView']];form=struct.Struct('<'+{'VEC3':'3','VEC4':'4'}[a['type']]+{5126:'f',5121:'B',5123:'H'}[a['componentType']]);start=g.off+v.get('byteOffset',0)+a.get('byteOffset',0);step=v.get('byteStride',form.size);first=form.unpack_from(g.data,start)
 return all(form.unpack_from(g.data,start+i*step)==first for i in range(1,a['count']))

def varying(arr,eps=1e-6):
 return any(max(values)-min(values)>eps for values in zip(*arr))

def evaluate(i,known):
 path=gl.getpath(i,'开发源件');r={}
 with path.open('rb') as stream, mmap.mmap(stream.fileno(),0,access=mmap.ACCESS_READ) as raw:
  g=gl.Binary(raw);m=g.doc;gl.require(hashlib.sha256(raw).hexdigest()==known['sha256'],'源件版本更改');parts=m['meshes'][0]['primitives'];r['constant_colors']=[m['materials'][part['material']]['name'] for part in parts if colors(part,g)]
  r['has_8_weights']=all(known['affected'].get(k,0)>0 for k in gl.FACE)
  r['motions']={};r['blinks']=[]
  for clip in m['animations']:
   count=0;blink=[]
   for ch in clip['channels']:
    sm=clip['samplers'][ch['sampler']];target=ch['target'];name=m['nodes'][target['node']]['name'];rows=list(g.fetch(sm['output']))
    if varying(rows):
     count+=1
     if name in gl.FACE+gl.EYE:blink.append([name,target['path']])
   r['motions'][clip['name']]={'channels':len(clip['channels']),'varying':count,'facial':blink}
  r['blinks']=sorted(set.intersection(*(set(a for a,_ in v['facial']) for v in r['motions'].values())))
 return r

def counterexample():
 name=gl.KEYS.index('guokui');p=gl.getpath(name,'开发源件');raw=bytearray(p.read_bytes());digest=hashlib.sha256(raw).hexdigest();gl.require(digest=='bdc94d02f411b31e4549b6bacef3712f423b39d1bc06539085e8cf1b917230ad','锅盔烧饼原件已变')
 g=gl.Binary(raw);m=g.doc;a=m['meshes'][0]['primitives'][0]['attributes']['WEIGHTS_0'];w=m['accessors'][a];v=m['bufferViews'][w['bufferView']];idx=g.off+v.get('byteOffset',0)+w.get('byteOffset',0);gl.require(w['type']=='VEC4' and w['componentType']==5126,'原型蒙皮类型有变');original=bytes(raw[idx:idx+16]);
 def count():return sum(1 for row in g.fetch(a) if sum(row)<1e-9)
 gl.require(count()==0,'原始零权重');raw[idx:idx+16]=bytes(16);gl.require(count()==1,'未检出零权重');rejected=False
 try:g.check()
 except ValueError as e:rejected='蒙皮权重' in str(e)
 raw[idx:idx+16]=original;gl.require(rejected and count()==0 and hashlib.sha256(raw).hexdigest()==hashlib.sha256(p.read_bytes()).hexdigest()==digest,'反例或恢复错误');return {'fixture':'guokui','counts':[0,1,0],'rejected':rejected,'unchanged':True}

def main():
 known=json.loads((gl.ROOT/'模型核验.json').read_text('utf8'))['models']; d={k:evaluate(i,known[k]['开发源件']) for i,k in enumerate(gl.KEYS)};data={'time':datetime.datetime.now().astimezone().isoformat(timespec='seconds'),'rows':d,'negative':counterexample()};s=data['summary']={}
 for key in ['vertices','primitives','triangles']:s[key]=sum(x['开发源件'][key] for x in known.values())
 for key in ['channels','varying']:s[key]=sum(m[key] for r in d.values() for m in r['motions'].values())
 s['face8']=sum(r['has_8_weights'] for r in d.values());s['color_const']=dict(collections.Counter(mat for r in d.values() for mat in r['constant_colors']));s['actions']=sum(len(v['motions']) for v in d.values())
 print(s);print('反例',data['negative']);gl.safe_save('面部复验.json',json.dumps(data,ensure_ascii=False,indent=2)+'\n')
if __name__=='__main__':main()
