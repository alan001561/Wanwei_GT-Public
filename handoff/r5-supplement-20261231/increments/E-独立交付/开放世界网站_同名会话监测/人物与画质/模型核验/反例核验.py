from pathlib import Path
import sys,json,hashlib
BASE=Path(__file__).resolve().parent.parent
def read(p):return json.loads(p.read_text('utf-8-sig'))
sys.path.insert(0,str(BASE/'模型核验'));import 核对角色 as gl
p=gl.getpath(13,'开发源件');print('input',p.name);raw=bytearray(p.read_bytes());count=0
for case in ('header','truncated','head','bad-skin','missing-action','range','weights','joint-index','material','time','animation'):
 a=gl.Binary(raw);m=a.doc;skin=m['skins'][0];prim=m['meshes'][0]['primitives'][0];ids=prim['attributes'];orig=None
 def offset(k):
  ax=m['accessors'][k];return a.off+m['bufferViews'][ax['bufferView']].get('byteOffset',0)+ax.get('byteOffset',0)
 def swap(n,payload):
  global orig
  orig=(n,raw[n:n+len(payload)]);raw[n:n+len(payload)]=payload
 try:
  if case=='header':swap(0,b'nope');gl.Binary(raw)
  if case=='truncated':gl.Binary(raw[:40])
  if case=='head':m['nodes'][skin['joints'][5]]['name']='no_head'
  if case=='bad-skin':skin['joints'].pop()
  if case=='missing-action':m['animations'].pop()
  if case=='range':m['accessors'][ids['WEIGHTS_0']]['byteOffset']=len(raw)
  if case=='weights':swap(offset(ids['WEIGHTS_0']),bytes(16))
  if case=='joint-index':swap(offset(ids['JOINTS_0']),bytes([255]))
  if case=='material':prim['material']=1000
  if case=='time':swap(offset(m['animations'][0]['samplers'][0]['input']),gl.struct.pack('<f',100.))
  if case=='animation':swap(offset(m['animations'][0]['samplers'][0]['output']),gl.struct.pack('<f',float('nan')))
  a.check();raise AssertionError('miss '+case)
 except ValueError as e:print('ok',case,str(e));count+=1
 finally:
  if orig:at,b=orig;raw[at:at+len(b)]=b
assert count==11 and hashlib.sha256(raw).hexdigest()==read(BASE/'模型核验'/'模型核验.json')['models']['tanghulu_winter']['开发源件']['sha256'];print('negative tests',count,'original untouched')
